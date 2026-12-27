import SwiftUI

// Controls used by My Profile and My Learning.

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(.white)
            .background(AppColors.primary.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4), in: .rect(cornerRadius: 12))
    }
}

/// A coloured message box: red for a problem, green for success.
struct MessageBox: View {
    let text: String
    let isError: Bool

    var body: some View {
        Label(text, systemImage: isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
            .font(.subheadline)
            .foregroundStyle(isError ? AppColors.error : AppColors.success)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isError ? AppColors.errorBackground : AppColors.successBackground, in: .rect(cornerRadius: 10))
    }
}

/// A field with its label on top and, when needed, the problem in red underneath.
struct FormField<Content: View>: View {
    let label: String
    var problem: String?
    var isLocked = false
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            content
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                .background(Color(isLocked ? .systemGray6 : .systemBackground), in: .rect(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(problem == nil ? Color(.systemGray3) : AppColors.error, lineWidth: problem == nil ? 1 : 2)
                }
            if let problem { Text(problem).font(.footnote).foregroundStyle(AppColors.error) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Password entry with a show/hide button.
struct PasswordInput: View {
    let label: String
    @Binding var text: String
    var contentType: UITextContentType = .password
    /// Grey text inside the empty field. Pass "" when the label above is long enough to be cut off here.
    var placeholder: String?
    @State private var isShown = false

    var body: some View {
        HStack {
            Group {
                if isShown {
                    TextField(label, text: $text, prompt: Text(placeholder ?? label))
                } else {
                    SecureField(label, text: $text, prompt: Text(placeholder ?? label))
                }
            }
            .textContentType(contentType)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            Button { isShown.toggle() } label: {
                Image(systemName: isShown ? "eye.slash" : "eye").frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(isShown
                ? tr("Hide password", "Sembunyikan kata laluan", "隐藏密码", "கடவுச்சொல்லை மறைக்கவும்")
                : tr("Show password", "Tunjuk kata laluan", "显示密码", "கடவுச்சொல்லைக் காட்டவும்"))
        }
    }
}

/// Language menu for the navigation bar. The login page has its own dropdown.
struct LanguageMenu: View {
    @Environment(SessionStore.self) private var sessionStore

    var body: some View {
        Menu {
            ForEach(AppLanguage.allCases) { language in
                Button { sessionStore.chooseLanguage(language) } label: {
                    if language == LanguageStore.shared.current {
                        Label(language.fullName, systemImage: "checkmark")
                    } else {
                        Text(language.fullName)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "globe")
                Text(LanguageStore.shared.current.shortName).fontWeight(.bold)
                Image(systemName: "chevron.down").font(.caption)
            }
            .font(.subheadline)
            .foregroundStyle(AppColors.primary)
            .padding(.horizontal, 4)
            .frame(minHeight: 44)
        }
        .accessibilityLabel(tr("Language", "Bahasa", "语言", "மொழி") + ": " + LanguageStore.shared.current.fullName)
    }
}

/// Covers the screen while something is being saved, so it cannot be sent twice.
struct SavingOverlay: View {
    let text: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().controlSize(.large)
                Text(text).font(.headline)
            }
            .padding(28)
            .background(Color(.systemBackground), in: .rect(cornerRadius: 18))
        }
    }
}

/// The patient's coin total, shown in My Profile and My Learning.
struct CoinCard: View {
    let coins: Int?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("Coin Collection", "Kutipan Syiling", "金币收集", "நாணய சேகரிப்பு")).foregroundStyle(.white.opacity(0.85))
                Text(verbatim: coins.map(String.init) ?? "-").font(.largeTitle.bold()).foregroundStyle(AppColors.coin)
                Text(tr("Coins earned from education videos", "Syiling daripada video pendidikan", "通过教育视频获得的金币", "கல்வி வீடியோக்களிலிருந்து பெற்ற நாணயங்கள்"))
                    .font(.footnote).foregroundStyle(.white.opacity(0.8))
            }
            Spacer()
            Image(systemName: "dollarsign.circle.fill").font(.system(size: 42)).foregroundStyle(AppColors.coin).accessibilityHidden(true)
        }
        .padding(16)
        .background(AppColors.coinCard, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}
