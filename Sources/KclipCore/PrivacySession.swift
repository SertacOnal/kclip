import Foundation
public final class PrivacySession {
    public private(set) var locked=false
    public private(set) var failure: String?
    public var onLock: (() -> Void)?
    public init() {}
    @discardableResult public func check(available: Bool) -> Bool { if !available { suspend() };return !locked }
    public func suspend() { guard !locked else { return };locked=true;onLock?() }
    public func resume(available: Bool) { if available { locked=false } else { suspend() } }
    public func canCapture(enabled: Bool, available: Bool) -> Bool { let allowed=check(available:available);return allowed && enabled && failure == nil }
    @discardableResult public func attempt(_ work: () throws -> Void) -> Bool {
        do { try work();return true } catch { failure=error.localizedDescription;return false }
    }
    @discardableResult public func retry(_ work: () throws -> Void) -> Bool { if attempt(work) { failure=nil;return true };return false }
    public func resetFailure() { failure=nil }
}
