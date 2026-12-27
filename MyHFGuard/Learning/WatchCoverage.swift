import Foundation

/// Remembers which seconds of a video were really played, so coins need a full watch.
/// Same rule as the Android app: 95% of the video.
struct WatchCoverage {
    private(set) var seconds: Set<Int>
    private var previous = -1

    init(_ seconds: Set<Int> = []) { self.seconds = seconds }

    /// Call often while the video plays; `position` is in milliseconds.
    mutating func sample(_ position: Int, isPlaying: Bool) {
        // A bigger step means the patient moved the seek bar.
        if isPlaying, previous >= 0, (1...1500).contains(position - previous) {
            seconds.formUnion(previous / 1000 ... position / 1000)
        }
        previous = isPlaying ? position : -1
    }

    func isComplete(duration: Int) -> Bool {
        duration > 0 && seconds.count { $0 * 1000 < duration } >= Int((Double(duration) / 1000 * 0.95).rounded(.up))
    }

    /// The furthest point watched, in milliseconds.
    var furthest: Int { seconds.max().map { ($0 + 1) * 1000 } ?? 0 }
}

/// Watch progress saved on this phone, separately for each patient.
struct LearningStorage {
    let patientId: String
    var defaults: UserDefaults = AppConfig.isTesting ? UserDefaults(suiteName: "automatic-tests")! : .standard

    private func watchedKey(_ lessonId: String) -> String { "lessonWatched/\(patientId)/\(lessonId)" }
    private var completedKey: String { "lessonsCompleted/\(patientId)" }

    func watched(_ lessonId: String) -> Set<Int> { Set(defaults.array(forKey: watchedKey(lessonId)) as? [Int] ?? []) }
    func saveWatched(_ seconds: Set<Int>, _ lessonId: String) { defaults.set(seconds.sorted(), forKey: watchedKey(lessonId)) }

    var completed: Set<String> { Set(defaults.stringArray(forKey: completedKey) ?? []) }
    func saveCompleted(_ lessonIds: Set<String>) { defaults.set(lessonIds.sorted(), forKey: completedKey) }
}
