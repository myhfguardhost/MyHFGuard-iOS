import SwiftUI

/// My Learning: the client's lessons in groups. Each finished video gives 10 coins once.
struct LearningView: View {
    @State private var model: LearningModel
    @State private var openModules: Set<String> = ["A"]
    @State private var watching: Lesson?
    @Environment(\.scenePhase) private var scenePhase

    init(client: SupabaseClient, session: PatientSession) {
        _model = State(wrappedValue: LearningModel(client: client, patientId: session.patientId))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    CoinCard(coins: model.coins)
                    Text(tr("Earn 10 coins once for each completed video.", "Dapatkan 10 syiling sekali bagi setiap video yang ditonton hingga tamat.", "每个视频完整观看后可领取一次10枚金币。", "ஒவ்வொரு காணொளியையும் முடித்து ஒருமுறை 10 நாணயங்கள் பெறுங்கள்."))
                    ForEach(LearningModule.all) { module in
                        header(module)
                        if openModules.contains(module.id) {
                            ForEach(module.lessons) { lesson in
                                if lesson.file == nil { comingSoon(lesson) } else { card(lesson) }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(AppColors.background)
            .refreshable { await model.load() }
            .navigationTitle(tr("My Learning", "Pembelajaran Saya", "我的学习", "என் கற்றல்"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        }
        .task { await model.load() }
        .onChange(of: scenePhase) { _, phase in
            // Coins may have been collected on the website meanwhile.
            if phase == .active { Task { await model.load(showsError: false) } }
        }
        // At the bottom, so it is seen wherever the page is scrolled to.
        .overlay(alignment: .bottom) {
            if let message = model.message, watching == nil {
                MessageBox(text: message.text.text, isError: message.isError)
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                    .padding(16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onTapGesture { withAnimation { model.message = nil } }
                    .task(id: message) {
                        UIAccessibility.post(notification: .announcement, argument: message.text.text)
                        guard (try? await Task.sleep(for: .seconds(5))) != nil else { return }
                        withAnimation { model.message = nil }
                    }
            }
        }
        .fullScreenCover(item: $watching) { lesson in
            LessonPlayerView(lesson: lesson, storage: model.storage) { model.markCompleted(lesson) }
        }
    }

    private func header(_ module: LearningModule) -> some View {
        let isOpen = openModules.contains(module.id)
        return Button {
            withAnimation { openModules.formSymmetricDifference([module.id]) }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(module.title.text).font(.title3.bold())
                    Spacer()
                    Image(systemName: isOpen ? "minus" : "plus").font(.title3.bold()).foregroundStyle(AppColors.learning)
                }
                Text(module.summary.text).font(.subheadline)
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Color.primary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.learning.opacity(0.1), in: .rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).stroke(AppColors.learning.opacity(0.25)) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(isOpen ? tr("Closes this group", "Tutup kumpulan ini", "收起此分组", "இந்தக் குழுவை மூடும்") : tr("Opens this group", "Buka kumpulan ini", "展开此分组", "இந்தக் குழுவைத் திறக்கும்"))
    }

    private func comingSoon(_ lesson: Lesson) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(lesson.title.text).font(.headline)
            Text(tr("Video coming soon", "Video akan datang", "视频即将推出", "காணொளி விரைவில் வரும்")).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4)
    }

    private func card(_ lesson: Lesson) -> some View {
        let isClaimed = model.claimed.contains(lesson.id)
        let isCompleted = model.completed.contains(lesson.id)
        let isClaiming = model.claiming.contains(lesson.id)
        return VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(lesson.title.text).font(.headline)
            } icon: {
                Image(systemName: isClaimed ? "checkmark.circle.fill" : "play.circle.fill")
                    .font(.title2).foregroundStyle(isClaimed ? AppColors.success : AppColors.learning)
            }
            Text(tr("Offline video • Watch to earn 10 coins", "Video luar talian • Tonton untuk mendapat 10 syiling", "离线视频（英语）• 观看可获得10枚金币", "இணையமில்லா காணொளி (ஆங்கிலம்) • பார்த்து 10 நாணயங்கள் பெறுங்கள்"))
                .font(.footnote).foregroundStyle(.secondary)
            if !isClaimed {
                Text(isCompleted
                    ? tr("Completed — collect 10 coins.", "Selesai — kutip 10 syiling.", "已完成 — 领取 10 枚金币。", "முடிந்தது — 10 நாணயங்களைச் சேகரிக்கவும்.")
                    : tr("Watch to the end to unlock 10 coins.", "Tonton hingga tamat untuk membuka 10 syiling.", "看完视频即可解锁 10 枚金币。", "10 நாணயங்களைப் பெற இறுதிவரை பார்க்கவும்."))
                    .font(.caption).foregroundStyle(isCompleted ? AppColors.success : .secondary)
            }
            HStack(spacing: 8) {
                Button { watching = lesson } label: {
                    Label(isClaimed ? tr("Watch again", "Tonton semula", "再看一次", "மீண்டும் பார்க்கவும்") : tr("Watch", "Tonton", "观看", "பார்க்கவும்"), systemImage: "play.fill")
                        .lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.bordered)
                Button { Task { await model.claim(lesson) } } label: {
                    Text(claimTitle(isClaimed: isClaimed, isClaiming: isClaiming, isCompleted: isCompleted))
                        .lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isClaimed || isClaiming || !isCompleted)
            }
            .font(.subheadline.weight(.semibold))
            .tint(AppColors.learningDark)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).stroke(AppColors.learning.opacity(0.28)) }
    }

    private func claimTitle(isClaimed: Bool, isClaiming: Bool, isCompleted: Bool) -> String {
        if isClaimed { return tr("Claimed", "Sudah dikutip", "已领取", "பெறப்பட்டது") }
        if isClaiming { return tr("Collecting...", "Mengutip...", "正在领取……", "சேகரிக்கப்படுகிறது...") }
        if isCompleted { return tr("Collect +10", "Kutip +10", "领取 +10", "+10 பெறுக") }
        return tr("Finish video", "Tamatkan video", "看完视频", "வீடியோவை முடிக்கவும்")
    }
}
