# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

FFWF (Fast Fuzzy Window Finder) is a macOS menu bar app for switching windows with fuzzy search. Built with Swift and SwiftUI, it runs persistently in the system tray and can be activated via global hotkey (Option+Shift+Space) or clicking the menu bar icon. The primary goal is maximum performance - fuzzy matching and UI updates must be instantaneous.

Build: standard `swift build` / `swift run`.

## Architecture

### Performance Considerations

- Fuzzy matching algorithm is O(n*m) worst case but optimized with early returns
- List uses `id` for efficient diffing - only changed items re-render
- Filtering happens synchronously on main thread (fast enough for typical window counts)
- If performance degrades with many windows, consider:
  - Debouncing search input (add 50ms delay)
  - Moving filtering to background thread with `Task`
  - Limiting displayed results to top 50

### macOS Permissions

The app requires:
- **Accessibility**: To focus and raise windows via AX API
- **Screen Recording**: May be required for `CGWindowListCopyWindowInfo` on some macOS versions

Permissions are declared in Info.plist with usage descriptions.

### Global Hotkey Implementation

- Uses Carbon Event Manager APIs (`RegisterEventHotKey`, `InstallEventHandler`)
- Default: Option+Shift+Space (can be modified in `registerGlobalHotkey()`)
- Registered on app launch, works system-wide
- Shows popover when triggered
