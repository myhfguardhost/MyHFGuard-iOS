import AVFoundation
import Observation

/// Plays one lesson video with captions. The patient may go back, but not past what was already watched.
@MainActor
@Observable
final class LessonPlayer {
    enum Status: Equatable { case none, completed, partsSkipped, failed }

    let player = AVPlayer()
    let hasTranslatedVoice: Bool
    /// All times are in milliseconds.
    private(set) var position = 0
    private(set) var duration = 0
    private(set) var dragPosition: Int?
    private(set) var isPlaying = false
    private(set) var isReady = false
    private(set) var status = Status.none
    private(set) var usesTranslatedVoice: Bool
    /// Goes up each time the patient tries to skip ahead.
    private(set) var skipAttempts = 0

    @ObservationIgnored private var coverage: WatchCoverage
    @ObservationIgnored private var furthest: Int
    @ObservationIgnored private var ticks = 0
    @ObservationIgnored private var isClosed = false
    @ObservationIgnored private var isPastLimit = false
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var originalTrackID: CMPersistentTrackID?
    @ObservationIgnored private var voiceTrackID: CMPersistentTrackID?

    private let lesson: Lesson
    private let language: AppLanguage
    private let storage: LearningStorage
    private let ownCaptions: [Caption]
    private let englishCaptions: [Caption]
    private let onCompleted: () -> Void

    init(lesson: Lesson, language: AppLanguage, storage: LearningStorage, onCompleted: @escaping () -> Void) {
        self.lesson = lesson
        self.language = language
        self.storage = storage
        self.onCompleted = onCompleted
        coverage = WatchCoverage(storage.watched(lesson.id))
        furthest = coverage.furthest
        ownCaptions = lesson.captions(language)
        englishCaptions = lesson.captions(.english)
        hasTranslatedVoice = lesson.voiceURL(language) != nil
        usesTranslatedVoice = hasTranslatedVoice
    }

    // MARK: Captions

    /// The original voice shows the English captions, so the words match what is heard.
    private var showsOwnCaptions: Bool { !ownCaptions.isEmpty && (!hasTranslatedVoice || usesTranslatedVoice) }
    var captionLanguage: AppLanguage { showsOwnCaptions ? language : .english }
    var caption: String {
        (showsOwnCaptions ? ownCaptions : englishCaptions).last { $0.start <= position && position < $0.end }?.text ?? ""
    }

    // MARK: Opening and closing

    func open() async {
        do {
            guard let url = lesson.videoURL(language) else { throw CocoaError(.fileNoSuchFile) }
            let item = try await makeItem(video: AVURLAsset(url: url))
            guard !isClosed else { return }
            // Heard in silent mode too, like other video apps.
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try? AVAudioSession.sharedInstance().setActive(true)
            observe(item)
            player.replaceCurrentItem(with: item)
            isReady = true
            play()
        } catch {
            if !isClosed { status = .failed }
        }
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        pause()
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        player.replaceCurrentItem(with: nil)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// The translated voice is put in the same item as the video, so both always stay together.
    private func makeItem(video: AVURLAsset) async throws -> AVPlayerItem {
        let length = try await video.load(.duration)
        duration = Int(length.seconds * 1000)
        guard let voiceURL = lesson.voiceURL(language) else { return AVPlayerItem(asset: video) }

        let voice = AVURLAsset(url: voiceURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let voiceLength = try await voice.load(.duration)
        let whole = CMTimeRange(start: .zero, duration: length)
        let mix = AVMutableComposition()
        guard let picture = try await video.loadTracks(withMediaType: .video).first,
              let original = try await video.loadTracks(withMediaType: .audio).first,
              let translated = try await voice.loadTracks(withMediaType: .audio).first,
              let pictureTrack = mix.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let originalTrack = mix.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
              let voiceTrack = mix.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw CocoaError(.fileReadCorruptFile) }
        try pictureTrack.insertTimeRange(whole, of: picture, at: .zero)
        try originalTrack.insertTimeRange(whole, of: original, at: .zero)
        try voiceTrack.insertTimeRange(CMTimeRange(start: .zero, duration: min(length, voiceLength)), of: translated, at: .zero)
        pictureTrack.preferredTransform = try await picture.load(.preferredTransform)
        originalTrackID = originalTrack.trackID
        voiceTrackID = voiceTrack.trackID

        let item = AVPlayerItem(asset: mix)
        item.audioMix = audioMix()
        return item
    }

    private func audioMix() -> AVAudioMix {
        let mix = AVMutableAudioMix()
        mix.inputParameters = [(originalTrackID, !usesTranslatedVoice), (voiceTrackID, usesTranslatedVoice)].compactMap { id, isHeard in
            guard let id else { return nil }
            let parameters = AVMutableAudioMixInputParameters()
            parameters.trackID = id
            parameters.setVolume(isHeard ? 1 : 0, at: .zero)
            return parameters
        }
        return mix
    }

    private func observe(_ item: AVPlayerItem) {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 4), queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time) }
        }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reachedEnd() }
            },
            center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.status = .failed }
            },
        ]
    }

    // MARK: Watching

    private func tick(_ time: CMTime) {
        guard !isClosed, time.isNumeric else { return }
        position = min(max(0, Int(time.seconds * 1000)), duration)
        // Also notices a pause by a phone call or by unplugging earphones.
        isPlaying = player.rate > 0
        coverage.sample(position, isPlaying: isPlaying)
        if isPlaying { furthest = max(furthest, position) }
        // Saved every 5 seconds, so it is not lost if the app is closed suddenly.
        ticks += 1
        if ticks % 20 == 0 { save() }
    }

    private func reachedEnd() {
        guard !isClosed else { return }
        coverage.sample(duration, isPlaying: true)
        coverage.sample(duration, isPlaying: false)
        position = duration
        isPlaying = false
        save()
        if coverage.isComplete(duration: duration) {
            if status != .completed { onCompleted() }
            status = .completed
        } else {
            status = .partsSkipped
        }
    }

    private func save() { storage.saveWatched(coverage.seconds, lesson.id) }

    // MARK: Controls

    func play() {
        guard isReady, !isClosed else { return }
        if duration > 0, position >= duration - 200 { seek(to: 0) }
        player.play()
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
        save()
    }

    func togglePlay() { if isPlaying { pause() } else { play() } }

    func switchVoice() {
        guard hasTranslatedVoice else { return }
        usesTranslatedVoice.toggle()
        player.currentItem?.audioMix = audioMix()
    }

    /// While the seek bar moves. It stops at the furthest point already watched.
    func drag(to wanted: Int) {
        guard isReady else { return }
        let limit = min(max(furthest, position), duration)
        let isPast = wanted > limit + 1000
        if isPast, !isPastLimit { skipAttempts += 1 }
        isPastLimit = isPast
        dragPosition = min(max(0, wanted), limit)
    }

    func endDrag() {
        if let dragPosition { seek(to: dragPosition) }
        dragPosition = nil
        isPastLimit = false
    }

    private func seek(to target: Int) {
        position = target
        player.seek(to: CMTime(value: CMTimeValue(target), timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero)
    }
}
