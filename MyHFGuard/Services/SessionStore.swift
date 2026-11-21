import Foundation
import Observation

/// Holds the signed-in patient for the whole app.
@MainActor
@Observable
final class SessionStore {
    private static let key = "patientSession"

    private(set) var session: PatientSession?

    var isLoggedIn: Bool { session != nil }

    init() {
        if let data = KeychainStore.load(Self.key) {
            session = try? JSONDecoder().decode(PatientSession.self, from: data)
        }
    }

    func save(_ newSession: PatientSession) {
        if let data = try? JSONEncoder().encode(newSession) {
            KeychainStore.save(data, for: Self.key)
        }
        session = newSession
    }

    func signOut() {
        KeychainStore.delete(Self.key)
        session = nil
    }
}
