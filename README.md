# FFWF - Fast Fuzzy Window Finder

**An [Intelligrit Labs](https://intelligrit.com#labs) Project**

<p align="center">
  <img src="logo.png" alt="FFWF logo" width="200">
</p>

A blazing-fast macOS menu bar app for switching windows with fuzzy search. Built with Swift and SwiftUI for maximum performance.

![macOS](https://img.shields.io/badge/macOS-14.0+-blue.svg)
![Swift](https://img.shields.io/badge/Swift-5.9+-orange.svg)
![License](https://img.shields.io/badge/license-MIT-green.svg)

## Features

- **Menu Bar App** - Always accessible, runs in the background
- **Configurable Global Hotkey** - Default: Option+Shift+Space (customizable in Settings)
- **Lightning-Fast Fuzzy Matching** - Search windows, tabs, chats, and app targets instantly
- **Multi-Term Search** - Space-separated terms for precise filtering
- **Smart Prioritization** - Exact and prefix matches ranked higher
- **Event-Driven Updates** - Window list updates automatically when apps launch/quit
- **Keyboard Navigation** - Arrow keys + Enter for quick switching
- **Visual Feedback** - App icons and highlighted selection
- **Accessibility Support** - Full VoiceOver support with screen reader announcements
- **App-Specific Targets** - Terminal tabs, Chrome tabs, Slack workspaces/channels/DMs, and Messages chats
- **Zero Overhead** - Background refresh only when popover is open

## Quick Start

See [QUICKSTART.md](QUICKSTART.md) for end-user installation and usage instructions.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 5.9+ (for building from source)

## Installation

### Option 1: Homebrew (Recommended)

```bash
# Add the tap
brew tap intelligrit/ffwf

# Install FFWF
brew install --cask ffwf

# Launch from Spotlight or Applications folder
open /Applications/FFWF.app
```

### Option 2: Install from Source

```bash
# Clone the repository
git clone https://github.com/intelligrit/ffwf.git
cd ffwf

# Build and install to /Applications
make install

# Launch from Spotlight or Applications folder
open /Applications/FFWF.app
```

### Option 3: Manual Build

```bash
# Build release version
make app

# Manually copy to Applications
cp -r FFWF.app /Applications/
```

### Uninstall

**Homebrew:**
```bash
brew uninstall --cask ffwf
brew untap intelligrit/ffwf
```

**From source:**
```bash
make uninstall
```

## Permissions

On first run, macOS will prompt for:

- **Accessibility** - Required to focus and raise windows (System Settings > Privacy & Security > Accessibility)
- **Screen Recording** - May be needed for window enumeration on some macOS versions

Grant these permissions when prompted, then restart the app.

## Usage

### Basic Workflow

1. **Launch** - FFWF appears as a magnifying glass icon in your menu bar
2. **Activate** - Click the icon or press your configured hotkey (default: Option+Shift+Space)
3. **Search** - Type to fuzzy filter windows, tabs, Slack targets, and Messages chats
4. **Navigate** - Use ↑/↓ arrow keys to select
5. **Switch** - Press Enter to activate the selected window
6. **Bring All Matching to Front** - Press **⌥ + Enter** (Option+Enter) or **⌘ + Enter** (Command+Enter), or click the **Bring All to Front** button to bring all matching windows and targets to the foreground at once
7. **Cancel** - Press Escape to hide without switching

### Settings & Customization

1. Right-click the menu bar icon (or press ⌘, from the menu)
2. Select **Settings...**
3. Configure your preferences:
   - **Global Hotkey**: Click the shortcut field and press your desired key combination
   - **Search Sources**: Toggle Slack workspaces/channels/DMs, Messages conversations, Google Chrome tabs, and Terminal tabs on or off according to your preference
   - **Startup**: Toggle Launch at Login
4. Changes apply immediately!

### Search Tips

- **Fuzzy matching**: Type any characters in order (e.g., "chme" matches "Chrome")
- **Multi-term search**: Use spaces to search multiple terms (e.g., "safari readme" matches "README.md - Safari")
- **Prefix boost**: Terms matching the start of words rank higher
- **Exact match**: Exact matches appear first
- **Targeted app search**: Queries like `slack dm`, `tab scratch`, or `messages jay` narrow to app-specific results

### Supported Targets

- **Standard windows**: Regular macOS app windows discovered through Accessibility APIs
- **Terminal**: Individual tabs in Terminal windows
- **Google Chrome**: Individual browser tabs
- **Slack**: Visible workspaces, channels, and direct messages
- **Messages**: Existing chats opened through Messages scripting and URL routing

## Development

### Project Structure

```
FFWF/
├── Sources/FFWF/
│   ├── FFWFApp.swift          # Main app, menu bar, hotkey registration
│   ├── ContentView.swift      # Popover UI, search, keyboard navigation
│   ├── WindowManager.swift    # Window enumeration, NSWorkspace observers
│   ├── WindowInfo.swift       # Window data model
│   ├── FuzzyMatcher.swift     # Fuzzy search algorithm with scoring
│   ├── HotkeyRecorder.swift   # Hotkey capture component
│   └── SettingsView.swift     # Settings UI with persistence
├── Makefile                   # Build automation
├── Package.swift              # Swift package manifest
└── README.md
```

### Building

```bash
# Build debug version
make build

# Build release version
make build-release

# Build app bundle
make app

# Build and code sign
make app-signed

# Run in debug mode
make run
```

### Architecture

**FuzzyMatcher**
- Sublime Text-inspired fuzzy matching algorithm
- Scores matches based on: consecutive characters, word boundaries, camelCase, position
- Concurrent processing for large window lists (50+ windows)
- Returns `nil` for non-matches to enable efficient filtering

**WindowManager**
- Uses AX API (`AXUIElement`) to enumerate windows per application
- NSWorkspace observers for app launch/quit/activate events
- 0.5s background refresh while popover is visible
- Parallel processing for both window enumeration and cached target refreshes
- Caches app icons for performance
- Uses app-specific integrations for Terminal, Chrome, Slack, and Messages targets

**ContentView**
- Real-time fuzzy filtering on every keystroke
- `ScrollViewReader` for smooth auto-scrolling to selection
- `@FocusState` ensures search field stays focused
- Progressive loading: shows first 10 results, "Show more" button for remainder
- VoiceOver announcements for accessibility

**HotkeyRecorder**
- Interactive keyboard shortcut capture
- Requires at least one modifier key
- Supports all modifiers: ⌃ (Control), ⌥ (Option), ⇧ (Shift), ⌘ (Command)
- Pretty display format with symbols

**SettingsView**
- UserDefaults persistence for hotkey preference
- NotificationCenter for live hotkey updates
- Dynamic re-registration without app restart

### Performance Optimizations

1. **Pre-lowercased Strings** - Window titles and search text are lowercased once during enumeration
2. **Concurrent Enumeration** - Processes applications in parallel
3. **Concurrent Target Refreshes** - Terminal, Chrome, Slack, and Messages target caches refresh in parallel
4. **Early Returns** - Fuzzy matcher bails on non-matches immediately
5. **Icon Caching** - App icons fetched once per app, not per window
6. **Event-Driven Updates** - NSWorkspace observers instead of constant polling
7. **Efficient Diffing** - SwiftUI List uses stable IDs for minimal re-renders

## Makefile Targets

```bash
make help          # Show available targets
make build         # Build debug version
make build-release # Build release version
make run           # Run in debug mode
make app           # Build macOS app bundle
make app-signed    # Build and code sign app bundle
make install       # Install to /Applications
make uninstall     # Remove from /Applications
make clean         # Clean build artifacts
make xcode         # Generate Xcode project
```

## Contributing

Contributions welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## Future Enhancements

- [ ] MRU (Most Recently Used) sorting option
- [ ] Window preview thumbnails on hover
- [ ] Custom app icon
- [ ] Blacklist/whitelist for specific apps
- [ ] Multiple hotkey profiles
- [ ] Export/import settings
- [ ] Additional app-specific targets beyond Terminal, Chrome, Slack, and Messages

## License

MIT License - see [LICENSE](LICENSE) file for details.

## About Intelligrit Labs

FFWF is developed by [Intelligrit Labs](https://intelligrit.com#labs), the R&D arm of Intelligrit LLC. We build tools for ourselves and release them for everyone. Intelligrit delivers AI-driven IT modernization for federal agencies.

Built with Swift and SwiftUI. Fuzzy matching algorithm inspired by Sublime Text's Goto Anything feature.

© 2025 Intelligrit, LLC
