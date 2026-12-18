import Foundation

enum SettingsKey {
    static let avoidTolls = "avoidTolls"
    static let bandEnabled = "bandEnabled"
    static let speedBasedMilestones = "speedBasedMilestones"
    static let muteNotificationSound = "muteNotificationSound"
    static let cleanupNotifications = "cleanupNotifications"
    static let keepScreenOn = "keepScreenOn"
    static let forceDark = "forceDark"
    static let voiceEnabled = "voiceEnabled"
    static let avoidHighways = "avoidHighways"
}

struct AppSettings {
    /// Đăng ký giá trị mặc định (không ghi đè lựa chọn đã lưu của người dùng).
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            SettingsKey.avoidHighways: true,
            SettingsKey.bandEnabled: true,
            SettingsKey.speedBasedMilestones: true,
            SettingsKey.cleanupNotifications: true,
            SettingsKey.keepScreenOn: true,
            SettingsKey.avoidTolls: false,
            SettingsKey.muteNotificationSound: false,
            SettingsKey.forceDark: false,
            SettingsKey.voiceEnabled: false
        ])
    }

    private static func bool(_ key: String) -> Bool {
        UserDefaults.standard.bool(forKey: key)
    }

    static var avoidHighways: Bool { bool(SettingsKey.avoidHighways) }
    static var avoidTolls: Bool { bool(SettingsKey.avoidTolls) }
    static var bandEnabled: Bool { bool(SettingsKey.bandEnabled) }
    static var speedBasedMilestones: Bool { bool(SettingsKey.speedBasedMilestones) }
    static var muteNotificationSound: Bool { bool(SettingsKey.muteNotificationSound) }
    static var cleanupNotifications: Bool { bool(SettingsKey.cleanupNotifications) }
    static var keepScreenOn: Bool { bool(SettingsKey.keepScreenOn) }
    static var forceDark: Bool { bool(SettingsKey.forceDark) }
    static var voiceEnabled: Bool { bool(SettingsKey.voiceEnabled) }
}
