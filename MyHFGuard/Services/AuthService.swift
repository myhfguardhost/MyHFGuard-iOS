import Foundation

struct PatientSession: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    /// The Supabase account id; every patient table uses it.
    let patientId: String
    let email: String
    /// The User ID the patient signs in with, e.g. P002.
    let assignedUserId: String
}

enum LoginError: Error {
    case invalidUserId
    case missingPassword
    case wrongCredentials
    case notActivated
    case adminAccount
    case notPatient
    case websiteAccount
    case tooManyAttempts
    case server
    case network
    case timeout
    case unknown

    /// Same wording as the Android app (LoginScreen.kt + UserFacingError.kt).
    func message(_ l: AppLanguage) -> String {
        let signInPrefix = l.text("Unable to sign in.", "Tidak dapat log masuk.", "无法登录。", "உள்நுழைய முடியவில்லை.")
        switch self {
        case .invalidUserId:
            return l.text("Enter a valid User ID, for example P002.",
                          "Masukkan ID Pengguna yang sah, contohnya P002.",
                          "请输入有效的用户 ID，例如 P002。",
                          "P002 போன்ற சரியான பயனர் ID-ஐ உள்ளிடவும்.")
        case .missingPassword:
            return l.text("Please enter your password.", "Sila masukkan kata laluan.", "请输入密码。", "கடவுச்சொல்லை உள்ளிடவும்.")
        case .wrongCredentials:
            return l.text("Incorrect User ID or password.",
                          "ID Pengguna atau kata laluan tidak betul.",
                          "用户 ID 或密码不正确。",
                          "பயனர் ID அல்லது கடவுச்சொல் தவறானது.")
        case .notActivated:
            return l.text("This patient account has not been activated. Please contact the administrator.",
                          "Akaun pesakit ini belum diaktifkan. Sila hubungi pentadbir.",
                          "此患者账户尚未启用，请联系管理员。",
                          "இந்த நோயாளர் கணக்கு செயல்படுத்தப்படவில்லை. நிர்வாகியை தொடர்புகொள்ளவும்.")
        case .adminAccount:
            return l.text("This is an admin account. Please use the admin website.",
                          "Ini akaun pentadbir. Sila gunakan laman web pentadbir.",
                          "这是管理员账户，请使用管理员网站。",
                          "இது நிர்வாகி கணக்கு. நிர்வாக இணையதளத்தைப் பயன்படுத்தவும்.")
        case .notPatient:
            return l.text("This account is not authorised as a patient. Please contact the administrator.",
                          "Akaun ini tidak dibenarkan sebagai pesakit. Sila hubungi pentadbir.",
                          "此账户无患者登录权限，请联系管理员。",
                          "இந்த கணக்கிற்கு நோயாளர் அணுகல் அனுமதி இல்லை. நிர்வாகியை தொடர்புகொள்ளவும்.")
        case .websiteAccount:
            return l.text("This User ID is for the MyHFGuard website. Please log in on the website.",
                          "ID Pengguna ini untuk laman web MyHFGuard. Sila log masuk di laman web.",
                          "此用户 ID 仅供 MyHFGuard 网站使用，请在网站上登录。",
                          "இந்த பயனர் ID MyHFGuard இணையதளத்திற்கானது. இணையதளத்தில் உள்நுழையவும்.")
        case .tooManyAttempts:
            return signInPrefix + " " + l.text("Too many attempts. Please wait a moment and try again.",
                                               "Terlalu banyak percubaan. Sila tunggu sebentar dan cuba lagi.",
                                               "尝试次数过多，请稍后再试。",
                                               "அதிகமான முயற்சிகள். சிறிது நேரம் காத்திருந்து மீண்டும் முயற்சிக்கவும்.")
        case .server:
            return signInPrefix + " " + l.text("The service is temporarily unavailable. Please try again later.",
                                               "Perkhidmatan tidak tersedia buat sementara waktu. Sila cuba lagi kemudian.",
                                               "服务暂时不可用，请稍后重试。",
                                               "சேவை தற்காலிகமாகக் கிடைக்கவில்லை. பின்னர் மீண்டும் முயற்சிக்கவும்.")
        case .network:
            return signInPrefix + " " + l.text("Check your Wi-Fi or mobile data connection and try again.",
                                               "Semak sambungan Wi-Fi atau data mudah alih anda dan cuba lagi.",
                                               "请检查 Wi-Fi 或移动数据连接后重试。",
                                               "Wi-Fi அல்லது மொபைல் தரவு இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.")
        case .timeout:
            return signInPrefix + " " + l.text("The connection took too long. Check your connection and refresh to confirm the latest information before trying again.",
                                               "Sambungan mengambil masa terlalu lama. Semak sambungan dan muat semula untuk mengesahkan maklumat terkini sebelum mencuba lagi.",
                                               "连接超时，请检查网络并刷新以确认最新信息后再试。",
                                               "இணைப்புக்கு அதிக நேரம் ஆனது. இணைப்பைச் சரிபார்த்து, மீண்டும் முயல்வதற்கு முன் புதுப்பித்து சமீபத்திய தகவலை உறுதிசெய்யவும்.")
        case .unknown:
            return l.text("Login failed. Please check your User ID, password and internet connection.",
                          "Log masuk gagal. Sila semak ID Pengguna, kata laluan dan sambungan internet.",
                          "登录失败。请检查用户 ID、密码和网络连接。",
                          "உள்நுழைவு தோல்வியடைந்தது. பயனர் ID, கடவுச்சொல் மற்றும் இணைய இணைப்பைச் சரிபார்க்கவும்.")
        }
    }
}

