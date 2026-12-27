import SwiftUI

/// The four app languages used by the Android app.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en", malay = "ms", chinese = "zh", tamil = "ta"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .english: "EN"
        case .malay: "BM"
        case .chinese: "中文"
        case .tamil: "தமிழ்"
        }
    }

    var fullName: String {
        switch self {
        case .english: "English"
        case .malay: "Bahasa Melayu"
        case .chinese: "中文"
        case .tamil: "தமிழ்"
        }
    }

    /// Used by system controls such as the date picker.
    var locale: Locale {
        switch self {
        case .english: Locale(identifier: "en_GB")
        case .malay: Locale(identifier: "ms_MY")
        case .chinese: Locale(identifier: "zh_Hans")
        case .tamil: Locale(identifier: "ta_IN")
        }
    }

    /// Picks the text for this language; falls back to English.
    func text(_ en: String, _ ms: String? = nil, _ zh: String? = nil, _ ta: String? = nil) -> String {
        switch self {
        case .english: en
        case .malay: ms ?? en
        case .chinese: zh ?? en
        case .tamil: ta ?? en
        }
    }
}

/// Language dropdown shown at the top right of the login page (same as Android).
/// The list opens straight down under the button.
struct LanguageDropdown: View {
    @Binding var language: AppLanguage
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "globe")
                        .font(.system(size: 16, weight: .semibold))
                    Text(language.shortName)
                        .font(.system(size: 12, weight: .bold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(AppColors.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .frame(width: 100)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppColors.primary.opacity(0.25)))
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Language")

            if expanded {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(AppLanguage.allCases) { item in
                        Button {
                            language = item
                            withAnimation(.easeOut(duration: 0.15)) { expanded = false }
                        } label: {
                            Text(item.fullName)
                                .font(.body.weight(item == language ? .bold : .regular))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(width: 180)
                .padding(.vertical, 4)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}
