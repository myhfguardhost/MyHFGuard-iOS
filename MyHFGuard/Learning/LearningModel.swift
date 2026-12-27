import Foundation
import Observation

/// Coins and finished lessons. The `education_video_rewards` table is shared with the website and Android.
@MainActor
@Observable
final class LearningModel {
    struct Message: Equatable {
        let text: LocalText
        let isError: Bool
    }

    private struct Reward: Decodable {
        let video_id: String?
        let coins_awarded: Int?
    }

    static let coinsPerLesson = 10

    private(set) var coins: Int?
    private(set) var claimed: Set<String> = []
    private(set) var completed: Set<String>
    private(set) var claiming: Set<String> = []
    var message: Message?

    let storage: LearningStorage
    private let client: SupabaseClient
    private let patientId: String
    private var profileService: ProfileService { ProfileService(client: client) }

    init(client: SupabaseClient, patientId: String, storage: LearningStorage? = nil) {
        self.client = client
        self.patientId = patientId
        let storage = storage ?? LearningStorage(patientId: patientId)
        self.storage = storage
        completed = storage.completed
    }

    func load(showsError: Bool = true) async {
        do {
            let rewards = try await rewards()
            claimed = Set(rewards.compactMap(\.video_id))
            let profile = try await profileService.load(patientId: patientId)
            coins = profile?.coins ?? Self.total(rewards)
        } catch {
            // Leaving the page cancels the request; that is not a problem to show.
            if showsError, !Task.isCancelled {
                message = Message(text: LocalText("Coin history is temporarily unavailable. Please try again.", "Sejarah syiling tidak dapat dimuatkan buat sementara waktu. Sila cuba lagi.", "金币记录暂时无法加载，请重试。", "நாணய வரலாறு தற்காலிகமாக கிடைக்கவில்லை. மீண்டும் முயற்சிக்கவும்."), isError: true)
            }
        }
    }

    func markCompleted(_ lesson: Lesson) {
        completed.insert(lesson.id)
        storage.saveCompleted(completed)
        guard !claimed.contains(lesson.id) else { return }
        message = Message(text: LocalText("Video completed. You can now collect 10 coins.", "Video telah tamat. Anda kini boleh mengutip 10 syiling.", "视频已完成。您现在可以领取 10 枚金币。", "காணொளி முடிந்தது. இப்போது 10 நாணயங்களைப் பெறலாம்."), isError: false)
    }

    func claim(_ lesson: Lesson) async {
        guard completed.contains(lesson.id), !claimed.contains(lesson.id), !claiming.contains(lesson.id) else { return }
        claiming.insert(lesson.id)
        defer { claiming.remove(lesson.id) }
        do {
            try await client.insert("education_video_rewards", ["user_id": patientId, "video_id": lesson.id, "coins_awarded": Self.coinsPerLesson])
        } catch {
            message = Message(text: Self.claimProblem(error), isError: true)
            // It may have been collected on the website or another phone.
            if case APIError.http(409, _) = error { await load(showsError: false) }
            return
        }
        claimed.insert(lesson.id)
        await addToProfile()
        message = Message(text: LocalText("+10 coins collected.", "+10 syiling berjaya dikutip.", "已获得 +10 枚金币。", "+10 நாணயங்கள் சேகரிக்கப்பட்டன."), isError: false)
        await load(showsError: false)
    }

    /// Keeps the total in the profile in step. A problem here must not undo a collected reward.
    private func addToProfile() async {
        guard let profile = try? await profileService.load(patientId: patientId) else { return }
        let total: Int
        if let old = profile.coins {
            total = old + Self.coinsPerLesson
        } else if let rewards = try? await rewards() {
            total = Self.total(rewards)
        } else {
            return
        }
        _ = try? await profileService.save(patientId: patientId, exists: true, values: ["coins": total])
    }

    private func rewards() async throws -> [Reward] {
        try await client.select("education_video_rewards", ["user_id": "eq.\(patientId)", "select": "video_id,coins_awarded"])
    }

    private static func total(_ rewards: [Reward]) -> Int { rewards.reduce(0) { $0 + ($1.coins_awarded ?? coinsPerLesson) } }

    private static func claimProblem(_ error: Error) -> LocalText {
        switch error {
        case APIError.http(409, _):
            LocalText("Coins already claimed for this video.", "Syiling untuk video ini telah dikutip.", "此视频的金币已领取。", "இந்த காணொளிக்கான நாணயங்கள் ஏற்கனவே பெறப்பட்டுள்ளன.")
        case APIError.http(401, _), APIError.signedOut:
            LocalText("Your session has expired. Please login again.", "Sesi telah tamat. Sila log masuk semula.", "会话已过期，请重新登录。", "உங்கள் அமர்வு காலாவதியானது. மீண்டும் உள்நுழையவும்.")
        case APIError.http(403, _):
            LocalText("Coin collection is temporarily unavailable. Please contact your care team.", "Kutipan syiling tidak tersedia buat sementara waktu. Sila hubungi pasukan penjagaan anda.", "暂时无法领取金币，请联系您的护理团队。", "நாணயம் சேகரிப்பு தற்காலிகமாகக் கிடைக்கவில்லை. உங்கள் பராமரிப்புக் குழுவைத் தொடர்பு கொள்ளவும்.")
        case APIError.http:
            LocalText("Unable to collect coins right now. Please try again.", "Syiling tidak dapat dikutip sekarang. Sila cuba lagi.", "目前无法领取金币，请重试。", "இப்போது நாணயங்களைப் பெற முடியவில்லை. மீண்டும் முயற்சிக்கவும்.")
        default:
            LocalText("Unable to collect coins right now. Please check your internet connection and try again.", "Syiling tidak dapat dikutip sekarang. Sila semak sambungan internet dan cuba lagi.", "目前无法领取金币。请检查网络连接后重试。", "இப்போது நாணயங்களைப் பெற முடியவில்லை. இணைய இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.")
        }
    }
}
