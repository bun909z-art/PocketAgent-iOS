import Foundation

/// Atomic JSON persistence in Application Support for sessions, channels, agents, and settings.
final class PersistenceService: Sendable {
    static let shared = PersistenceService()

    private let baseDirectory: URL

    init(directory: URL? = nil) {
        if let directory {
            self.baseDirectory = directory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.baseDirectory = appSupport.appendingPathComponent("PocketAgent", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        var excludedURL = baseDirectory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? excludedURL.setResourceValues(values)
    }

    func save<T: Encodable>(_ value: T, to filename: String) {
        let url = baseDirectory.appendingPathComponent(filename)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func load<T: Decodable>(_ type: T.Type, from filename: String) -> T? {
        let url = baseDirectory.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(T.self, from: data)
    }
}

/// Non-secret application preferences stored in JSON.
struct AppPreferences: Codable, Equatable, Sendable {
    var language: AppLanguage = .vietnamese
    var accentPalette: AccentPalette = .ocean
    var appearanceMode: AppearanceMode = .system
    var activeChannelID: UUID?
    var activeAgentID: UUID?
    var autoExpandThinking: Bool = false
    var hapticFeedbackEnabled: Bool = true
    var streamSmoothScroll: Bool = true
}
