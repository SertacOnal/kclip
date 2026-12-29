import Foundation
import Security
import CryptoKit
import KclipCore

public struct KeychainFailure: Error, LocalizedError {
    public let status: OSStatus
    public var errorDescription: String? { "Login Keychain access failed (\(status)). Your encrypted history has not been changed. History cannot be recovered if the key is lost." }
}
/// Explicitly selected local backend. Not the Data Protection Keychain and not device-bound.
public final class KeychainKey {
    private let service: String
    public init(service: String = "local.kclip.history.v1") { self.service = service }
    private var query: [String:Any] { [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"vault-key",kSecAttrSynchronizable as String:false] }
    public func load(createIfMissing: Bool, allowInteraction: Bool = true) throws -> SymmetricKey {
        var q=query
        q[kSecReturnData as String]=true
        q[kSecMatchLimit as String]=kSecMatchLimitOne
        if !allowInteraction { q[kSecUseAuthenticationUI as String]=kSecUseAuthenticationUIFail }
        var item: CFTypeRef?
        let status=SecItemCopyMatching(q as CFDictionary,&item)
        if status == errSecSuccess, let bytes=item as? Data, bytes.count==32 { return SymmetricKey(data:bytes) }
        guard status == errSecItemNotFound, createIfMissing else { throw KeychainFailure(status:status == errSecSuccess ? errSecDecode : status) }
        guard allowInteraction else { throw KeychainFailure(status:errSecInteractionNotAllowed) }
        var bytes=Data(count:32)
        let randomStatus=bytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault,32,$0.baseAddress!) }
        guard randomStatus == errSecSuccess else { throw KeychainFailure(status:randomStatus) }
        var trusted: SecTrustedApplication?
        let trustStatus=SecTrustedApplicationCreateFromPath(nil,&trusted)
        guard trustStatus == errSecSuccess,let trusted else { throw KeychainFailure(status:trustStatus) }
        var access: SecAccess?
        let accessStatus=SecAccessCreate("kclip encrypted clipboard key" as CFString,[trusted] as CFArray,&access)
        guard accessStatus == errSecSuccess,let access else { throw KeychainFailure(status:accessStatus) }
        var add=query
        add[kSecAttrLabel as String]="kclip — encrypted history"
        add[kSecAttrAccess as String]=access
        add[kSecValueData as String]=bytes
        let added=SecItemAdd(add as CFDictionary,nil)
        if added == errSecDuplicateItem { return try load(createIfMissing:false,allowInteraction:allowInteraction) }
        guard added == errSecSuccess else { throw KeychainFailure(status:added) }
        return SymmetricKey(data:bytes)
    }
    public func remove() throws {
        let status=SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainFailure(status:status) }
    }
}
