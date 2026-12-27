import Foundation
import Observation

@MainActor
@Observable
final class ProfileModel {
    enum LoadState: Equatable { case loading, failed(LocalText), loaded }

    struct Message: Equatable {
        let text: LocalText
        let isError: Bool
    }

    let session: PatientSession
    var form = ProfileForm()
    private(set) var loadState: LoadState = .loading
    private(set) var profile: Profile?
    private(set) var coins: Int?
    private(set) var isSaving = false
    private(set) var problem: ProfileForm.Problem?
    private(set) var message: Message?

    private let service: ProfileService

    init(client: SupabaseClient, session: PatientSession) {
        service = ProfileService(client: client)
        self.session = session
    }

    var isLocked: Bool { profile?.isLocked == true }

    /// Loads the profile. Refreshing keeps what the patient is still typing.
    func load() async {
        do {
            let fresh = try await service.load(patientId: session.patientId)
            let old = profile
            let before = old.map(ProfileForm.init) ?? ProfileForm()
            let after = fresh.map(ProfileForm.init) ?? ProfileForm()
            profile = fresh
            if fresh?.isLocked == true {
                let typedMedication = form.medication
                let isEditing = loadState == .loaded && typedMedication != before.medication
                form = after
                if isEditing { form.medication = typedMedication }
            } else if loadState != .loaded || form == before {
                form = after
            }
            if message?.isError == true { message = nil }
            loadState = .loaded
            showSavedICProblem()
            coins = await service.coins(patientId: session.patientId, profile: fresh)
        } catch is CancellationError {
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            let text = UserFacingError.from(error, .load)
            // Never show an empty form after a failed load: it looks like a new patient.
            if loadState == .loaded { message = Message(text: text, isError: true) } else { loadState = .failed(text) }
        }
    }

    func retry() async {
        loadState = .loading
        await load()
    }

    /// The hospital may unlock a profile because its saved IC is not valid.
    private func showSavedICProblem() {
        guard let profile, !profile.isLocked, let ic = profile.ic, !ic.trimmingCharacters(in: .whitespaces).isEmpty,
              form.ic == ic, let kind = form.icProblem() else { return }
        problem = .init(field: .ic, message: LocalText("Please update your IC number.", "Sila kemas kini nombor IC anda.", "请更新您的身份证号码。", "உங்கள் அடையாள அட்டை எண்ணைப் புதுப்பிக்கவும்.") + kind.message)
    }

    func problemText(_ field: ProfileForm.Field) -> String? { problem?.field == field ? problem?.message.text : nil }

    /// Called when the patient changes a field.
    func edited(_ field: ProfileForm.Field) {
        if problem?.field == field || (problem?.field == .ic && field == .birthDate) { problem = nil }
        message = nil
    }

    func typedIC(_ text: String) {
        let formatted = MalaysianIC.typed(text)
        guard formatted != form.ic else { return }
        form.ic = formatted
        edited(.ic)
        if form.birthDate == nil, case .valid(let card) = MalaysianIC.check(formatted), let date = card.certainBirthDate {
            form.birthDate = date
            edited(.birthDate)
        }
    }

    func check() -> Bool {
        problem = form.firstProblem()
        message = nil
        return problem == nil
    }

    /// Submits and locks the profile. Returns true when the database confirmed it.
    func submit() async -> Bool {
        guard !isSaving, loadState == .loaded, !isLocked, check(),
              let values = form.submission(language: LanguageStore.shared.current) else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            guard try await service.save(patientId: session.patientId, exists: profile != nil, values: values) else {
                message = Message(text: UserFacingError.http(404, .save), isError: true)
                return false
            }
            message = Message(text: LocalText("Profile submitted and locked successfully.", "Profil berjaya dihantar dan dikunci.", "个人资料已成功提交并锁定。", "சுயவிவரம் வெற்றிகரமாக சமர்ப்பிக்கப்பட்டு பூட்டப்பட்டது."), isError: false)
            return true
        } catch APIError.http(409, let body) where String(decoding: body, as: UTF8.self).contains("profiles_ic_unique") {
            problem = .init(field: .ic, message: LocalText("This IC number is already registered to another patient. Please check it, or ask the hospital staff for help.", "Nombor IC ini sudah didaftarkan oleh pesakit lain. Sila semak, atau minta bantuan kakitangan hospital.", "这个身份证号码已被另一位病人登记。请检查号码，或向医院职员寻求帮助。", "இந்த அடையாள அட்டை எண் ஏற்கனவே வேறொரு நோயாளிக்குப் பதிவு செய்யப்பட்டுள்ளது. சரிபார்க்கவும், அல்லது மருத்துவமனை ஊழியர்களிடம் உதவி கேளுங்கள்."))
        } catch {
            message = Message(text: UserFacingError.from(error, .save), isError: true)
        }
        return false
    }

    func saveMedication() async {
        guard !isSaving, isLocked else { return }
        isSaving = true
        defer { isSaving = false }
        message = nil
        let saved = form.trimmedMedication
        do {
            guard try await service.save(patientId: session.patientId, exists: true, values: ["current_medication": form.medicationValue]) else {
                message = Message(text: UserFacingError.http(404, .save), isError: true)
                return
            }
            profile?.current_medication = saved
            form.medication = saved ?? ""
            message = Message(text: LocalText("Current medication saved.", "Ubat semasa berjaya disimpan.", "目前药物已保存。", "தற்போதைய மருந்துகள் சேமிக்கப்பட்டன."), isError: false)
        } catch {
            message = Message(text: UserFacingError.from(error, .save), isError: true)
        }
    }
}
