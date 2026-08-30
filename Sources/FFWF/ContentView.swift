import SwiftUI

struct ContentView: View {
    let hideWindow: () -> Void

    @ObservedObject private var windowManager = WindowManager.shared
    @ObservedObject private var searchHistory = SearchHistory.shared
    @ObservedObject private var windowRecency = WindowRecency.shared
    @ObservedObject private var searchSettings = SearchSettings.shared
    @State private var searchQuery = ""
    @State private var selectedIndex = 0
    @State private var previousResultCount = 0
    @State private var refreshTimer: Timer?
    @State private var resultLimit = 10
    @State private var historyNavigationIndex: Int? = nil
    @State private var isBringAllFocused = false
    @FocusState private var isSearchFocused: Bool

    private var searchPrompt: String {
        var sources: [String] = []
        if searchSettings.includeChromeTabs || searchSettings.includeTerminalTabs {
            sources.append("tabs")
        }
        if searchSettings.includeSlack {
            sources.append("Slack")
        }
        if searchSettings.includeMessages {
            sources.append("Messages")
        }
        if sources.isEmpty {
            return "Search windows..."
        } else if sources.count == 1 {
            return "Search windows and \(sources[0])..."
        } else if sources.count == 2 {
            return "Search windows, \(sources[0]), and \(sources[1])..."
        } else {
            return "Search windows, \(sources.dropLast().joined(separator: ", ")), and \(sources.last!)..."
        }
    }

    private var searchAccessibilityHint: String {
        var parts = ["windows"]
        if searchSettings.includeChromeTabs || searchSettings.includeTerminalTabs {
            parts.append("tabs")
        }
        if searchSettings.includeSlack {
            parts.append("Slack workspaces, channels, direct messages")
        }
        if searchSettings.includeMessages {
            parts.append("Messages chats")
        }
        parts.append("and application names")
        return "Type to filter \(parts.joined(separator: ", "))"
    }

    private var allFilteredItems: [ScoredWindow] {
        FuzzyMatcher.filterWindows(windowManager.windows, query: searchQuery, recency: windowRecency.lastActivation)
    }

    private var filteredItems: [ScoredWindow] {
        Array(allFilteredItems.prefix(resultLimit))
    }

    private var hasMoreResults: Bool {
        allFilteredItems.count > resultLimit
    }

    private var resultCountAnnouncement: String {
        let count = filteredItems.count
        if count == 0 {
            return "No results found"
        } else if count == 1 {
            return "1 result found"
        } else {
            return "\(count) results found"
        }
    }

    private var selectedAnnouncementToken: String {
        guard !isBringAllFocused,
              historyNavigationIndex == nil,
              !filteredItems.isEmpty,
              selectedIndex < filteredItems.count else {
            return ""
        }

        let item = filteredItems[selectedIndex].window
        return "\(selectedIndex)|\(item.id)|\(item.title)|\(item.ownerName)"
    }

    private func announceSelectedItem() {
        guard !isBringAllFocused, !filteredItems.isEmpty, selectedIndex < filteredItems.count else { return }

        let item = filteredItems[selectedIndex].window
        let title = item.title.isEmpty ? item.ownerName : item.title
        let announcement: String
        if item.isTab {
            let tabPrefix: String
            if let tabIndex = item.tabIndex {
                tabPrefix = "tab \(tabIndex)"
            } else {
                tabPrefix = "tab"
            }
            announcement = "\(tabPrefix) \(title), \(item.ownerName)"
        } else if item.isSlackItem {
            let prefix: String
            switch item.kind {
            case .slackWorkspace:
                prefix = "workspace"
            case .slackChannel:
                prefix = "channel"
            case .slackDM:
                prefix = "dm"
            case .window, .terminalTab, .chromeTab, .messagesChat:
                prefix = "item"
            }
            announcement = "\(prefix) \(title), Slack"
        } else if item.isMessagesItem {
            announcement = "message \(title), Messages"
        } else {
            let app = item.title.isEmpty ? "" : ", \(item.ownerName)"
            announcement = "\(title)\(app)"
        }

        // Post announcement directly to the application
        DispatchQueue.main.async {
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
                .announcement: announcement,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ])
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field & actions
            HStack(spacing: 8) {
                TextField(searchPrompt, text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18))
                    .padding(12)
                    .focused($isSearchFocused)
                    .accessibilityLabel(searchPrompt.replacingOccurrences(of: "...", with: ""))
                    .accessibilityHint(searchAccessibilityHint)
                    .accessibilityValue(searchQuery.isEmpty ? "Empty" : searchQuery)
                    .onSubmit {
                        if isBringAllFocused {
                            bringAllWindowsToFront()
                            return
                        }
                        let flags = NSEvent.modifierFlags
                        if flags.contains(.option) || flags.contains(.command) || flags.contains(.shift) {
                            bringAllWindowsToFront()
                            return
                        }
                        // If in history mode, select the highlighted history item
                        if searchQuery.isEmpty, let index = historyNavigationIndex {
                            let recentSearches = searchHistory.recentSearches()
                            if index < recentSearches.count {
                                searchQuery = recentSearches[index]
                                historyNavigationIndex = nil
                            }
                        } else {
                            selectWindow()
                        }
                    }

