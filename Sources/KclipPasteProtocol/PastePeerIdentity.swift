import Foundation
import Security

/// Production peers must be this publisher's Developer ID code, not merely valid code.
public enum PastePeerIdentity {
    public static let team = "V6R58J4G3X"
    public static func requirement(identifier:String) -> String {
        // Identifiers are internal constants, never IPC/user-supplied strings.
        precondition(identifier == "local.kclip" || identifier == "local.kclip.paste")
        return "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(team)\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
    }
    public static var hostRequirement:String {
#if DEBUG
        // Only the separately built diagnostic app uses this development helper.
        return "identifier \"local.kclip.diagnostics\""
#else
        return requirement(identifier:"local.kclip")
#endif
    }
    public static var serviceRequirement:String {
        requirement(identifier:"local.kclip.paste")
    }
    public static func acceptsHost(_ code:SecCode) -> Bool {
        var requirement:SecRequirement?
        guard SecRequirementCreateWithString(hostRequirement as CFString,[],&requirement) == errSecSuccess,
              let requirement else { return false }
        return SecCodeCheckValidity(code,[],requirement) == errSecSuccess
    }
    public static func constrainHost(_ connection:NSXPCConnection) {
        // NSXPC validates the actual message sender, avoiding PID lookup as sole authority.
        connection.setCodeSigningRequirement(hostRequirement)
    }
}
