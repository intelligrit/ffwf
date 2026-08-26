import SwiftUI
import ServiceManagement

class LoginItemManager: ObservableObject {
    static let shared = LoginItemManager()

    @Published var isEnabled: Bool {
        didSet {
            setLoginItemEnabled(isEnabled)
        }
    }

    private init() {
        // Check current status
        self.isEnabled = SMAppService.mainApp.status == .enabled
    }

    private func setLoginItemEnabled(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status == .enabled {
                    // Already enabled
                    return
                }
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to \(enabled ? "enable" : "disable") login item: \(error)")
            // Revert the published value on failure
            DispatchQueue.main.async {
                self.isEnabled = SMAppService.mainApp.status == .enabled
            }
        }
    }
}

class HotkeySettings: ObservableObject {
    static let shared = HotkeySettings()

    @Published var hotkey: Hotkey {
        didSet {
            save()
            // Notify AppDelegate to re-register hotkey
            NotificationCenter.default.post(name: .hotkeyChanged, object: hotkey)
        }
    }

    private init() {
        // Load from UserDefaults
        if let data = UserDefaults.standard.data(forKey: "globalHotkey"),
           let decoded = try? JSONDecoder().decode(Hotkey.self, from: data) {
            self.hotkey = decoded
        } else {
            self.hotkey = .default
        }
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(hotkey) {
            UserDefaults.standard.set(encoded, forKey: "globalHotkey")
        }
    }
}

class SearchSettings: ObservableObject {
    static let shared = SearchSettings()

    private let userDefaultsKeySlack = "searchIncludeSlack"
    private let userDefaultsKeyMessages = "searchIncludeMessages"
    private let userDefaultsKeyChromeTabs = "searchIncludeChromeTabs"
    private let userDefaultsKeyTerminalTabs = "searchIncludeTerminalTabs"

    @Published var includeSlack: Bool {
        didSet {
            UserDefaults.standard.set(includeSlack, forKey: userDefaultsKeySlack)
            NotificationCenter.default.post(name: .searchSettingsChanged, object: nil)
        }
    }

    @Published var includeMessages: Bool {
        didSet {
            UserDefaults.standard.set(includeMessages, forKey: userDefaultsKeyMessages)
            NotificationCenter.default.post(name: .searchSettingsChanged, object: nil)
        }
    }

    @Published var includeChromeTabs: Bool {
        didSet {
            UserDefaults.standard.set(includeChromeTabs, forKey: userDefaultsKeyChromeTabs)
            NotificationCenter.default.post(name: .searchSettingsChanged, object: nil)
        }
    }

    @Published var includeTerminalTabs: Bool {
        didSet {
            UserDefaults.standard.set(includeTerminalTabs, forKey: userDefaultsKeyTerminalTabs)
            NotificationCenter.default.post(name: .searchSettingsChanged, object: nil)
        }
    }

    private init() {
        self.includeSlack = UserDefaults.standard.object(forKey: userDefaultsKeySlack) as? Bool ?? true
        self.includeMessages = UserDefaults.standard.object(forKey: userDefaultsKeyMessages) as? Bool ?? true
        self.includeChromeTabs = UserDefaults.standard.object(forKey: userDefaultsKeyChromeTabs) as? Bool ?? true
        self.includeTerminalTabs = UserDefaults.standard.object(forKey: userDefaultsKeyTerminalTabs) as? Bool ?? true
    }
}

struct SettingsView: View {
    @ObservedObject var settings = HotkeySettings.shared
    @ObservedObject var searchSettings = SearchSettings.shared
    @ObservedObject var loginManager = LoginItemManager.shared
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("FFWF Settings")
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

            Divider()

            ScrollView {
                VStack(spacing: 16) {
                    // Hotkey setting
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Global Hotkey")
                            .font(.system(size: 14, weight: .medium))

                        HStack {
                            Text("Shortcut:")
                                .foregroundColor(.secondary)

                            HotkeyRecorder(hotkey: $settings.hotkey)

                            Spacer()

                            Button("Reset to Default") {
                                settings.hotkey = .default
                            }
                            .buttonStyle(.bordered)
                        }

                        Text("Click the shortcut field and press your desired key combination")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                    .cornerRadius(8)

                    // Search Sources setting
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Search Sources")
                            .font(.system(size: 14, weight: .medium))

                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Slack Workspaces, Channels & DMs", isOn: $searchSettings.includeSlack)
                                .toggleStyle(.switch)

                            Toggle("Messages Conversations (iMessage & SMS)", isOn: $searchSettings.includeMessages)
                                .toggleStyle(.switch)

                            Toggle("Google Chrome Tabs", isOn: $searchSettings.includeChromeTabs)
                                .toggleStyle(.switch)

                            Toggle("Terminal Tabs", isOn: $searchSettings.includeTerminalTabs)
                                .toggleStyle(.switch)
                        }

                        Text("Standard application windows are always included")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                    .cornerRadius(8)

                    // Launch at Login setting
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Startup")
                            .font(.system(size: 14, weight: .medium))

                        Toggle("Launch at Login", isOn: $loginManager.isEnabled)
                            .toggleStyle(.switch)

                        Text("Automatically start FFWF when you log in")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                    .cornerRadius(8)
                }
                .padding(20)
            }

            Divider()

            // Footer
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Changes take effect immediately")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                        Text("FFWF v\(version)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary.opacity(0.7))
                    }
                }

                Spacer()

                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 500, height: 520)
    }
}

extension Notification.Name {
    static let hotkeyChanged = Notification.Name("hotkeyChanged")
    static let searchSettingsChanged = Notification.Name("searchSettingsChanged")
}