                if !searchQuery.isEmpty && !filteredItems.isEmpty {
                    Button(action: {
                        bringAllWindowsToFront()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.3.layers.3d.down.right")
                                .font(.system(size: 11))
                            Text("Bring All to Front")
                                .font(.system(size: 11, weight: .medium))
                            Text(isBringAllFocused ? "↵" : "⌥↵")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(isBringAllFocused ? .white.opacity(0.9) : .secondary)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(isBringAllFocused ? Color.white.opacity(0.2) : Color.secondary.opacity(0.15))
                                .cornerRadius(3)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(isBringAllFocused ? Color.accentColor : Color.clear)
                    .foregroundColor(isBringAllFocused ? .white : .primary)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isBringAllFocused ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: isBringAllFocused ? 2 : 1)
                    )
                    .cornerRadius(6)
                    .help("Bring all matching windows to front (Tab to focus, ⌥↵, or ⌘↵)")
                    .padding(.trailing, 10)
                }
            }
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Results list
            ScrollViewReader { proxy in
                if windowManager.windows.isEmpty {
                    // Loading state
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.5)
                        Text("Loading windows...")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        // Show recent searches when query is empty
                        if searchQuery.isEmpty {
                            Section(header: Text("Recent Searches").font(.system(size: 12))) {
                                ForEach(Array(searchHistory.recentSearches().enumerated()), id: \.offset) { index, historyItem in
                                    HStack {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .foregroundColor(.secondary)
                                        Text(historyItem)
                                            .font(.system(size: 14))
                                    }
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 8)
                                    .background(historyNavigationIndex == index ? Color.accentColor.opacity(0.3) : Color.clear)
                                    .cornerRadius(4)
                                    .contentShape(Rectangle())
                                    .id("history-\(index)")
                                    .onTapGesture {
                                        searchQuery = historyItem
                                    }
                                }
                            }
                        }

                        // Windows section
                        if !searchQuery.isEmpty || searchHistory.recentSearches().isEmpty {
                            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, scoredWindow in
                                WindowRow(
                                    window: scoredWindow.window,
                                    isSelected: !isBringAllFocused && index == selectedIndex,
                                    index: index + 1,
                                    total: allFilteredItems.count
                                )
                                .id(index)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    isBringAllFocused = false
                                    selectedIndex = index
                                    selectWindow()
                                }
                            }

                            // "More results" button
                            if hasMoreResults {
                                Button(action: {
                                    resultLimit *= 2
                                }) {
                                    HStack {
                                        Spacer()
                                        Text("Show more (\(allFilteredItems.count - resultLimit) remaining)")
                                            .font(.system(size: 12))
                                            .foregroundColor(.secondary)
                                        Spacer()
                                    }
                                    .padding(.vertical, 8)
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(Color.clear)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Result list")
                    .accessibilityHint("Use arrow keys to navigate, Enter to switch to the selected result, Escape to close")
                    .onChange(of: selectedIndex) { _, newValue in
                        withAnimation(.easeOut(duration: 0.1)) {
                            proxy.scrollTo(newValue, anchor: .center)
                        }
                    }
                    .onChange(of: historyNavigationIndex) { _, newValue in
                        if let index = newValue {
                            withAnimation(.easeOut(duration: 0.1)) {
                                proxy.scrollTo("history-\(index)", anchor: .center)
                            }
                        }
                    }
                    .onChange(of: selectedAnnouncementToken) { oldValue, newValue in
                        guard !newValue.isEmpty, oldValue != newValue else { return }
                        announceSelectedItem()
                    }
                    .onChange(of: searchQuery) { _, _ in
                        selectedIndex = 0
                        resultLimit = 10 // Reset limit on new search
                        historyNavigationIndex = nil
                        isBringAllFocused = false
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Search results")
            .accessibilityValue(resultCountAnnouncement)
        }
        .frame(width: 600, height: 400)
        .onAppear {
            // Start with empty search
            searchQuery = ""
            selectedIndex = 0
            resultLimit = 10
            historyNavigationIndex = nil
            isBringAllFocused = false

            // Start background refresh while window is visible
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                windowManager.refreshWindows()
            }

            // Initial refresh
            windowManager.refreshWindows()

            // Focus the search field
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isSearchFocused = true
            }
        }
        .onDisappear {
            // Stop the refresh timer when popover closes
            refreshTimer?.invalidate()
            refreshTimer = nil
        }
        .onKeyPress(.tab) {
            let flags = NSEvent.modifierFlags
            if flags.contains(.shift) {
                // Shift+Tab: move backward
                if isBringAllFocused {
                    isBringAllFocused = false
                    isSearchFocused = true
                    return .handled
                } else if !searchQuery.isEmpty && !filteredItems.isEmpty {
                    isBringAllFocused = true
                    return .handled
                }
            } else {
                // Tab: move forward to "Bring All to Front" before list
                if !isBringAllFocused && !searchQuery.isEmpty && !filteredItems.isEmpty {
                    isBringAllFocused = true
                    return .handled
                } else if isBringAllFocused {
                    isBringAllFocused = false
                    selectedIndex = 0
                    return .handled
                } else if let completion = searchHistory.autocomplete(for: searchQuery) {
                    searchQuery = completion
                    return .handled
                }
            }
            return .handled
        }
        .onKeyPress(.upArrow) {
            if isBringAllFocused {
                isBringAllFocused = false
                isSearchFocused = true
                return .handled
            }
            // Navigate history when search is empty
            if searchQuery.isEmpty && !searchHistory.recentSearches().isEmpty {
                if let currentIndex = historyNavigationIndex {
                    // Move up in the list (decrement index, but don't go below 0)
                    if currentIndex > 0 {
                        historyNavigationIndex = currentIndex - 1
                    }
                } else {
                    // Start at the first item
                    historyNavigationIndex = 0
                }
            } else if !filteredItems.isEmpty {
                // Navigate results
                if selectedIndex > 0 {
                    selectedIndex -= 1
                } else if selectedIndex == 0 && !searchQuery.isEmpty {
                    isBringAllFocused = true
                }
            }
            return .handled
        }
        .onKeyPress(.downArrow) {
            // Down arrow goes directly into the list, bypassing the button
            if isBringAllFocused {
                isBringAllFocused = false
                selectedIndex = 0
                return .handled
            }
            // Navigate history when search is empty
            if searchQuery.isEmpty && !searchHistory.recentSearches().isEmpty {
                let recentSearches = searchHistory.recentSearches()
                if let currentIndex = historyNavigationIndex {
                    // Move down in the list (increment index)
                    if currentIndex < recentSearches.count - 1 {
                        historyNavigationIndex = currentIndex + 1
                    }
                } else {
                    // Start at the first item
                    historyNavigationIndex = 0
                }
            } else if !searchQuery.isEmpty && !filteredItems.isEmpty {
                // Navigate results
                if selectedIndex < filteredItems.count - 1 {
                    selectedIndex += 1
                }
            }
            return .handled
        }
        .onKeyPress(.return) {
            if isBringAllFocused {
                bringAllWindowsToFront()
                return .handled
            }
            let flags = NSEvent.modifierFlags
            if flags.contains(.option) || flags.contains(.command) || flags.contains(.shift) {
                bringAllWindowsToFront()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.space) {
            if isBringAllFocused {
                bringAllWindowsToFront()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.escape) {
            hideWindow()
            return .handled
        }
    }

    private func selectWindow() {
        guard !filteredItems.isEmpty, selectedIndex < filteredItems.count else { return }
        let window = filteredItems[selectedIndex].window

        // Save search to history if not empty
        if !searchQuery.isEmpty {
            searchHistory.addSearch(searchQuery)
        }

        windowManager.activateWindow(window)
        hideWindow()
    }

    private func bringAllWindowsToFront() {
        let windowsToActivate = allFilteredItems.map(\.window)
        guard !windowsToActivate.isEmpty else { return }

        // Save search to history if not empty
        if !searchQuery.isEmpty {
            searchHistory.addSearch(searchQuery)
        }

        let count = windowsToActivate.count
        DispatchQueue.main.async {
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
                .announcement: "Bringing \(count) window\(count == 1 ? "" : "s") to front",
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ])
        }

        windowManager.activateAllWindows(windowsToActivate)
        hideWindow()
    }
}

