import SwiftUI

/// Colours copied from the Android app theme (Theme.kt).
enum AppColors {
    static let primary = Color(red: 0x0D / 255, green: 0x7A / 255, blue: 0x5F / 255)          // Teal700
    static let primaryContainer = Color(red: 0xB7 / 255, green: 0xEE / 255, blue: 0xDE / 255)
    // Material 3 default error colours used by the Android error card.
    static let errorContainer = Color(red: 0xFF / 255, green: 0xDA / 255, blue: 0xD6 / 255)
    static let onErrorContainer = Color(red: 0x41 / 255, green: 0x00 / 255, blue: 0x02 / 255)
    static let background = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? .black : UIColor(red: 0xF7 / 255, green: 0xF9 / 255, blue: 0xFC / 255, alpha: 1)
    })

    // My Profile
    static let error = Color(red: 0xBA / 255, green: 0x1A / 255, blue: 0x1A / 255)
    static let errorBackground = errorContainer
    static let success = Color(red: 0x2E / 255, green: 0x7D / 255, blue: 0x32 / 255)
    static let successBackground = Color(red: 0xE8 / 255, green: 0xF5 / 255, blue: 0xE9 / 255)
    static let notice = Color(red: 0xB2 / 255, green: 0x5E / 255, blue: 0x00 / 255)
    static let noticeBackground = Color(red: 0xFF / 255, green: 0xF8 / 255, blue: 0xE1 / 255)
    static let coinCard = Color(red: 0x1A / 255, green: 0x25 / 255, blue: 0x35 / 255)
    static let coin = Color(red: 0xFF / 255, green: 0xD5 / 255, blue: 0x4F / 255)

    // My Learning: Android's blue, and a darker shade of it that is easy to read as text or a button
    static let learning = Color(red: 0x22 / 255, green: 0xB8 / 255, blue: 0xE6 / 255)
    static let learningDark = Color(red: 0x0B / 255, green: 0x76 / 255, blue: 0x9B / 255)
}
