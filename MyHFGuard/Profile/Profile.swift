import Foundation

/// One row of the `profiles` table.
struct Profile: Decodable, Equatable {
    var full_name: String?
    var age: Int?
    var date_of_birth: String?
    var ic: String?
    var systolic_bp: Int?
    var diastolic_bp: Int?
    var heart_rate: Int?
    var dry_weight: Double?
    var height: Double?
    var current_medication: String?
    var language: String?
    var coins: Int?
    var target_steps: Int?
    var profile_completed: Bool?
    var baseline_locked: Bool?

    var isLocked: Bool { profile_completed == true && baseline_locked == true }
}

struct ProfileService {
    let client: SupabaseClient

    func load(patientId: String) async throws -> Profile? {
        let rows: [Profile] = try await client.select("profiles", ["user_id": "eq.\(patientId)", "select": "*"])
        return rows.first
    }

    /// The lifetime total in the profile. Older profiles without it add up the video rewards.
    func coins(patientId: String, profile: Profile?) async -> Int? {
        if let coins = profile?.coins { return coins }
        struct Reward: Decodable { let coins_awarded: Int? }
        let rewards: [Reward]? = try? await client.select("education_video_rewards", ["user_id": "eq.\(patientId)", "select": "coins_awarded"])
        return rewards?.reduce(0) { $0 + ($1.coins_awarded ?? 10) }
    }

    /// Returns false when the database did not change any row.
    func save(patientId: String, exists: Bool, values: [String: Any]) async throws -> Bool {
        let changed: Int
        if exists {
            changed = try await client.update("profiles", ["user_id": "eq.\(patientId)"], values)
        } else {
            changed = try await client.upsert("profiles", onConflict: "user_id", values.merging(["user_id": patientId]) { a, _ in a })
        }
        return changed > 0
    }
}

/// What the patient typed, and the same checks as the Android app and the website.
struct ProfileForm: Equatable {
    enum Field: Hashable { case name, birthDate, ic, systolic, diastolic, heartRate, dryWeight, height }

    struct Problem: Equatable {
        let field: Field
        let message: LocalText
    }

    var name = ""
    var birthDate: Day?
    var ic = ""
    var systolic = ""
    var diastolic = ""
    var heartRate = ""
    var dryWeight = ""
    var height = ""
    var medication = ""

    init() {}

    init(_ profile: Profile) {
        name = profile.full_name ?? ""
        birthDate = profile.date_of_birth.flatMap { Day($0) }
        ic = profile.ic ?? ""
        systolic = profile.systolic_bp.map(String.init) ?? ""
        diastolic = profile.diastolic_bp.map(String.init) ?? ""
        heartRate = profile.heart_rate.map(String.init) ?? ""
        dryWeight = Self.text(profile.dry_weight)
        height = Self.text(profile.height)
        medication = profile.current_medication ?? ""
    }

    private static func text(_ value: Double?) -> String {
        guard let value else { return "" }
        return value == value.rounded() ? String(format: "%.0f", value) : String(value)
    }

    var bmi: Double? {
        guard let weight = Double(dryWeight), let height = Double(height), weight > 0, height > 0 else { return nil }
        return weight / (height / 100 * height / 100)
    }

    static func digits(_ text: String) -> String { String(text.filter { ("0"..."9").contains($0) }.prefix(3)) }

    /// Digits with one decimal point; a comma keypad also works.
    static func decimal(_ text: String) -> String {
        var hasPoint = false
        let kept = text.map { $0 == "," ? "." : $0 }.filter { c in
            if c == "." { defer { hasPoint = true }; return !hasPoint }
            return ("0"..."9").contains(c)
        }
        return String(kept.prefix(6))
    }

