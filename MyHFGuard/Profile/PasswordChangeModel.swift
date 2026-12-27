import Foundation
import Observation

@MainActor
@Observable
final class PasswordChangeModel {
    var current = ""
    var new = ""
    var confirm = ""
    private(set) var isSaving = false
    private(set) var message: (text: LocalText, isError: Bool)?

    private let client: SupabaseClient

    init(client: SupabaseClient) { self.client = client }

    nonisolated static func problem(current: String, new: String, confirm: String) -> LocalText? {
        if current.isEmpty { return LocalText("Please enter your current password.", "Sila masukkan kata laluan semasa.", "请输入当前密码。", "உங்கள் தற்போதைய கடவுச்சொல்லை உள்ளிடுங்கள்.") }
        if new.count < 8 { return LocalText("The new password must contain at least 8 characters.", "Kata laluan baharu mesti mengandungi sekurang-kurangnya 8 aksara.", "新密码必须至少包含8个字符。", "புதிய கடவுச்சொல்லில் குறைந்தது 8 எழுத்துகள் இருக்க வேண்டும்.") }
        if new == current { return LocalText("The new password must be different from your current password.", "Kata laluan baharu mestilah berbeza daripada kata laluan semasa.", "新密码必须与当前密码不同。", "புதிய கடவுச்சொல் தற்போதைய கடவுச்சொல்லிலிருந்து வேறுபட்டிருக்க வேண்டும்.") }
        if confirm.isEmpty { return LocalText("Please enter the new password again.", "Sila masukkan kata laluan baharu sekali lagi.", "请再次输入新密码。", "புதிய கடவுச்சொல்லை மீண்டும் உள்ளிடுங்கள்.") }
        if new != confirm { return LocalText("The new passwords do not match.", "Kata laluan baharu tidak sepadan.", "两次输入的新密码不一致。", "புதிய கடவுச்சொற்கள் பொருந்தவில்லை.") }
        return nil
    }

    func edited() { if message != nil { message = nil } }

    func save() async {
        guard !isSaving else { return }
        if let problem = Self.problem(current: current, new: new, confirm: confirm) {
            message = (problem, true)
            return
        }
        guard let session = await client.currentSession else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            // Signing in again proves that the current password is right.
            let check = try await client.passwordSignIn(email: session.email, password: current)
            guard check.isSuccess, let access = check.accessToken, let refresh = check.refreshToken else {
                message = (check.status == 400 || check.status == 401
                    ? LocalText("The current password is incorrect.", "Kata laluan semasa tidak betul.", "当前密码不正确。", "தற்போதைய கடவுச்சொல் தவறானது.")
                    : UserFacingError.http(check.status, .changePassword), true)
                return
            }
            let status = try await client.updatePassword(new, accessToken: access)
            guard (200..<300).contains(status) else {
                await client.revoke(accessToken: access)
                message = (UserFacingError.http(status, .changePassword), true)
                return
            }
            // Keep the patient signed in with the newest sign-in.
            let again = try? await client.passwordSignIn(email: session.email, password: new)
            var updated = session
            updated.accessToken = again?.accessToken ?? access
            updated.refreshToken = again?.refreshToken ?? refresh
            await client.start(updated)
            current = ""; new = ""; confirm = ""
            message = (LocalText("Password changed successfully.", "Kata laluan berjaya ditukar.", "密码已成功更改。", "கடவுச்சொல் வெற்றிகரமாக மாற்றப்பட்டது."), false)
        } catch {
            message = (UserFacingError.from(error, .changePassword), true)
        }
    }
}