struct WindowRow: View {
    let window: WindowInfo
    let isSelected: Bool
    let index: Int
    let total: Int

    var accessibilityDescription: String {
        let title = window.title.isEmpty ? window.ownerName : window.title
        let app = window.title.isEmpty ? "" : ", \(window.ownerName)"
        let role: String
        switch window.kind {
        case .terminalTab, .chromeTab:
            role = "Tab"
        case .slackWorkspace:
            role = "Workspace"
        case .slackChannel:
            role = "Channel"
        case .slackDM:
            role = "Direct message"
        case .messagesChat:
            role = "Message"
        case .window:
            role = "Window"
        }
        let position = "\(role) \(index) of \(total)"
        let state = isSelected ? ", selected" : ""
        if window.isTab {
            let tabPrefix: String
            if let tabIndex = window.tabIndex {
                tabPrefix = "tab \(tabIndex)"
            } else {
                tabPrefix = "tab"
            }
            let subtitle = window.subtitle.map { ", \($0)" } ?? ""
            return "\(tabPrefix) \(title)\(subtitle)\(app). \(position)\(state)"
        }
        if window.isSlackItem {
            let prefix: String
            switch window.kind {
            case .slackWorkspace:
                prefix = "workspace"
            case .slackChannel:
                prefix = "channel"
            case .slackDM:
                prefix = "dm"
            case .window, .terminalTab, .chromeTab, .messagesChat:
                prefix = "item"
            }
            let subtitle = window.subtitle.map { ", \($0)" } ?? ""
            return "\(prefix) \(title)\(subtitle), Slack. \(position)\(state)"
        }
        if window.isMessagesItem {
            let subtitle = window.subtitle.map { ", \($0)" } ?? ""
            return "message \(title)\(subtitle), Messages. \(position)\(state)"
        }
        return "\(title)\(app). \(position)\(state)"
    }

