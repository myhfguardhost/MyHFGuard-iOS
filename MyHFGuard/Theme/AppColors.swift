import SwiftUI

/// Colours copied from the Android app theme (Theme.kt).
enum AppColors {
    static let primary = Color(red: 0x0D / 255, green: 0x7A / 255, blue: 0x5F / 255)          // Teal700
    static let primaryContainer = Color(red: 0xB7 / 255, green: 0xEE / 255, blue: 0xDE / 255)
    // Material 3 default error colours used by the Android error card.
    static let errorContainer = Color(red: 0xFF / 255, green: 0xDA / 255, blue: 0xD6 / 255)
    static let onErrorContainer = Color(red: 0x41 / 255, green: 0x00 / 255, blue: 0x02 / 255)
    static let background = Color(red: 0xF7 / 255, green: 0xF9 / 255, blue: 0xFC / 255)
}
