import AVFoundation
import SwiftUI

/// The lesson video. Upright it shows the captions and buttons under the video;
/// sideways it fills the screen and the buttons hide after 3 seconds.
struct LessonPlayerView: View {
    let lesson: Lesson
    @State private var model: LessonPlayer
    @State private var showsControls = true
    @State private var showsSkipWarning = false
    @State private var showsStatus = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(lesson: Lesson, storage: LearningStorage, onCompleted: @escaping () -> Void) {
        self.lesson = lesson
        _model = State(wrappedValue: LessonPlayer(lesson: lesson, language: LanguageStore.shared.current, storage: storage, onCompleted: onCompleted))
    }

    var body: some View {
        GeometryReader { screen in
            page(isWide: screen.size.width > screen.size.height, width: screen.size.width)
        }
        .task {
            ScreenRotation.allow(.allButUpsideDown)
            await model.open()
        }
        .onDisappear {
            model.close()
            ScreenRotation.allow(.portrait)
        }
        .onChange(of: scenePhase) { _, phase in if phase == .background { model.pause() } }
        .task(id: model.skipAttempts) {
            guard model.skipAttempts > 0 else { return }
            withAnimation { showsSkipWarning = true }
            guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            withAnimation { showsSkipWarning = false }
        }
        .task(id: model.status) {
            guard model.status != .none else { return }
            showsStatus = true
            guard (try? await Task.sleep(for: .seconds(4))) != nil else { return }
            showsStatus = false
        }
    }

