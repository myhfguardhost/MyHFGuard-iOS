import SwiftUI

/// Patient sign-in page, matching the Android LoginScreen.
struct LoginView: View {
    @Environment(SessionStore.self) private var sessionStore
    @AppStorage("appLanguage") private var languageCode = AppLanguage.english.rawValue

    @State private var userId = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var loading = false
    @State private var loginError: LoginError?
    @State private var helpMessage: String?
    @State private var requestingHelp = false
    @FocusState private var userIdFocused: Bool
    @FocusState private var passwordFocused: Bool

    private let auth = AuthService()

    private var language: AppLanguage { AppLanguage(rawValue: languageCode) ?? .english }
    private var languageBinding: Binding<AppLanguage> {
        Binding(get: { language }, set: { languageCode = $0.rawValue })
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppColors.primary, AppColors.primaryContainer],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    Spacer().frame(height: 36)
                    header
                    Spacer().frame(height: 28)
                    loginCard
                    Spacer().frame(height: 36)
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .overlay(alignment: .topTrailing) {
            LanguageDropdown(language: languageBinding)
                .padding(12)
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Image("Logo")
                .resizable()
                .scaledToFill()
                .frame(width: 82, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .frame(width: 96, height: 96)
                .background(.white, in: RoundedRectangle(cornerRadius: 24))
                .accessibilityLabel(language.text("MyHFGuard Logo", "Logo MyHFGuard"))

            Text("MyHFGuard")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .padding(.top, 10)

            Text(language.text("Heart Failure Self-Care", "Penjagaan Kendiri Kegagalan Jantung", "心力衰竭自我护理", "இதய செயலிழப்பு சுய பராமரிப்பு"))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    /// Sign In only works after both User ID and password are typed (same as Android).
    private var canSignIn: Bool {
        !loading
            && !userId.trimmingCharacters(in: .whitespaces).isEmpty
            && !password.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var passwordHint: String {
        language.text("Password", "Kata Laluan", "密码", "கடவுச்சொல்")
    }

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(language.text("Welcome Back", "Selamat Kembali", "欢迎回来", "மீண்டும் வரவேற்கிறோம்"))
                .font(.title2.bold())
            Text(language.text(
                "Enter the User ID and password assigned by your administrator.",
                "Masukkan ID Pengguna dan kata laluan yang diberikan oleh pentadbir.",
                "请输入管理员分配的用户 ID 和密码。",
                "நிர்வாகி வழங்கிய பயனர் ID மற்றும் கடவுச்சொல்லை உள்ளிடவும்."
            ))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.top, 2)

            InputField(
                icon: "person.fill",
                label: language.text("User ID", "ID Pengguna", "用户 ID", "பயனர் ID"),
                isFocused: userIdFocused,
                hasText: !userId.isEmpty
            ) {
                // The label moves up when typing; the example "P002" shows inside.
                TextField(userIdFocused ? "P002" : "", text: $userId)
                    .focused($userIdFocused)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .textContentType(.username)
            }
            .padding(.top, 20)

            InputField(
                icon: "lock.fill",
                label: passwordHint,
                isFocused: passwordFocused,
                hasText: !password.isEmpty
            ) {
                HStack {
                    Group {
                        if showPassword {
                            TextField("", text: $password)
                        } else {
                            SecureField("", text: $password)
                        }
                    }
                    .focused($passwordFocused)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { if canSignIn { signIn() } }

                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                }
            }
            .padding(.top, 12)

            // Same as Android: error card in the error-container colour, between the fields and Sign In.
            if let loginError {
                Text(loginError.message(language))
                    .font(.footnote)
                    .foregroundStyle(AppColors.onErrorContainer)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.errorContainer, in: RoundedRectangle(cornerRadius: 8))
                    .padding(.top, 16)
            }

            Button(action: signIn) {
                ZStack {
                    if loading {
                        ProgressView().tint(.white)
                    } else {
                        Text(language.text("Sign In", "Log Masuk", "登录", "உள்நுழைக"))
                            .font(.headline)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(.white)
            }
            .disabled(!canSignIn)
            .opacity(canSignIn || loading ? 1 : 0.4)
            .padding(.top, loginError == nil ? 16 : 8)

            Button(action: askForHelp) {
                Text(language.text("Forgot password? Ask admin for help", "Lupa kata laluan? Minta bantuan pentadbir", "忘记密码？请求管理员协助", "கடவுச்சொல் மறந்துவிட்டதா? நிர்வாகியின் உதவியைப் பெறுங்கள்"))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppColors.primary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .disabled(requestingHelp)
            .padding(.top, 12)

            if let helpMessage {
                Text(helpMessage)
                    .font(.footnote)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }

            Text(language.text(
                "Only User IDs linked to a patient account can sign in.",
                "Nota: hanya ID Pengguna yang telah dipautkan kepada akaun boleh log masuk.",
                "只有已关联患者账户的用户 ID 才能登录。",
                "நோயாளர் கணக்குடன் இணைக்கப்பட்ட பயனர் ID-கள் மட்டுமே உள்நுழைய முடியும்."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, 12)
        }
        .padding(24)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
    }

    private func signIn() {
        guard canSignIn else { return }
        loginError = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                let session = try await auth.signIn(userIdInput: userId, password: password)
                sessionStore.save(session)
            } catch {
                loginError = (error as? LoginError) ?? .unknown
            }
        }
    }

    private func askForHelp() {
        guard !requestingHelp else { return }
        if userId.trimmingCharacters(in: .whitespaces).isEmpty {
            // Kept in English for every language, to match what the Android app shows today.
            // TODO: translate when the Android app is fixed:
            // ms "Masukkan ID Pengguna dahulu." zh "请先输入用户 ID。" ta "முதலில் பயனர் ID-ஐ உள்ளிடுங்கள்."
            helpMessage = "Enter your User ID first."
            return
        }
        requestingHelp = true
        Task {
            let ok = await auth.requestPasswordHelp(userId: userId)
            helpMessage = ok
                ? language.text("If your User ID is registered, your administrator will receive your password-help request.", "Jika ID anda berdaftar, pentadbir akan menerima permintaan bantuan kata laluan anda.", "如果用户 ID 已注册，管理员将收到您的密码协助请求。", "உங்கள் ID பதிவு செய்யப்பட்டிருந்தால், நிர்வாகி கடவுச்சொல் உதவிக் கோரிக்கையைப் பெறுவார்.")
                : language.text("Unable to send the request. Please try later or contact your administrator.", "Permintaan gagal dihantar. Cuba lagi atau hubungi pentadbir.", "无法发送请求，请稍后重试或联系管理员。", "கோரிக்கையை அனுப்ப முடியவில்லை. பின்னர் முயலவும் அல்லது நிர்வாகியை தொடர்புகொள்ளவும்.")
            requestingHelp = false
        }
    }
}

/// Outlined text field like Android's OutlinedTextField: the label sits inside the box,
/// then moves up to the top-left border when the user starts typing.
private struct InputField<Content: View>: View {
    let icon: String
    let label: String
    let isFocused: Bool
    let hasText: Bool
    @ViewBuilder var content: Content

