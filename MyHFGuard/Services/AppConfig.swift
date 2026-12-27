import Foundation

/// Same backend as the Android app (app/build.gradle.kts).
/// The anon key is the public client key; access is protected by Supabase RLS.
enum AppConfig {
    /// True while automatic tests run; they must never touch a signed-in patient's account.
    static let isTesting = NSClassFromString("XCTestCase") != nil

    static let supabaseURL = URL(string: "https://sqmiosfervzwrxjastdg.supabase.co")!
    static let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNxbWlvc2ZlcnZ6d3J4amFzdGRnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQ2Nzk1NDMsImV4cCI6MjA4MDI1NTU0M30.2Y8hae6GXjBBd1w5Qg51PwKPdSFOaxU7lF7gOsvmijE"
    static let apiBaseURL = URL(string: "https://myhfguard.onrender.com")!
    static let patientLoginDomain = "patients.myhfguard.local"
    static let legacyPatientLoginDomain = "myhfguard.local"
}
