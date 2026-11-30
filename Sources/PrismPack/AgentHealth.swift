import Foundation

/// Beta 4, item 0: the background-check launch agent stopped after a Sparkle
/// update (`launchctl print`: "spawn failed", exit 78, a launch constraint
/// tied to the old cdhash). Detect that and register the agent again.
enum LaunchAgentHealth: Equatable {
    case healthy
    case notLoaded
    case spawnFailed
    case lastExitFailed(Int)

    var needsRepair: Bool {
        switch self {
        case .spawnFailed, .lastExitFailed: return true
        case .healthy, .notLoaded: return false
        }
    }

    /// Reads the text of `launchctl print gui/<uid>/<label>`. `status` is
    /// launchctl's own exit status: non-zero means the job isn't loaded.
    static func parse(_ text: String, status: Int32 = 0) -> LaunchAgentHealth {
        if status != 0 { return .notLoaded }
        if text.contains("spawn failed") { return .spawnFailed }
        for raw in text.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("last exit code = ") else { continue }
            let value = line.dropFirst("last exit code = ".count)
            let digits = value.prefix { $0.isNumber || $0 == "-" }
            if let code = Int(digits), code != 0 { return .lastExitFailed(code) }
        }
        return .healthy
    }

    /// No background check for more than three intervals while the agent is on.
    static func isStale(last: Date?, intervalMinutes: Int, now: Date = Date()) -> Bool {
        guard let last else { return false }
        return now.timeIntervalSince(last) > Double(max(5, intervalMinutes) * 60 * 3)
    }
}

extension LaunchAgent {
    private static let repairLock = NSLock()
    nonisolated(unsafe) private static var repairing = false

    /// Claims (true) or releases (false) the one repair at a time; false when already claimed.
    private static func setRepairing(_ on: Bool) -> Bool {
        repairLock.lock(); defer { repairLock.unlock() }
        if on && repairing { return false }
        repairing = on
        return true
    }

    static func health() async -> LaunchAgentHealth {
        guard let result = try? await Shell.run("/bin/launchctl", ["print", "gui/\(getuid())/\(label)"]) else {
            return .notLoaded
        }
        return LaunchAgentHealth.parse(result.combined, status: result.status)
    }

    /// Registers the agent again when launchd has it but can't start it. Only
    /// when background checks are on (the plist exists); never in a fresh-profile
    /// test copy or the headless run. Returns true when it repaired.
    @discardableResult
    static func repairIfStalled() async -> Bool {
        guard !AppIdentity.isFreshProfile, hasPlist else { return false }
        guard setRepairing(true) else { return false }
        defer { _ = setRepairing(false) }

        let found = await health()
        guard found.needsRepair else { return false }
        do {
            try await install(intervalMinutes: Prefs.checkIntervalMinutes)
        } catch {
            Store.mutate {
                $0.log(ActivityEntry(kind: .failed, title: "Background checks could not be repaired",
                                     detail: error.localizedDescription, sourceID: "prismpack"))
            }
            return false
        }
        Store.mutate {
            $0.log(ActivityEntry(kind: .checked, title: "Background checks repaired",
                                 detail: "They had stopped after an update.", sourceID: "prismpack",
                                 note: "launchd could not start the background check (\(found.describe)). "
                                     + "PrismPack registered it again."))
        }
        return true
    }
}

extension LaunchAgentHealth {
    var describe: String {
        switch self {
        case .healthy: return "healthy"
        case .notLoaded: return "not loaded"
        case .spawnFailed: return "spawn failed"
        case .lastExitFailed(let code): return "last exit code \(code)"
        }
    }
}

/// A detection that runs too long is reported as that source's error, so one
/// hung command can't hold up the other sources or the next scheduled run.
struct SourceTimeout: LocalizedError {
    let seconds: Int
    var errorDescription: String? { "Didn't finish within \(seconds) seconds." }
}

enum DetectionTimeout {
    static let seconds = 120

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var taken = false
        func take() -> Bool { lock.lock(); defer { lock.unlock() }; if taken { return false }; taken = true; return true }
    }

    static func detect(_ source: any UpdateSource, seconds: Int = seconds) async -> Swift.Result<[UpdateItem], Error> {
        await withCheckedContinuation { continuation in
            let once = Once()
            Task {
                let result = await Swift.Result { try await source.detect() }
                if once.take() { continuation.resume(returning: result) }
            }
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                if once.take() { continuation.resume(returning: .failure(SourceTimeout(seconds: seconds))) }
            }
        }
    }
}

/// Beta 4, item 1: PrismPack's own update in Activity. Sparkle relaunches the
/// app, so the old process can't write it; the new one notices the version
/// changed since its last launch.
enum SelfUpdateLog {
    enum Decision: Equatable {
        case firstRun
        case same
        case updated(from: String, to: String)
        case downgraded(from: String, to: String)
    }

    static let storedKey = "lastLaunchedVersion"

    static func decide(stored: String?, current: String) -> Decision {
        guard let stored, !stored.isEmpty else { return .firstRun }
        switch compareVersions(stored, current) {
        case .orderedSame: return .same
        case .orderedAscending: return .updated(from: stored, to: current)
        case .orderedDescending: return .downgraded(from: stored, to: current)
        }
    }

    /// Entry for a decision; nil when there is nothing to log.
    static func entry(for decision: Decision, viaSparkle: Bool, appPath: String?) -> ActivityEntry? {
        let how = viaSparkle ? "From PrismPack's updater" : "Replaced outside PrismPack"
        switch decision {
        case .firstRun, .same:
            return nil
        case .updated(let from, let to):
            return ActivityEntry(kind: .updated, title: "\(AppIdentity.name) \(from) to \(to)", detail: how,
                                 sourceID: "prismpack", fromVersion: from, toVersion: to, how: how,
                                 appPath: appPath, versionAfter: to)
        case .downgraded(let from, let to):
            return ActivityEntry(kind: .updated, title: "\(AppIdentity.name) \(from) to \(to)", detail: how,
                                 sourceID: "prismpack", fromVersion: from, toVersion: to, how: how,
                                 appPath: appPath, versionAfter: to,
                                 note: "This is an older version than the one that ran before.")
        }
    }

    /// Call once at a normal GUI launch, with whether Sparkle set its relaunch
    /// flag (read before it is cleared). Returns true when the version changed.
    @discardableResult
    static func runAtLaunch(viaSparkle: Bool) -> Bool {
        guard !AppIdentity.isFreshProfile else { return false }
        let defaults = UserDefaults.standard
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        let decision = decide(stored: defaults.string(forKey: storedKey), current: current)
        defaults.set(current, forKey: storedKey)
        guard let entry = entry(for: decision, viaSparkle: viaSparkle, appPath: Bundle.main.bundlePath) else {
            return false
        }
        Store.mutate { $0.log(entry) }
        return true
    }
}
