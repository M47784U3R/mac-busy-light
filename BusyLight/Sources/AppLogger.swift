import Foundation

/// In-memory log so the "Development" settings tab can show recent activity
/// without needing Console.app. Also prints, so Xcode/Console still see it.
@MainActor
final class AppLogger: ObservableObject {
    static let shared = AppLogger()

    @Published private(set) var entries: [String] = []
    private let maxEntries = 500
    private let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    func log(_ message: String) {
        entries.append("[\(formatter.string(from: Date()))] \(message)")
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        print(message)
    }

    func clear() {
        entries.removeAll()
    }
}
