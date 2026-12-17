import Foundation

enum AppColorScheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
}

/// Not a SwiftData entity — simple preferences, UserDefaults-backed.
/// Inherits `Observable` so SwiftUI tracks preference reads through the protocol.
protocol AppSettingsStore: AnyObject, Observable {
    var monthStartDay: Int { get set }
    var defaultCurrencyCode: String { get set }
    var defaultWalletID: UUID? { get set }
    var appLockEnabled: Bool { get set }
    var colorScheme: AppColorScheme { get set }
}

@Observable
@MainActor
final class UserDefaultsAppSettingsStore: AppSettingsStore {
    private enum Keys {
        static let monthStartDay = "settings.monthStartDay"
        static let defaultCurrencyCode = "settings.defaultCurrencyCode"
        static let defaultWalletID = "settings.defaultWalletID"
        static let appLockEnabled = "settings.appLockEnabled"
        static let colorScheme = "settings.colorScheme"
    }

    private let defaults: UserDefaults

    var monthStartDay: Int {
        didSet { defaults.set(monthStartDay, forKey: Keys.monthStartDay) }
    }
    var defaultCurrencyCode: String {
        didSet { defaults.set(defaultCurrencyCode, forKey: Keys.defaultCurrencyCode) }
    }
    var defaultWalletID: UUID? {
        didSet { defaults.set(defaultWalletID?.uuidString, forKey: Keys.defaultWalletID) }
    }
    var appLockEnabled: Bool {
        didSet { defaults.set(appLockEnabled, forKey: Keys.appLockEnabled) }
    }
    var colorScheme: AppColorScheme {
        didSet { defaults.set(colorScheme.rawValue, forKey: Keys.colorScheme) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        monthStartDay = defaults.object(forKey: Keys.monthStartDay) as? Int ?? 1
        defaultCurrencyCode = defaults.string(forKey: Keys.defaultCurrencyCode) ?? "IDR"
        defaultWalletID = defaults.string(forKey: Keys.defaultWalletID).flatMap(UUID.init)
        appLockEnabled = defaults.bool(forKey: Keys.appLockEnabled)
        colorScheme = AppColorScheme(rawValue: defaults.string(forKey: Keys.colorScheme) ?? "") ?? .system
    }
}