    var body: some View {
        HStack(spacing: 12) {
            // App icon (cached)
            if let icon = window.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    if let badgeText = rowBadgeText {
                        Text(badgeText)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.12))
                            .clipShape(Capsule())
                    }

                    Text(window.title.isEmpty ? window.ownerName : window.title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.primary)
                }

                if let subtitle = window.subtitle {
                    Text("\(subtitle) · \(window.ownerName)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                } else if !window.title.isEmpty {
                    Text(window.ownerName)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }

            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isSelected ? Color.accentColor.opacity(0.3) : Color.clear)
        .cornerRadius(4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint(accessibilityHintText)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : [.isButton])
    }

    private var rowBadgeText: String? {
        if window.isTab {
            return "TAB"
        }

        if let slackBadge = window.slackBadgeText {
            return slackBadge
        }

        return window.messagesBadgeText
    }

    private var accessibilityHintText: String {
        switch window.kind {
        case .terminalTab, .chromeTab:
            return "Press Enter to switch to this tab"
        case .slackWorkspace:
            return "Press Enter to switch to this Slack workspace"
        case .slackChannel:
            return "Press Enter to open this Slack channel"
        case .slackDM:
            return "Press Enter to open this Slack direct message"
        case .messagesChat:
            return "Press Enter to open this Messages chat"
        case .window:
            return "Press Enter to switch to this window"
        }
    }
}
