import Foundation

/// Persists user intent independently of session locks and storage failures.
public final class RecordingSchedule {
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) {
        self.defaults=defaults
        if !defaults.bool(forKey:"automaticRecordingV1") {
            defaults.set(true,forKey:"captureEnabled")
            defaults.removeObject(forKey:"capturePausedUntil")
            defaults.set(true,forKey:"automaticRecordingV1")
        }
    }
    public var enabled: Bool { defaults.bool(forKey:"captureEnabled") }
    public var pausedUntil: Date? { defaults.object(forKey:"capturePausedUntil") as? Date }
    public func isRecording(at now: Date = Date()) -> Bool {
        enabled && (pausedUntil.map { $0 <= now } ?? true)
    }
    public func pause(for duration: TimeInterval?, now: Date = Date()) {
        if let duration {
            defaults.set(true,forKey:"captureEnabled")
            defaults.set(now.addingTimeInterval(max(0,duration)),forKey:"capturePausedUntil")
        } else {
            defaults.set(false,forKey:"captureEnabled")
            defaults.removeObject(forKey:"capturePausedUntil")
        }
    }
    public func resume() {
        defaults.set(true,forKey:"captureEnabled")
        defaults.removeObject(forKey:"capturePausedUntil")
    }
    @discardableResult public func expire(at now: Date = Date()) -> Bool {
        guard enabled,let deadline=pausedUntil,deadline <= now else { return false }
        defaults.removeObject(forKey:"capturePausedUntil")
        return true
    }
}
