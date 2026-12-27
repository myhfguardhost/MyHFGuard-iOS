import Foundation

/// Patient-facing messages. They never contain server text, URLs or SQL.
enum UserFacingError {
    enum Action { case load, save, signIn, changePassword }

    static func http(_ status: Int, _ action: Action) -> LocalText {
        let reason: LocalText
        switch status {
        case 401: reason = LocalText("Please sign in again and retry.", "Sila log masuk semula dan cuba lagi.", "请重新登录后重试。", "மீண்டும் உள்நுழைந்து முயற்சிக்கவும்.")
        case 403: reason = LocalText("Your account cannot perform this action. Please contact your administrator.", "Akaun anda tidak dibenarkan melakukan tindakan ini. Sila hubungi pentadbir.", "您的账户无权执行此操作，请联系管理员。", "உங்கள் கணக்கில் இந்தச் செயலைச் செய்ய அனுமதி இல்லை. நிர்வாகியைத் தொடர்புகொள்ளவும்.")
        case 404: reason = LocalText("The requested information or service is unavailable. Please retry or contact your administrator.", "Maklumat atau perkhidmatan yang diminta tidak tersedia. Cuba lagi atau hubungi pentadbir.", "所需的信息或服务不可用，请重试或联系管理员。", "கோரிய தகவல் அல்லது சேவை கிடைக்கவில்லை. மீண்டும் முயலவும் அல்லது நிர்வாகியைத் தொடர்புகொள்ளவும்.")
        case 400, 422: reason = LocalText("The request could not be accepted. Check your details and try again. If it continues, contact your administrator.", "Permintaan tidak dapat diterima. Semak maklumat dan cuba lagi. Jika berterusan, hubungi pentadbir.", "请求未被接受，请检查填写的信息后重试。如果仍有问题，请联系管理员。", "கோரிக்கையை ஏற்க முடியவில்லை. விவரங்களைச் சரிபார்த்து மீண்டும் முயலவும். தொடர்ந்தால் நிர்வாகியைத் தொடர்புகொள்ளவும்.")
        case 409: reason = LocalText("This information may already exist or have changed. Refresh the page and check before trying again.", "Maklumat ini mungkin sudah wujud atau telah berubah. Muat semula halaman dan semak sebelum mencuba lagi.", "此信息可能已存在或已更改，请刷新页面并核对后再试。", "இந்தத் தகவல் ஏற்கனவே இருக்கலாம் அல்லது மாறியிருக்கலாம். பக்கத்தைப் புதுப்பித்துச் சரிபார்த்து மீண்டும் முயலவும்.")
        case 408, 504: reason = timeout
        case 429: reason = LocalText("Too many attempts. Please wait a moment and try again.", "Terlalu banyak percubaan. Sila tunggu sebentar dan cuba lagi.", "尝试次数过多，请稍后再试。", "அதிகமான முயற்சிகள். சிறிது நேரம் காத்திருந்து மீண்டும் முயற்சிக்கவும்.")
        case 500...599: reason = LocalText("The service is temporarily unavailable. Please try again later.", "Perkhidmatan tidak tersedia buat sementara waktu. Sila cuba lagi kemudian.", "服务暂时不可用，请稍后重试。", "சேவை தற்காலிகமாகக் கிடைக்கவில்லை. பின்னர் மீண்டும் முயற்சிக்கவும்.")
        default: reason = retry
        }
        return prefix(action) + reason
    }

    static func from(_ error: Error, _ action: Action) -> LocalText {
        if case APIError.http(let status, _) = error { return http(status, action) }
        if case APIError.signedOut = error { return http(401, action) }
        guard let urlError = error as? URLError else { return prefix(action) + retry }
        return prefix(action) + (urlError.code == .timedOut ? timeout : connection)
    }

    private static func prefix(_ action: Action) -> LocalText {
        switch action {
        case .load: LocalText("Unable to load your information.", "Tidak dapat memuatkan maklumat anda.", "无法加载您的信息。", "உங்கள் தகவலை ஏற்ற முடியவில்லை.")
        case .save: LocalText("Your changes could not be confirmed as saved.", "Simpanan perubahan anda tidak dapat disahkan.", "无法确认您的更改已保存。", "உங்கள் மாற்றங்கள் சேமிக்கப்பட்டதை உறுதிப்படுத்த முடியவில்லை.")
        case .signIn: LocalText("Unable to sign in.", "Tidak dapat log masuk.", "无法登录。", "உள்நுழைய முடியவில்லை.")
        case .changePassword: LocalText("The password change could not be confirmed.", "Penukaran kata laluan tidak dapat disahkan.", "无法确认密码是否已更改。", "கடவுச்சொல் மாற்றத்தை உறுதிப்படுத்த முடியவில்லை.")
        }
    }

    private static let connection = LocalText("Check your Wi-Fi or mobile data connection and try again.", "Semak sambungan Wi-Fi atau data mudah alih anda dan cuba lagi.", "请检查 Wi-Fi 或移动数据连接后重试。", "Wi-Fi அல்லது மொபைல் தரவு இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.")
    private static let timeout = LocalText("The connection took too long. Check your connection and refresh to confirm the latest information before trying again.", "Sambungan mengambil masa terlalu lama. Semak sambungan dan muat semula untuk mengesahkan maklumat terkini sebelum mencuba lagi.", "连接超时，请检查网络并刷新以确认最新信息后再试。", "இணைப்புக்கு அதிக நேரம் ஆனது. இணைப்பைச் சரிபார்த்து, மீண்டும் முயல்வதற்கு முன் புதுப்பித்து சமீபத்திய தகவலை உறுதிசெய்யவும்.")
    private static let retry = LocalText("Please refresh and try again. If the problem continues, contact your administrator.", "Sila muat semula dan cuba lagi. Jika masalah berterusan, hubungi pentadbir.", "请刷新后重试。如果问题仍然存在，请联系管理员。", "புதுப்பித்து மீண்டும் முயற்சிக்கவும். சிக்கல் தொடர்ந்தால் நிர்வாகியைத் தொடர்புகொள்ளவும்.")
}
