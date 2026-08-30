import Foundation

/// Tracks when each window/tab/chat was last activated through FFWF so that
/// equal-score search results can be ordered most-recently-used first.
final class WindowRecency: ObservableObject {
    static let shared = WindowRecency()

    private let maxEntries = 500
    private let userDefaultsKey = "windowRecency"
    private let lock = NSLock()

    /// Source of truth, guarded by `lock`.
    private var store: [String: TimeInterval] = [:]

    /// Main-thread snapshot of `store` for SwiftUI. Stable key -> last activation time (seconds since 1970).
    @Published private(set) var lastActivation: [String: TimeInterval] = [:]

    init() {
        load()
    }

    /// Record that a window was just activated. Safe to call from any thread.
    func recordActivation(_ window: WindowInfo) {
        let key = window.recencyKey
        let now = Date().timeIntervalSince1970

        lock.lock()
        store[key] = now
        if store.count > maxEntries {
            // Drop the oldest entries beyond the cap
            let survivors = store.sorted { $0.value > $1.value }.prefix(maxEntries)
            store = Dictionary(uniqueKeysWithValues: survivors.map { ($0.key, $0.value) })
        }
        let snapshot = store
        lock.unlock()

        DispatchQueue.main.async {
            self.lastActivation = snapshot
            UserDefaults.standard.set(snapshot, forKey: self.userDefaultsKey)
        }
    }

    private func load() {
        if let saved = UserDefaults.standard.dictionary(forKey: userDefaultsKey) as? [String: TimeInterval] {
            store = saved
            lastActivation = saved
        }
    }
}