    var trimmedMedication: String? {
        let plain = medication.map { c -> Character in
            switch c {
            case "｜": "|"
            case "，": ","
            case "；": ";"
            case "（": "("
            case "）": ")"
            default: c
            }
        }
        let text = String(plain).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    func icProblem(today: Day = .today) -> MalaysianIC.Problem? {
        if case .problem(let problem) = MalaysianIC.check(ic, birthDate: birthDate, today: today) { return problem }
        return nil
    }

    /// The first field that must be fixed.
    func firstProblem(today: Day = .today) -> Problem? {
        func whole(_ text: String, _ range: ClosedRange<Int>) -> Bool { Int(text).map(range.contains) ?? false }
        func decimal(_ text: String, _ range: ClosedRange<Double>) -> Bool { Double(text).map(range.contains) ?? false }

        if name.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
            return Problem(field: .name, message: LocalText("Please enter a nickname of at least 2 letters.", "Sila masukkan nama panggilan sekurang-kurangnya 2 huruf.", "请输入至少 2 个字的昵称。", "குறைந்தது 2 எழுத்துகள் கொண்ட புனைப்பெயரை உள்ளிடுங்கள்."))
        }
        guard let birthDate else {
            return Problem(field: .birthDate, message: LocalText("Please choose your date of birth.", "Sila pilih tarikh lahir anda.", "请选择您的出生日期。", "உங்கள் பிறந்த தேதியைத் தேர்ந்தெடுக்கவும்."))
        }
        if !(1...120).contains(birthDate.age(on: today)) {
            return Problem(field: .birthDate, message: LocalText("Please check your date of birth. Your age must be from 1 to 120.", "Sila semak tarikh lahir anda. Umur mesti dari 1 hingga 120.", "请检查出生日期，年龄必须在 1 至 120 岁之间。", "உங்கள் பிறந்த தேதியைச் சரிபார்க்கவும். வயது 1 முதல் 120 வரை இருக்க வேண்டும்."))
        }
        if let problem = icProblem(today: today) { return Problem(field: .ic, message: problem.message) }
        if !whole(systolic, 60...250) {
            return Problem(field: .systolic, message: LocalText("Please enter a valid systolic BP from 60 to 250.", "Sila masukkan BP sistolik yang sah dari 60 hingga 250.", "请输入60至250之间的有效收缩压。", "60 முதல் 250 வரை சரியான சிஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடுங்கள்."))
        }
        if !whole(diastolic, 30...150) {
            return Problem(field: .diastolic, message: LocalText("Please enter a valid diastolic BP from 30 to 150.", "Sila masukkan BP diastolik yang sah dari 30 hingga 150.", "请输入30至150之间的有效舒张压。", "30 முதல் 150 வரை சரியான டயஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடுங்கள்."))
        }
        if Int(systolic)! <= Int(diastolic)! {
            return Problem(field: .diastolic, message: LocalText("Systolic BP must be higher than diastolic BP.", "BP sistolik mesti lebih tinggi daripada BP diastolik.", "收缩压必须高于舒张压。", "சிஸ்டாலிக் அழுத்தம் டயஸ்டாலிக் அழுத்தத்தை விட அதிகமாக இருக்க வேண்டும்."))
        }
        if !whole(heartRate, 30...220) {
            return Problem(field: .heartRate, message: LocalText("Please enter a valid heart rate from 30 to 220 bpm.", "Sila masukkan kadar jantung yang sah dari 30 hingga 220 bpm.", "请输入30至220 bpm之间的有效心率。", "30 முதல் 220 bpm வரை சரியான இதயத் துடிப்பை உள்ளிடுங்கள்."))
        }
        if !decimal(dryWeight, 20...300) {
            return Problem(field: .dryWeight, message: LocalText("Please enter a valid dry weight from 20 to 300 kg.", "Sila masukkan berat kering yang sah dari 20 hingga 300 kg.", "请输入20至300公斤之间的有效干体重。", "20 முதல் 300 கிலோ வரை சரியான உலர் எடையை உள்ளிடுங்கள்."))
        }
        if !decimal(height, 100...250) {
            return Problem(field: .height, message: LocalText("Please enter a valid height from 100 to 250 cm.", "Sila masukkan tinggi yang sah dari 100 hingga 250 cm.", "请输入100至250厘米之间的有效身高。", "100 முதல் 250 செ.மீ. வரை சரியான உயரத்தை உள்ளிடுங்கள்."))
        }
        return nil
    }

    /// The columns to save, or nil when the form still has a problem.
    func submission(language: AppLanguage, today: Day = .today) -> [String: Any]? {
        guard firstProblem(today: today) == nil, let birthDate, let bmi,
              case .valid(let card) = MalaysianIC.check(ic, birthDate: birthDate, today: today),
              let sys = Int(systolic), let dia = Int(diastolic), let pulse = Int(heartRate),
              let weight = Double(dryWeight), let tall = Double(height) else { return nil }
        return [
            "full_name": name.trimmingCharacters(in: .whitespacesAndNewlines),
            "age": birthDate.age(on: today),
            "date_of_birth": birthDate.iso,
            "ic": card.formatted,
            "systolic_bp": sys,
            "diastolic_bp": dia,
            "heart_rate": pulse,
            "dry_weight": weight,
            "height": tall,
            "bmi": bmi,
            "current_medication": medicationValue,
            "language": language.rawValue,
            "profile_completed": true,
            "baseline_locked": true,
        ]
    }

    /// JSON null, not a missing key, so an emptied medication is really cleared.
    var medicationValue: Any { trimmedMedication ?? NSNull() }
}