    private var floating: Bool { isFocused || hasText }

    private var floatingLabelText: some View {
        Text(label)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 4)
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            content
        }
        .padding(.horizontal, 12)
        .frame(height: 56)
        .background(alignment: .leading) {
            // Label inside the box (before typing).
            Text(label)
                .foregroundStyle(.secondary)
                .padding(.leading, 42)
                .opacity(floating ? 0 : 1)
                .allowsHitTesting(false)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isFocused ? AppColors.primary : Color(.systemGray3), lineWidth: isFocused ? 2 : 1)
                // Cut a gap in the border behind the label, so the label needs no background.
                .mask {
                    ZStack(alignment: .topLeading) {
                        Rectangle().padding(-4)
                        floatingLabelText
                            .foregroundStyle(.clear)
                            .background(Color.black)
                            .offset(x: 12, y: -8)
                            .opacity(floating ? 1 : 0)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
        )
        .overlay(alignment: .topLeading) {
            // Label on the top-left border (while typing / after typing). Transparent background.
            floatingLabelText
                .foregroundStyle(isFocused ? AppColors.primary : .secondary)
                .offset(x: 12, y: -8)
                .opacity(floating ? 1 : 0)
                .allowsHitTesting(false)
        }
        .animation(.easeOut(duration: 0.15), value: floating)
        .animation(.easeOut(duration: 0.15), value: isFocused)
    }
}

#Preview {
    LoginView()
        .environment(SessionStore())
}
