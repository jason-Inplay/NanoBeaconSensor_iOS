import Foundation

enum AppInfo {
    static var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "NanoBeacon LIVE!"
    }

    static var versionString: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    static var versionBuildDisplay: String {
        "Version \(versionString) (Build \(buildNumber))"
    }

    static let supportURL = URL(string: "https://github.com/jason-Inplay/NanoBeaconSensor_iOS/blob/main/SUPPORT.md")!
    static let termsURL = URL(string: "https://github.com/jason-Inplay/NanoBeaconSensor_iOS/blob/main/TERMS.md")!
    static let securityURL = URL(string: "https://github.com/jason-Inplay/NanoBeaconSensor_iOS/blob/main/SECURITY.md")!
    static let privacyPolicyURL = URL(string: "https://github.com/jason-Inplay/NanoBeaconSensor_iOS/blob/main/PRIVACY.md")!

    static let copyrightText = "© 2026 InPlay Inc. All rights reserved."
}
