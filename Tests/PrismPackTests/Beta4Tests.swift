import Foundation
import Testing
@testable import PrismPack

struct LaunchAgentHealthTests {
    @Test func spawnFailedAsOnNicksMac() {
        let text = "\tstate = not running\n\tjob state = spawn failed\n\tlast exit code = 78: EX_CONFIG\n\truns = 128\n"
        #expect(LaunchAgentHealth.parse(text) == .spawnFailed)
        #expect(LaunchAgentHealth.parse(text).needsRepair)
    }

    @Test func healthyAndNeverRun() {
        #expect(LaunchAgentHealth.parse("\tstate = not running\n\tlast exit code = 0\n") == .healthy)
        #expect(LaunchAgentHealth.parse("\tstate = waiting\n\tlast exit code = (never exited)\n") == .healthy)
        #expect(!LaunchAgentHealth.parse("\tlast exit code = 0\n").needsRepair)
    }

    @Test func exitFailureAndNotLoaded() {
        #expect(LaunchAgentHealth.parse("\tlast exit code = 78: EX_CONFIG\n") == .lastExitFailed(78))
        #expect(LaunchAgentHealth.parse("Could not find service", status: 113) == .notLoaded)
        #expect(!LaunchAgentHealth.notLoaded.needsRepair)
    }

    @Test func staleAfterThreeIntervals() {
        let now = Date()
        #expect(!LaunchAgentHealth.isStale(last: nil, intervalMinutes: 15, now: now))
        #expect(!LaunchAgentHealth.isStale(last: now.addingTimeInterval(-44 * 60), intervalMinutes: 15, now: now))
        #expect(LaunchAgentHealth.isStale(last: now.addingTimeInterval(-46 * 60), intervalMinutes: 15, now: now))
    }
}

struct SelfUpdateLogTests {
    @Test func decisions() {
        #expect(SelfUpdateLog.decide(stored: nil, current: "2.0.0-beta.4") == .firstRun)
        #expect(SelfUpdateLog.decide(stored: "2.0.0-beta.4", current: "2.0.0-beta.4") == .same)
        #expect(SelfUpdateLog.decide(stored: "2.0.0-beta.4", current: "2.0.0-beta.5")
                == .updated(from: "2.0.0-beta.4", to: "2.0.0-beta.5"))
        #expect(SelfUpdateLog.decide(stored: "2.0.0", current: "2.0.0-beta.5")
                == .downgraded(from: "2.0.0", to: "2.0.0-beta.5"))
    }

    @Test func entriesOnlyForChanges() {
        #expect(SelfUpdateLog.entry(for: .same, viaSparkle: true, appPath: nil) == nil)
        let e = SelfUpdateLog.entry(for: .updated(from: "1", to: "2"), viaSparkle: false, appPath: "/x")
        #expect(e?.how == "Replaced outside PrismPack")
        #expect(e?.sourceID == "prismpack")
        #expect(SelfUpdateLog.entry(for: .updated(from: "1", to: "2"), viaSparkle: true, appPath: nil)?.how
                == "From PrismPack's updater")
    }
}

struct OpenAppGateTests {
    private func item(_ name: String, path: String?, scripted: Bool = true) -> UpdateItem {
        UpdateItem(sourceID: "homebrew", name: name, installedVersion: "1", latestVersion: "2",
                   installToken: "cask:\(name)", scriptedInstall: scripted, appPath: path)
    }

    @Test func splitsOpenFromRest() {
        let claude = item("Claude", path: "/Applications/Claude.app")
        let zen = item("Zen", path: "/Applications/Zen.app")
        let tool = item("wget", path: nil)
        let web = item("Manual", path: "/Applications/Manual.app", scripted: false)
        let split = OpenAppGate.split([claude, zen, tool, web]) { $0.name == "Claude" || $0.name == "Zen" || $0.name == "Manual" }
        #expect(split.open.map(\.name) == ["Claude", "Zen"])
        #expect(Set(split.rest.map(\.name)) == ["wget", "Manual"])
    }
}
