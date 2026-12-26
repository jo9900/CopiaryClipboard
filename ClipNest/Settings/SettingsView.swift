import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var monitor: ClipboardMonitor
    @ObservedObject var login: LoginItemManager
    @ObservedObject var shortcuts: ShortcutManager

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: Binding(get: { login.isEnabled }, set: login.setEnabled))
                    .help("Start Copiary Clipboard quietly in the menu bar when you log in")
                if login.status == .requiresApproval {
                    Text("Approve Copiary Clipboard in Login Items to finish enabling startup.")
                        .font(.callout).foregroundStyle(.secondary)
                    Button("Open Login Items Settings", action: login.openSettings)
                }
                if let issue = login.issue {
                    Text(issue).font(.callout).foregroundStyle(.red)
                }
                Toggle("Pause recording", isOn: Binding(get: { monitor.isPaused }, set: { _ in monitor.togglePause() }))
                    .disabled(!monitor.hasStarted)
                LabeledContent {
                    HStack(spacing: 8) {
                        if shortcuts.isRecording {
                            Text("Press a new shortcut").foregroundStyle(.secondary)
                            Button("Cancel") { shortcuts.cancelRecording() }
                        } else {
                            if shortcuts.isRegistered {
                                Text(verbatim: shortcuts.shortcut.label).environment(\.layoutDirection, .leftToRight)
                            } else {
                                Text("Menu bar (shortcut in use)")
                            }
                            Button("Change…") { shortcuts.startRecording() }
                        }
                    }
                } label: { Text("Open history") }
                if let issue = shortcuts.issue {
                    Text(issue).font(.callout).foregroundStyle(.red)
                }
                if shortcuts.shortcut != .standard {
                    Button("Restore Default") { shortcuts.restoreDefault() }
                }
            } header: { Text("General") }
            Section {
                ForEach(monitor.ignoredApps, id: \.self) { id in
                    let app = AppInfo(id: id)
                    HStack(spacing: 8) {
                        if let icon = app.icon {
                            Image(nsImage: icon).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
                        }
                        Text(verbatim: app.name)
                        Spacer()
                        Button { monitor.stopIgnoring(id) } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                            .help("Remove \(app.name)").accessibilityLabel("Remove \(app.name)")
                    }
                }
                HStack {
                    Spacer()
                    Menu("Add App") {
                        let apps = AppInfo.running(excluding: monitor.ignoredApps)
                        if apps.isEmpty { Text("No other apps are open.") }
                        ForEach(apps) { app in
                            Button { monitor.ignore(app.id) } label: { Text(verbatim: app.name) }
                        }
                    }
                    .menuStyle(.button).fixedSize()
                }
            } header: { Text("Ignored apps") } footer: {
                Text("Copies made while one of these apps is in front are not saved.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Section {
                Group {
                    Text("Up to 20 text clips and links are saved on this Mac, including across restarts. Older clips are removed automatically.")
                    Text("Pinned clips stay until you unpin or delete them.")
                    Text("Clips marked as concealed or temporary by the source app are ignored. Other sensitive text can still be saved; pause recording when needed.")
                    Text("Choose a clip to copy it, then press ⌘V in your app to paste.")
                    if let issue = monitor.accessIssue {
                        Text(issue)
                        Button("Retry Clipboard Access") { monitor.poll(userInitiated: true) }
                    }
                }
                .font(.system(size: 12)).foregroundStyle(.secondary)
            } header: { Text("Your clipboard stays yours") }
            HStack {
                Text("Version \(version) · Free & open source").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Quit Copiary Clipboard") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .environment(\.layoutDirection, Locale.Language(identifier: Bundle.main.preferredLocalizations.first ?? "en")
            .characterDirection == .rightToLeft ? .rightToLeft : .leftToRight)
        .frame(width: 460, height: 700)
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}

private struct AppInfo: Identifiable {
    let id: String
    let name: String
    let icon: NSImage?

    init(id: String) {
        self.id = id
        let path = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?.path
        name = path.map { FileManager.default.displayName(atPath: $0) } ?? id
        icon = path.map { NSWorkspace.shared.icon(forFile: $0) }
    }

    @MainActor static func running(excluding ignored: [String]) -> [AppInfo] {
        let ids = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.bundleIdentifier)
        return Set(ids).subtracting(ignored).subtracting([Bundle.main.bundleIdentifier ?? ""])
            .map(AppInfo.init(id:))
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
