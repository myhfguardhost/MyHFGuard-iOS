import Foundation

/// Checks a MyKad number (YYMMDD-PB-###G) without the network. Same rules as
/// the Android app and the website. It catches typing mistakes; it cannot prove
/// that the number belongs to this person.
enum MalaysianIC {
    enum Problem: Equatable {
        case empty, length, birthDate, placeCode, doesNotMatchBirthDate

        var message: LocalText {
            switch self {
            case .empty: LocalText("Please enter your IC number.", "Sila masukkan nombor IC anda.", "请输入您的身份证号码。", "உங்கள் அடையாள அட்டை எண்ணை உள்ளிடுங்கள்.")
            case .length: LocalText("A MyKad number has 12 digits, e.g. 850312-14-5678.", "Nombor MyKad mempunyai 12 digit, contoh 850312-14-5678.", "MyKad 号码有 12 位数字，例如 850312-14-5678。", "MyKad எண்ணில் 12 இலக்கங்கள் உள்ளன, எ.கா. 850312-14-5678.")
            case .birthDate: LocalText("The first 6 digits must be your birth date (YYMMDD). Please check them.", "6 digit pertama mesti tarikh lahir anda (YYMMDD). Sila semak.", "前 6 位数字必须是您的出生日期（年年月月日日），请检查。", "முதல் 6 இலக்கங்கள் உங்கள் பிறந்த தேதி (YYMMDD) ஆக இருக்க வேண்டும். சரிபார்க்கவும்.")
            case .placeCode: LocalText("Digits 7 and 8 (place of birth) are not valid. Please check your IC.", "Digit ke-7 dan ke-8 (tempat lahir) tidak sah. Sila semak IC anda.", "第 7 和第 8 位数字（出生地代码）不正确，请检查身份证号码。", "7, 8 ஆம் இலக்கங்கள் (பிறந்த இடம்) சரியில்லை. உங்கள் அடையாள அட்டையைச் சரிபார்க்கவும்.")
            case .doesNotMatchBirthDate: LocalText("Your IC number does not match your date of birth. Please check both.", "Nombor IC anda tidak sepadan dengan tarikh lahir anda. Sila semak kedua-duanya.", "身份证号码与出生日期不一致，请检查两者。", "உங்கள் அடையாள அட்டை எண் பிறந்த தேதியுடன் பொருந்தவில்லை. இரண்டையும் சரிபார்க்கவும்.")
            }
        }
    }

    struct MyKad: Equatable {
        let formatted: String
        /// The IC has a two-digit year, so there can be two dates (19xx and 20xx).
        let birthDates: [Day]
        /// The birth date, or nil when the century is not certain.
        var certainBirthDate: Day? { birthDates.count == 1 ? birthDates[0] : nil }
    }

    enum Result: Equatable {
        case valid(MyKad)
        case problem(Problem)
    }

    private static func isDigit(_ c: Character) -> Bool { ("0"..."9").contains(c) }

    private static func isIssuedPlaceCode(_ code: Int) -> Bool {
        switch code {
        case 1...16, 21...68, 71, 72, 74...79, 82...93, 98, 99: true
        default: false
        }
    }

    static func check(_ input: String, birthDate: Day? = nil, today: Day = .today) -> Result {
        let compact = input.filter { !$0.isWhitespace && $0 != "-" }
        if compact.isEmpty { return .problem(.empty) }
        guard compact.count == 12, compact.allSatisfy(isDigit) else { return .problem(.length) }

        let digits = compact.map { $0.wholeNumberValue! }
        func pair(_ i: Int) -> Int { digits[i] * 10 + digits[i + 1] }
        let dates = [1900, 2000].compactMap { Day(year: $0 + pair(0), month: pair(2), day: pair(4)) }.filter { $0 <= today }
        if dates.isEmpty { return .problem(.birthDate) }
        if !isIssuedPlaceCode(pair(6)) { return .problem(.placeCode) }
        if let birthDate, !dates.contains(birthDate) { return .problem(.doesNotMatchBirthDate) }
        return .valid(MyKad(formatted: typed(compact), birthDates: dates))
    }

    /// Adds the dashes while the patient types on the number keypad.
    static func typed(_ input: String) -> String {
        let digits = Array(input.filter(isDigit).prefix(12))
        var out = ""
        for (i, c) in digits.enumerated() {
            if i == 6 || i == 8 { out.append("-") }
            out.append(c)
        }
        return out
    }

    /// Shows only the last 4 digits: ******-**-5678.
    static func masked(_ ic: String) -> String {
        if case .valid(let card) = check(ic) { return "******-**-" + card.formatted.suffix(4) }
        let text = ic.trimmingCharacters(in: .whitespaces)
        return String(repeating: "*", count: max(0, text.count - 4)) + text.suffix(4)
    }
}
