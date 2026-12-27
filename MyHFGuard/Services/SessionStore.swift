import Foundation
import Observation

/// Holds the signed-in patient for the whole app, and decides which screen is shown:
/// login, profile check, first-time profile or the app.
@MainActor
@Observable
final class SessionStore {
    enum Stage: Equatable {
        case starting
        case signedOut
        case checkingProfile
        case profileCheckFailed(LocalText)
        case completingProfile
        case ready
    }

    let client: SupabaseClient
    private(set) var stage: Stage = .starting
    private(set) var session: PatientSession?

    init(client: SupabaseClient = SupabaseClient(storage: KeychainSessionStorage())) { self.client = client }

    func start() async {
        guard stage == .starting else { return }
        await client.setOnSignedOut { [weak self] in
            Task { @MainActor in
                guard let self, await self.client.currentSession == nil else { return }
                self.session = nil
                self.stage = .signedOut
            }
        }
        session = await client.currentSession
        if session == nil { stage = .signedOut } else { await checkProfile() }
    }

    func signedIn(_ newSession: PatientSession) async {
        await client.start(newSession)
        session = newSession
        await checkProfile()
    }

    /// The profile must be submitted once before the rest of the app opens.
    func checkProfile() async {
        guard let id = session?.patientId else { return }
        stage = .checkingProfile
        do {
            let profile = try await ProfileService(client: client).load(patientId: id)
            guard session?.patientId == id else { return }
            LanguageStore.shared.adoptProfileLanguage(profile?.language)
            // The language may have been picked on the login page, before anyone was signed in.
            if let profile, profile.language != LanguageStore.shared.current.rawValue { saveLanguage(patientId: id) }
            stage = profile?.isLocked == true ? .ready : .completingProfile
        } catch {
            guard session?.patientId == id else { return }
            stage = .profileCheckFailed(UserFacingError.from(error, .load))
        }
    }

    func profileCompleted() { if stage == .completingProfile { stage = .ready } }

    func signOut() async {
        session = nil
        stage = .signedOut
        await client.signOut()
    }

    /// Changes the language now and also saves it in the profile, which the
    /// server uses for this patient's messages.
    func chooseLanguage(_ language: AppLanguage) {
        LanguageStore.shared.choose(language)
        if let id = session?.patientId { saveLanguage(patientId: id) }
    }

    private func saveLanguage(patientId id: String) {
        let language = LanguageStore.shared.current
        let client = client
        Task { _ = try? await client.update("profiles", ["user_id": "eq.\(id)"], ["language": language.rawValue]) }
    }
}
