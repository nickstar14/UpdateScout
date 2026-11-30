import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var controller: UpdateController
    @StateObject private var deps = DependencyManager()
    @State private var showDeps = false
    @State private var intervalMinutes = Prefs.checkIntervalMinutes
    @State private var disabled = Prefs.disabledSources
    @State private var agentInstalled = LaunchAgent.isInstalled
    @State private var agentStalled = LaunchAgent.isStalled
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var askBeforeQuit = Prefs.askBeforeQuit
    @State private var dailyCleanup = Prefs.dailyCleanup
    @State private var agentError: String?
    @State private var appearance = Prefs.appearance
    @State private var updateConcurrency = Prefs.updateConcurrency
    @State private var passwordOnce = Prefs.askPasswordOncePerBatch
    @State private var autoEnabled = AutoUpdate.enabled
    @State private var autoSchedule = AutoUpdate.schedule
    @State private var autoUnmetered = AutoUpdate.unmeteredOnly
    @State private var showDockIcon = Prefs.showDockIcon
    @State private var adoptionEnabled = Prefs.adoptionEnabled
    @State private var adoptionSelfUpdating = Prefs.adoptionIncludeSelfUpdating
    @State private var query = ""
    @State private var showingNotes = false
    @State private var selfBeta = Channels.effective(Channels.choice(for: Bundle.main.bundleIdentifier),
                                                     installedVersion: SelfUpdater.version) == .beta

    var body: some View {
        // Full width, like every other page (Nick, 2 Nov 2026).
        settingsForm
            .sheet(isPresented: $showingNotes) { ReleaseNotesSheet() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { deps.refresh() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                        .help("Look for the tools \(AppIdentity.name) uses again")
                }
            }
            // Like the other pages: the controls stay put in glass and the
            // form scrolls under them (Nick, 2 Nov 2026).
            .pinnedHeader {
                PageControls {
                    GlassSearchField(prompt: "Search settings", text: $query)
                }
            }
    }

    // MARK: Search

    /// What each row can be found by: its label and its explanation.
    private static let rowWords: [String: String] = [
        "about": "version about check for updates release notes changelog what's new history github",
        "beta": "beta versions stable early testers prerelease channel",
        "setup": "dependencies everything needs is installed tools reinstall remove homebrew mas",
        "fullDisk": "full disk access privacy data folders trash allow",
        "concurrency": "update at once installs side by side package manager",
        "password": "ask for my password once per batch admin administrator",
        "auto": "install updates automatically how often wi-fi ethernet hotspot low data never automatic",
        "adoptSuggest": "suggest apps that can move under homebrew adoption adopt",
        "adoptSelf": "include apps that already update themselves",
        "login": "start at login",
        "quit": "ask before quitting quit command q prompt don't ask again",
        "cleanup": "clean up caches daily homebrew brew npm pip disk space",
        "background": "check for updates in the background check every interval minutes hours notify",
        "theme": "theme light dark system appearance",
        "dock": "show icon in dock",
        "other": "other sources github releases apps link repository custom json file commands background add a source",
        "drivers": "drivers displaylink third-party cask oracle",
    ]

    private static let sectionRows: [String: [String]] = [
        AppIdentity.name: ["about"],
        "Setup": ["setup", "fullDisk"],
        "Updating": ["concurrency", "password", "auto", "beta"],
        "Homebrew adoption": ["adoptSuggest", "adoptSelf"],
        "Background checking": ["login", "quit", "cleanup", "background"],
        "Appearance": ["theme", "dock"],
        "Other sources": ["other"],
        "Drivers": ["drivers"],
    ]

    private var terms: [String] { query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init) }

    private func matches(_ text: String) -> Bool {
        let text = text.lowercased()
        return terms.allSatisfy { text.contains($0) }
    }

    /// A row shows while nothing is typed, or when its section's name or its
    /// own words match.
    private func shows(_ section: String, _ row: String) -> Bool {
        terms.isEmpty || matches(section) || matches(row + " " + (Self.rowWords[row] ?? ""))
    }

    private func sourceShows(_ name: String) -> Bool { terms.isEmpty || matches("Sources") || matches(name) }

    private func showsSection(_ section: String) -> Bool {
        if section == "Sources" { return UpdateController.allSources.contains { sourceShows($0.displayName) } }
        return (Self.sectionRows[section] ?? []).contains { shows(section, $0) }
    }

    private func dependencyRow(_ dep: DependencyManager.Dependency) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(dep.name + (deps.versions[dep.id].map { " \($0)" } ?? ""))
                Text(dep.purpose).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if deps.installingID == dep.id {
                ProgressView().controlSize(.small)
            } else if let formula = dep.brewFormula, !dep.installed {
                Button("Install") { deps.install(dep) }.glassProminent(SourceStyle.forSource("homebrew").color).controlSize(.small)
                    .help("Installs \(formula) with Homebrew")
            } else if dep.brewFormula != nil, !deps.managedLoaded {
                ProgressView().controlSize(.small)
            } else if deps.managedFormula(dep) != nil {
                Button("Reinstall") { deps.reinstall(dep) }.glass().controlSize(.small)
                // Red, like every removal (Nick, 2 Nov 2026).
                Button("Remove") { confirmRemove(dep) }.glassDestructive().controlSize(.small)
            } else if dep.brewFormula != nil {
                Text("Installed outside Homebrew").font(.caption).foregroundStyle(.secondary)
                    .help("\(AppIdentity.name) only reinstalls or removes copies Homebrew installed.")
            } else if dep.id == "brew", let page = URL(string: "https://github.com/Homebrew/install#uninstall-homebrew") {
                // Never removed from here: it would take everything it installed with it.
                Link("How to remove", destination: page).font(.caption)
                    .help("Removing Homebrew removes everything it installed. Homebrew's own page explains how.")
            }
        }
    }

    private func confirmRemove(_ dep: DependencyManager.Dependency) {
        let alert = NSAlert()
        alert.messageText = "Remove \(dep.name)?"
        alert.informativeText = "\(dep.purpose.prefix(1).uppercased() + dep.purpose.dropFirst()). Without it, that stops until you install it again from here."
        alert.alertStyle = .warning
        let go = alert.addButton(withTitle: "Remove")
        go.hasDestructiveAction = true
        go.keyEquivalent = ""
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        if alert.runModal() == .alertFirstButtonReturn { deps.remove(dep) }
    }

    private var settingsForm: some View {
        Form {
            if !Self.sectionRows.keys.contains(where: showsSection) && !showsSection("Sources") {
                Section {
                    Text("No settings match \u{201C}\(query)\u{201D}").foregroundStyle(.secondary)
                }
            }

            if showsSection(AppIdentity.name) {
                Section {
                    HStack(spacing: 12) {
                        AppLogo(size: 50, trimmed: true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(AppIdentity.name).font(.title2.weight(.semibold))
                            Text("Version \(SelfUpdater.version)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { SelfUpdater.checkForUpdates() } label: {
                            Label("Check for Updates", systemImage: "arrow.clockwise")
                        }.glass()
                        Button("Release Notes…") { showingNotes = true }.glass()
                    }
                }
            }

            if showsSection("Setup"), deps.anyMissing {
                Section("Setup") {
                    ForEach(deps.dependencies.filter { !$0.installed && !$0.optional && shows("Setup", "setup") }) { dep in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Label(dep.name, systemImage: "exclamationmark.triangle")
                                    .foregroundStyle(Color.orange.readable)
                                Text(dep.purpose).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if deps.installingID == dep.id {
                                ProgressView().controlSize(.small)
                            } else if dep.brewFormula != nil {
                                Button("Install") { deps.install(dep) }
                                    .glassProminent(SourceStyle.forSource("homebrew").color)
                            } else if let manual = dep.manualURL.flatMap(URL.init(string:)) {
                                Link("Get…", destination: manual)
                            }
                        }
                    }
                    if let error = deps.installError {
                        Text(error).font(.caption).foregroundStyle(Color.red.readable).lineLimit(3)
                    }
                    if shows("Setup", "fullDisk") { FullDiskAccessRow() }
                    if shows("Setup", "setup") { Button("Open setup guide\u{2026}") { SetupWindow.show() }.glass() }
                }
            } else if showsSection("Setup") {
                Section("Setup") {
                    // Same size as the Full Disk Access line, and opens to
                    // each tool with Reinstall and Remove (Nick, 2 Nov 2026).
                    if shows("Setup", "setup") {
                    Button {
                        withAnimation(.easeInOut(duration: 0.14)) { showDeps.toggle() }
                        if showDeps { deps.loadVersions() }
                    } label: {
                        HStack {
                            Label("Everything \(AppIdentity.name) needs is installed", systemImage: "checkmark.circle")
                                .foregroundStyle(Color.green.readable)
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(showDeps ? 90 : 0))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(showDeps ? "Hide the list" : "Show each dependency")
                    }
                    if showDeps && shows("Setup", "setup") {
                        ForEach(deps.dependencies) { dep in dependencyRow(dep) }
                        if let error = deps.installError {
                            Text(error).font(.caption).foregroundStyle(Color.red.readable).lineLimit(3)
                        }
                    }
                    if shows("Setup", "fullDisk") { FullDiskAccessRow() }
                    if shows("Setup", "setup") { Button("Open setup guide\u{2026}") { SetupWindow.show() }.glass() }
                }
            }

            if showsSection("Updating") {
            Section("Updating") {
                if shows("Updating", "concurrency") {
                LabeledContent("Update at once") {
                    GlassStepper(value: $updateConcurrency, range: 1...8)
                }
                .onChange(of: updateConcurrency) { _, value in Prefs.updateConcurrency = value }
                Text("Installs from different sources run side by side. Each package manager still updates one item at a time.")
                    .font(.caption).foregroundStyle(.secondary)
                }
                if shows("Updating", "password") {
                Toggle("Ask for my password once per batch", isOn: $passwordOnce)
                    .onChange(of: passwordOnce) { _, value in Prefs.askPasswordOncePerBatch = value }
                Text("Kept in memory for that batch only, then wiped. Never saved. When off, each installer asks for itself.")
                    .font(.caption).foregroundStyle(.secondary)
                }
                if shows("Updating", "auto") {
                Toggle("Install updates automatically", isOn: $autoEnabled)
                    .onChange(of: autoEnabled) { _, value in AutoUpdate.enabled = value }
                if autoEnabled {
                    // Glass menus, like Sort on the pages (Nick, 2 Nov 2026).
                    LabeledContent("How often") {
                        SortMenu(selection: $autoSchedule,
                                 options: AutoUpdate.Schedule.allCases.map { ($0, $0.title) }, help: "How often")
                    }
                    .onChange(of: autoSchedule) { _, value in AutoUpdate.schedule = value }
                    Toggle("Only on Wi-Fi or Ethernet", isOn: $autoUnmetered)
                        .onChange(of: autoUnmetered) { _, value in AutoUpdate.unmeteredOnly = value }
                }
                Text("Never automatic: anything that needs your password, apps that are open, macOS, custom sources, betas, major upgrades, and anything hidden or pinned. \"Only on Wi-Fi or Ethernet\" skips a phone hotspot and Low Data Mode. Each app's card can override this.")
                    .font(.caption).foregroundStyle(.secondary)
                }
                if shows("Updating", "beta") {
                Toggle("Beta versions", isOn: $selfBeta)
                    .onChange(of: selfBeta) { _, on in
                        if let id = Bundle.main.bundleIdentifier { Channels.set(on ? .beta : .stable, for: id) }
                    }
                Text("Beta gets new versions of \(AppIdentity.name) early, so you can try them and report problems. If you go back to Stable, you stay on the beta you have until the next full release.")
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
            }

            if showsSection("Homebrew adoption") {
            Section("Homebrew adoption") {
                if shows("Homebrew adoption", "adoptSuggest") {
                Toggle("Suggest apps that can move under Homebrew", isOn: $adoptionEnabled)
                    .onChange(of: adoptionEnabled) { _, value in
                        Prefs.adoptionEnabled = value
                        UpdateController.shared.checkNow()
                    }
                }
                if shows("Homebrew adoption", "adoptSelf") {
                Toggle("Include apps that already update themselves", isOn: $adoptionSelfUpdating)
                    .disabled(!adoptionEnabled)
                    .onChange(of: adoptionSelfUpdating) { _, value in
                        Prefs.adoptionIncludeSelfUpdating = value
                        UpdateController.shared.checkNow()
                    }
                }
                Text("Only apps with no updater are suggested by default, and only when Homebrew's version is current. \(AppIdentity.name) never changes an app without asking, and sends at most one notification a week.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            }

            if showsSection("Background checking") {
            Section("Background checking") {
                if shows("Background checking", "login") {
                Toggle("Start \(AppIdentity.name) at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
                        catch { agentError = error.localizedDescription }
                    }
                }
                if shows("Background checking", "quit") {
                Toggle("Ask before quitting (\u{2318}Q)", isOn: $askBeforeQuit)
                    .onChange(of: askBeforeQuit) { _, on in Prefs.askBeforeQuit = on }
                }
                if shows("Background checking", "cleanup") {
                Toggle("Clean up installer caches daily", isOn: $dailyCleanup)
                    .onChange(of: dailyCleanup) { _, on in Prefs.dailyCleanup = on }
                Text("Clears Homebrew's old versions and downloads, and the pip and npm caches. Nothing you installed is removed.")
                    .font(.caption).foregroundStyle(.secondary)
                }
                if shows("Background checking", "background") {
                Toggle("Check for updates in the background", isOn: $agentInstalled)
                    .onChange(of: agentInstalled) { _, on in
                        guard on != LaunchAgent.isInstalled else { return }
                        Task {
                            do {
                                agentError = nil
                                on ? try await LaunchAgent.install(intervalMinutes: intervalMinutes)
                                   : try await LaunchAgent.uninstall()
                            } catch {
                                agentError = error.localizedDescription
                                agentInstalled = LaunchAgent.isInstalled
                            }
                            agentStalled = LaunchAgent.isStalled
                        }
                    }
                LabeledContent("Check every") {
                    SortMenu(selection: $intervalMinutes,
                             options: Prefs.checkIntervalChoices.map { ($0, Prefs.intervalLabel($0)) }, help: "Check every")
                }
                .onChange(of: intervalMinutes) { _, minutes in
                    Prefs.checkIntervalMinutes = minutes
                    guard agentInstalled else { return }
                    Task {
                        do { agentError = nil; try await LaunchAgent.install(intervalMinutes: minutes) }
                        catch { agentError = error.localizedDescription }
                    }
                }
                if agentInstalled {
                    BackgroundCheckStatusRow(intervalMinutes: intervalMinutes, agentError: $agentError)
                }
                if !agentInstalled && agentStalled {
                    Text("The background check is set up but isn't running. Turn it on again to restart it.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let agentError {
                    Text(agentError).font(.caption).foregroundStyle(Color.red.readable)
                }
                Text(autoEnabled
                     ? "Background checks also install automatic updates while \(AppIdentity.name) isn't open; when it is, it installs them itself."
                     : "Background checks only detect and notify. Updates are installed by you, unless an app's card says Always.")
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
            }

            if showsSection("Appearance") {
            Section("Appearance") {
                if shows("Appearance", "theme") {
                LabeledContent("Theme") {
                    GlassSegmented(selection: $appearance,
                                   options: Appearance.allCases.map { ($0, $0.label) })
                }
                .onChange(of: appearance) { _, value in
                    Prefs.appearance = value
                    // Straight away: waiting for the bubble read as a hang.
                    Appearance.apply(value, animated: true)
                }
                }
                if shows("Appearance", "dock") {
                Toggle("Show icon in Dock", isOn: $showDockIcon)
                    .onChange(of: showDockIcon) { _, on in
                        Prefs.showDockIcon = on
                        NSApp.setActivationPolicy(on ? .regular : .accessory)
                        NSApp.activate(ignoringOtherApps: true)
                    }
                }
            }
            }

            if showsSection("Sources") {
            Section("Sources") {
                ForEach(UpdateController.allSources.filter { sourceShows($0.displayName) }, id: \.id) { source in
                    Toggle(isOn: Binding(
                        get: { !disabled.contains(source.id) },
                        set: { on in
                            if on { disabled.remove(source.id) } else { disabled.insert(source.id) }
                            Prefs.disabledSources = disabled
                        }
                    )) {
                        HStack(spacing: 8) {
                            GlassIconTile(style: SourceStyle.forSource(source.id), size: 22)
                            Text(source.displayName)
                        }
                    }
                }
            }
            }

            if showsSection("Other sources") { OtherSourcesSection() }

            if showsSection("Drivers") {
            Section {
                Text("There is no unified API for third-party driver updates on macOS — vendors like DisplayLink ship their own installers with no auto-update. \(AppIdentity.name) uses Homebrew's cask database as a version oracle for those, and the custom-sources file for anything without a cask.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)   // let the glass show through
        // Match the update cards so both surfaces read as the same material.
        .listRowBackground(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.card)
        )
    }
}

/// When the background check last ran, and a Repair button if it has stopped.
private struct BackgroundCheckStatusRow: View {
    let intervalMinutes: Int
    @Binding var agentError: String?
    @State private var last = Store.load().lastBackgroundCheck
    @State private var repairing = false

    private var stale: Bool { LaunchAgentHealth.isStale(last: last, intervalMinutes: intervalMinutes) }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                if stale {
                    Label("The background check seems to have stopped", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.orange.readable)
                }
                Text(last.map { "Last background check: \($0.formatted(.relative(presentation: .named)))" }
                     ?? "No background check has run yet.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if stale {
                Button(repairing ? "Repairing…" : "Repair") {
                    repairing = true
                    Task {
                        do { agentError = nil; try await LaunchAgent.install(intervalMinutes: intervalMinutes) }
                        catch { agentError = error.localizedDescription }
                        repairing = false
                        last = Store.load().lastBackgroundCheck
                    }
                }
                .glass().disabled(repairing)
            }
        }
        .onAppear { last = Store.load().lastBackgroundCheck }
    }
}

/// Manages the periodic-check launchd agent in ~/Library/LaunchAgents.
enum LaunchAgent {
    static let label = "com.nickszun.prismpack.check"

    static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static var hasPlist: Bool { FileManager.default.fileExists(atPath: plistURL.path) }

    /// On only when launchd actually has the job loaded, not just when the
    /// plist exists (a booted-out or failed agent used to show as on).
    static var isInstalled: Bool { hasPlist && isLoaded }

    /// Set up but not running: the plist exists, launchd doesn't have it.
    static var isStalled: Bool { hasPlist && !isLoaded }

    /// `launchctl print` exits 0 only for a loaded job. It answers at once,
    /// so a synchronous call is fine for Settings. Waits on a semaphore, not
    /// `waitUntilExit`, which runs the run loop and crashed SwiftUI when
    /// called while it was building the Settings page.
    static var isLoaded: Bool {
        let process = Process()
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = ["print", "gui/\(getuid())/\(label)"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }
        exited.wait()
        return process.terminationStatus == 0
    }

    static func install(intervalMinutes: Int) async throws {
        guard let exe = Bundle.main.executablePath else { return }
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [exe, "--background-check"],
            "StartInterval": max(5, intervalMinutes) * 60,
            "RunAtLoad": true,
            "ProcessType": "Background",
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try FileManager.default.createDirectory(at: plistURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: plistURL)
        // bootout has to finish before bootstrap, or bootstrap can fail with
        // "service already loaded". Shell.run waits for each to exit, off the
        // main thread. bootout failing just means it wasn't loaded.
        await bootout()
        let result = try await Shell.run("/bin/launchctl", ["bootstrap", "gui/\(getuid())", plistURL.path])
        guard result.status == 0 else {
            throw PrismPackError.commandFailed("launchctl bootstrap", output: result.combined)
        }
    }

    static func uninstall() async throws {
        await bootout()
        try? FileManager.default.removeItem(at: plistURL)
    }

    private static func bootout() async {
        _ = try? await Shell.run("/bin/launchctl", ["bootout", "gui/\(getuid())/\(label)"])
    }
}

/// Optional Full Disk Access (Phase 9): without it, other apps' data folders
/// can't be moved, only shown in Finder. Rechecked whenever the app comes back
/// to the front, for example from System Settings.
private struct FullDiskAccessRow: View {
    @State private var granted = FullDiskAccess.isGranted

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                if granted {
                    Label("Full Disk Access: Granted", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.green.readable)
                } else {
                    Label("Full Disk Access (optional)", systemImage: "lock.shield")
                }
                Text(granted
                     ? "\(AppIdentity.name) can move apps' data folders to the Trash when you remove an app or clean up orphaned files. It stays on through updates. \(FullDiskAccess.disableSteps)"
                     : "\(FullDiskAccess.purpose) \(FullDiskAccess.allowSteps)")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(12)
                if FullDiskAccess.isMacOS27_3OrLater {
                    Text(FullDiskAccess.betaNote).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if !granted {
                Button("Allow…") { FullDiskAccess.openSettings() }.glass()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            granted = FullDiskAccess.isGranted
        }
    }
}
