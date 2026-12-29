import Foundation
@objc public protocol PasteServiceProtocol {
    func permission(request:Bool,withReply reply:@escaping (Bool)->Void)
    func paste(targetPID:Int32,clipboardChange:Int,withReply reply:@escaping (Bool,String)->Void)
    func launchHomebrew(update:Bool,withReply reply:@escaping (Bool,String)->Void)
    func cancel()
}
@objc public protocol PasteClientProtocol {
    func validateSession(withReply reply:@escaping (Bool)->Void)
}