    private func page(isWide: Bool, width: CGFloat) -> some View {
        VStack(spacing: isWide ? 2 : 10) {
            if !isWide {
                HStack {
                    Label(lesson.title.text, systemImage: "play.rectangle.fill").font(.headline)
                    Spacer()
                    closeButton
                }
                .padding(.horizontal, 12)
            }
            video(isWide: isWide)
                .frame(maxWidth: .infinity, maxHeight: isWide ? .infinity : width * 9 / 16)
            if isWide {
                // In its own strip under the video, so it never covers the picture.
                Text(model.caption.isEmpty ? " " : model.caption)
                    .font(captionFont).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(3).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity).frame(height: 66)
                    .padding(.horizontal, 24)
            } else {
                Group {
                    controls(isWide: false)
                    details
                }
                .padding(.horizontal, 12)
                Spacer(minLength: 0)
            }
        }
        .background { (isWide ? Color.black : Color(.systemBackground)).ignoresSafeArea() }
        .statusBarHidden(isWide)
        .persistentSystemOverlays(isWide ? .hidden : .automatic)
        .onChange(of: isWide, initial: true) { _, isWide in showsControls = !isWide || !model.isPlaying }
        // Hide the buttons again after 3 seconds, unless paused or the seek bar is being moved.
        .task(id: [isWide, showsControls, model.isPlaying, model.dragPosition == nil]) {
            guard isWide, showsControls, model.isPlaying, model.dragPosition == nil else { return }
            guard (try? await Task.sleep(for: .seconds(3))) != nil else { return }
            withAnimation { showsControls = false }
        }
    }

    // MARK: Video

    private func video(isWide: Bool) -> some View {
        ZStack {
            Color.black
            PlayerLayerView(player: model.player)
            if !model.isReady, model.status != .failed { ProgressView().tint(.white) }
        }
        .contentShape(.rect)
        // Double tap pauses or plays. Sideways, one tap shows or hides the buttons.
        .gesture(TapGesture(count: 2).onEnded {
            model.togglePlay()
            withAnimation { showsControls = true }
        }.exclusively(before: TapGesture().onEnded {
            if isWide { withAnimation { showsControls.toggle() } }
        }))
        .overlay(alignment: .top) {
            VStack(spacing: 6) {
                if isWide, showsStatus, let status = statusText {
                    Text(status).font(.footnote).foregroundStyle(.white).padding(6).background(.black.opacity(0.6))
                }
                if showsSkipWarning {
                    Text(tr("Skipping ahead is not allowed. Please keep watching.", "Tidak boleh melangkau ke hadapan. Sila teruskan menonton.", "不能快进，请继续观看。", "முன்னோக்கித் தவிர்க்க முடியாது. தொடர்ந்து பார்க்கவும்."))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color(red: 1, green: 0.3, blue: 0.3))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(.black.opacity(0.75), in: .rect(cornerRadius: 12))
                        .transition(.opacity)
                }
            }
            .padding(.top, 10)
            .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            if isWide, showsControls {
                controls(isWide: true)
                    .padding(.horizontal, 12)
                    .background(.black.opacity(0.6))
                    .transition(.opacity)
            }
        }
    }

    // MARK: Buttons

    private func controls(isWide: Bool) -> some View {
        HStack(spacing: 8) {
            Button { model.togglePlay() } label: {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill").font(.title2).frame(width: 44, height: 44)
            }
            .accessibilityLabel(model.isPlaying ? tr("Pause", "Jeda", "暂停", "இடைநிறுத்து") : tr("Play", "Main", "播放", "இயக்கு"))
            Text(verbatim: Self.clock(model.dragPosition ?? model.position)).font(.caption.monospacedDigit())
            SeekBar(model: model)
            Text(verbatim: Self.clock(model.duration)).font(.caption.monospacedDigit())
            if isWide, model.hasTranslatedVoice {
                Button { model.switchVoice() } label: {
                    Label(model.usesTranslatedVoice ? tr("Translated", "Terjemahan", "译配", "மொழிபெயர்ப்பு") : tr("Original", "Asal", "原声", "அசல்"), systemImage: "speaker.wave.2.fill")
                        .font(.caption).frame(minHeight: 44)
                }
            }
            Button { ScreenRotation.allow(isWide ? .portrait : .landscape) } label: {
                Image(systemName: isWide ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right").frame(width: 44, height: 44)
            }
            .accessibilityLabel(isWide ? tr("Exit full screen", "Keluar skrin penuh", "退出全屏", "முழுத்திரையிலிருந்து வெளியேறு") : tr("Full screen", "Skrin penuh", "全屏", "முழுத்திரை"))
            if isWide { closeButton }
        }
        .foregroundStyle(isWide ? .white : .primary)
    }

    private var closeButton: some View {
        Button { dismiss() } label: { Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44) }
            .accessibilityLabel(tr("Close", "Tutup", "关闭", "மூடு"))
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.hasTranslatedVoice {
                Button { model.switchVoice() } label: {
                    Label(model.usesTranslatedVoice
                        ? tr("Translated audio • Switch to original", "Audio terjemahan • Tukar kepada asal", "译配音频 · 切换原声", "ஒலி: மொழிபெயர்ப்பு • அசலுக்கு மாற்றவும்")
                        : tr("Original audio • Switch to translation", "Audio asal • Tukar kepada terjemahan", "原声音频 · 切换译配", "ஒலி: அசல் • மொழிபெயர்ப்புக்கு மாற்றவும்"),
                          systemImage: "speaker.wave.2.fill")
                        .font(.subheadline).frame(minHeight: 44)
                }
                .tint(AppColors.learningDark)
            }
            // A fixed height, so nothing jumps when the caption changes.
            Text(model.caption.isEmpty ? " " : model.caption)
                .font(captionFont)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .frame(height: 150, alignment: .top)
            Text(tr("Captions", "Sari kata", "字幕", "வசன வரிகள்") + ": " + model.captionLanguage.fullName)
                .font(.caption).foregroundStyle(.secondary)
            if let status = statusText { MessageBox(text: status, isError: model.status != .completed) }
        }
    }

    /// Long captions, mostly Tamil, use a smaller font so the whole sentence fits.
    private var captionFont: Font {
        switch model.caption.count {
        case 171...: .footnote
        case 111...: .subheadline
        default: .body
        }
    }

    private var statusText: String? {
        switch model.status {
        case .none: nil
        case .completed: tr("Completed — collect your coins after closing the video.", "Selesai — kutip syiling selepas menutup video.", "已完成，请关闭视频领取金币。", "முடிந்தது — காணொளியை மூடிய பின் நாணயங்களைப் பெறுங்கள்.")
        case .partsSkipped: tr("Please watch the skipped parts to unlock coins.", "Sila tonton bahagian yang dilangkau untuk membuka syiling.", "请观看跳过的部分以解锁金币。", "நாணயங்களைப் பெற தவறவிட்ட பகுதிகளைப் பார்க்கவும்.")
        case .failed: tr("This video could not be played. Please reopen it.", "Video ini tidak dapat dimainkan. Sila buka semula.", "无法播放此视频，请重新打开。", "காணொளியை இயக்க முடியவில்லை. மீண்டும் திறக்கவும்.")
        }
    }

    static func clock(_ milliseconds: Int) -> String {
        let seconds = max(0, milliseconds) / 1000
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }
}

/// Our own bar, because the system slider lets the thumb pass the allowed limit.
private struct SeekBar: View {
    let model: LessonPlayer

    var body: some View {
        GeometryReader { area in
            let width = max(area.size.width, 1)
            let share = model.duration > 0 ? CGFloat(model.dragPosition ?? model.position) / CGFloat(model.duration) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Color.gray.opacity(0.4)).frame(height: 5)
                Capsule().fill(AppColors.learning).frame(width: width * share, height: 5)
                Circle().fill(AppColors.learning).frame(width: 18, height: 18).offset(x: (width - 18) * share)
            }
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { model.drag(to: Int($0.location.x / width * CGFloat(model.duration))) }
                .onEnded { _ in model.endDrag() })
        }
        .frame(height: 44)
        .accessibilityElement()
        .accessibilityLabel(tr("Video position", "Kedudukan video", "视频进度", "காணொளி நிலை"))
        .accessibilityValue(LessonPlayerView.clock(model.position))
        .accessibilityAdjustableAction { direction in
            model.drag(to: model.position + (direction == .increment ? 10_000 : -10_000))
            model.endDrag()
        }
    }
}

private struct PlayerLayerView: UIViewRepresentable {
    final class LayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    let player: AVPlayer

    func makeUIView(context: Context) -> LayerView {
        let view = LayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: LayerView, context: Context) {}
}