/// Signs patients in with the same Supabase Auth flow as the Android app:
/// the User ID (e.g. P002) is turned into a hidden email such as p002@patients.myhfguard.local.
struct AuthService {
    private let session: URLSession

    init(session: URLSession? = nil) {
        // Ephemeral: the sign-in reply is not written to the phone's web cache.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 90
        self.session = session ?? URLSession(configuration: config)
    }

    func signIn(userIdInput: String, password: String) async throws -> PatientSession {
        let userId = Self.normalizeUserId(userIdInput)
        guard userId.range(of: "^[a-z0-9][a-z0-9._-]{2,29}$", options: .regularExpression) != nil else {
            throw LoginError.invalidUserId
        }
        guard !password.isEmpty else { throw LoginError.missingPassword }

        var lastError: LoginError = .unknown
        let domains = [AppConfig.patientLoginDomain, AppConfig.legacyPatientLoginDomain]

        for domain in domains {
            let email = "\(userId)@\(domain)"
            let (status, json) = try await requestToken(email: email, password: password)

            if (200..<300).contains(status), let token = json["access_token"] as? String, !token.isEmpty {
                do {
                    return try makeSession(json: json, email: email, userId: userId)
                } catch {
                    // The account exists but may not use this app, so do not leave it signed in.
                    await revoke(accessToken: token)
                    throw error
                }
            }

            lastError = Self.mapError(status: status, json: json)
            // Only a wrong ID or password can be fixed by trying the older domain.
            guard case .wrongCredentials = lastError else { break }
        }
        throw lastError
    }

    func requestPasswordHelp(userId: String) async -> Bool {
        var request = URLRequest(url: AppConfig.apiBaseURL.appending(path: "api/patient/password-help"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["userId": Self.normalizeUserId(userId)])
        request.timeoutInterval = 75 // The free server can need up to a minute to wake up.
        guard let (_, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse else { return false }
        // 404 means an unknown User ID. It counts as sent, so nobody can test which IDs exist.
        return (200..<300).contains(http.statusCode) || http.statusCode == 404
    }

    // MARK: - Private

    private func revoke(accessToken: String) async {
        var request = URLRequest(url: URL(string: "auth/v1/logout?scope=local", relativeTo: AppConfig.supabaseURL)!)
        request.httpMethod = "POST"
        request.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        _ = try? await session.data(for: request)
    }

    private func requestToken(email: String, password: String) async throws -> (Int, [String: Any]) {
        var components = URLComponents(url: AppConfig.supabaseURL.appending(path: "auth/v1/token"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "grant_type", value: "password")]

        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(AppConfig.supabaseAnonKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["email": email, "password": password])

        do {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            return (status, json)
        } catch let error as URLError where error.code == .timedOut {
            throw LoginError.timeout
        } catch {
            throw LoginError.network
        }
    }

    private func makeSession(json: [String: Any], email: String, userId: String) throws -> PatientSession {
        let user = json["user"] as? [String: Any] ?? [:]
        guard let refreshToken = json["refresh_token"] as? String, !refreshToken.isEmpty else { throw LoginError.unknown }
        guard let patientId = user["id"] as? String, !patientId.isEmpty else { throw LoginError.unknown }

        let appMetadata = user["app_metadata"] as? [String: Any] ?? [:]
        let role = ((appMetadata["role"] as? String) ?? "patient").lowercased()
        if role == "admin" { throw LoginError.adminAccount }
        if !role.isEmpty && role != "patient" { throw LoginError.notPatient }
        if (appMetadata["login_platform"] as? String)?.lowercased() == "web" { throw LoginError.websiteAccount }

        return PatientSession(
            accessToken: json["access_token"] as? String ?? "",
            refreshToken: refreshToken,
            patientId: patientId,
            email: email,
            assignedUserId: userId.uppercased()
        )
    }

    private static func mapError(status: Int, json: [String: Any]) -> LoginError {
        let code = ((json["error_code"] as? String) ?? (json["code"] as? String) ?? "").lowercased()
        let message = ((json["error_description"] as? String) ?? (json["msg"] as? String) ?? (json["message"] as? String) ?? "").lowercased()

        if status == 429 { return .tooManyAttempts }
        if status >= 500 { return .server }
        if code.contains("email_not_confirmed") || message.contains("email not confirmed") { return .notActivated }
        if code.contains("invalid_credentials") || message.contains("invalid login credentials") || status == 400 || status == 401 {
            return .wrongCredentials
        }
        return .unknown
    }

    static func normalizeUserId(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let beforeAt = trimmed.split(separator: "@", maxSplits: 1).first.map(String.init) ?? ""
        return beforeAt.lowercased()
    }
}
