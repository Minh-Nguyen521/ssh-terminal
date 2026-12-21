import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case light
    case dark
    case system

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        case .system: return "System"
        }
    }
}

struct TerminalPalette {
    let background: Color
    let foreground: Color
    let cursor: Color
}

extension AppTheme {

    /// Colors used by the terminal view for a given theme.
    var terminalPalette: TerminalPalette {
        switch self {
        case .light:
            return TerminalPalette(
                background: Color(red: 1.0, green: 1.0, blue: 1.0),
                foreground: Color(red: 0.1, green: 0.1, blue: 0.12),
                cursor: Color(red: 0.0, green: 0.45, blue: 0.9)
            )
        case .dark:
            return TerminalPalette(
                background: Color(red: 0.08, green: 0.08, blue: 0.1),
                foreground: Color(red: 0.92, green: 0.93, blue: 0.94),
                cursor: Color(red: 0.3, green: 0.8, blue: 1.0)
            )
        case .system:
            // Use dark colors as fallback; callers should use
            // `AppTheme.palette(for:colorScheme:)` to respect system appearance.
            return AppTheme.dark.terminalPalette
        }
    }

    /// Resolves the palette for a system-dependent theme.
    static func palette(for theme: AppTheme, colorScheme: ColorScheme) -> TerminalPalette {
        let resolved: AppTheme = theme == .system
            ? (colorScheme == .dark ? .dark : .light)
            : theme
        return resolved.terminalPalette
    }
}
