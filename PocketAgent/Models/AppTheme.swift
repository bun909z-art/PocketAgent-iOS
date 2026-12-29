import SwiftUI

/// Six accent palettes inspired by DSH Go's theming options.
enum AccentPalette: String, Codable, CaseIterable, Identifiable, Sendable {
    case ocean
    case terracotta
    case emerald
    case nebula
    case solar
    case rose

    var id: String { rawValue }

    var name: String {
        switch self {
        case .ocean: return "Deep Ocean"
        case .terracotta: return "Terracotta"
        case .emerald: return "Emerald"
        case .nebula: return "Violet Nebula"
        case .solar: return "Amber Solar"
        case .rose: return "Rose Quartz"
        }
    }

    var color: Color {
        switch self {
        case .ocean: return Color(hexString: "#2563EB")
        case .terracotta: return Color(hexString: "#D97706")
        case .emerald: return Color(hexString: "#059669")
        case .nebula: return Color(hexString: "#7C3AED")
        case .solar: return Color(hexString: "#EA580C")
        case .rose: return Color(hexString: "#E11D48")
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Color {
    init(hexString: String) {
        let cleaned = hexString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var rgbValue: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgbValue)

        let r: Double
        let g: Double
        let b: Double
        if cleaned.count == 6 {
            r = Double((rgbValue & 0xFF0000) >> 16) / 255.0
            g = Double((rgbValue & 0x00FF00) >> 8) / 255.0
            b = Double(rgbValue & 0x0000FF) / 255.0
        } else {
            r = 0.15
            g = 0.39
            b = 0.92
        }
        self.init(red: r, green: g, blue: b)
    }
}
