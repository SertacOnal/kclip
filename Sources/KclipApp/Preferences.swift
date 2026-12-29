import Foundation
import KclipCore
import KclipPlatform

struct Preferences {
    private let defaults = UserDefaults.standard
    var enabled: Bool {
        get { defaults.bool(forKey:"captureEnabled") }
        nonmutating set { defaults.set(newValue,forKey:"captureEnabled") }
    }
    var shortcut: Shortcut {
        get { defaults.data(forKey:"shortcut").flatMap { try? JSONDecoder().decode(Shortcut.self,from:$0) } ?? Shortcut() }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue),forKey:"shortcut") }
    }
    var count: Int {
        get { let n=defaults.integer(forKey:"maxCount");return n == 0 ? 100 : min(1000,max(1,n)) }
        nonmutating set { defaults.set(min(1000,max(1,newValue)),forKey:"maxCount") }
    }
    var days: Int {
        get { let n=defaults.integer(forKey:"maxDays");return n == 0 ? 7 : min(90,max(1,n)) }
        nonmutating set { defaults.set(min(90,max(1,newValue)),forKey:"maxDays") }
    }
    var exclusions: Set<String> {
        get { Set(defaults.stringArray(forKey:"exclusions") ?? ["com.1password.1password","com.agilebits.onepassword7","com.bitwarden.desktop","com.apple.Passwords","com.apple.keychainaccess"]) }
        nonmutating set { defaults.set(newValue.sorted(),forKey:"exclusions") }
    }
    var policy: HistoryPolicy {
        var p=HistoryPolicy();p.maxCount=count;p.maxAge=Double(days)*86400;return p
    }
}
