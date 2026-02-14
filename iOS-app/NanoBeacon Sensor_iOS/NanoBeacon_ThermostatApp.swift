import SwiftUI
import UIKit

@main
struct NanoBeacon_ThermostatApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var profileStore: DeviceProfileStore
    @StateObject private var addedStore: AddedSensorsStore
    @StateObject private var logStore: TemperatureLogStore
    @StateObject private var notificationManager: NotificationManager
    @StateObject private var bleManager: BLEObserverManager

    init() {
        StartupProfiler.mark("App init start")
        let defaults = UserDefaults.standard
        let legacySettings: LegacyAppSettingsSnapshot?
        if let data = defaults.data(forKey: AppSettings.storageKey),
           let decoded = try? JSONDecoder().decode(LegacyAppSettingsSnapshot.self, from: data) {
            legacySettings = decoded
        } else {
            legacySettings = nil
        }

        let backgroundColor = UIColor(AppStyle.background)

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = backgroundColor
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance

        UIScrollView.appearance().backgroundColor = .clear
        UITableView.appearance().backgroundColor = .clear

        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.backgroundColor = backgroundColor
            }
        }

        let settings = AppSettings(defaults: defaults)
        let profileStore = DeviceProfileStore(defaults: defaults, legacyDefaults: legacySettings)
        let addedStore = AddedSensorsStore(defaults: defaults)
        let logStore = TemperatureLogStore(settings: settings)
        let notificationManager = NotificationManager()
        let bleManager = BLEObserverManager(settings: settings, profileStore: profileStore, addedStore: addedStore, logStore: logStore, notificationManager: notificationManager, defaults: defaults)
        _settings = StateObject(wrappedValue: settings)
        _profileStore = StateObject(wrappedValue: profileStore)
        _addedStore = StateObject(wrappedValue: addedStore)
        _logStore = StateObject(wrappedValue: logStore)
        _notificationManager = StateObject(wrappedValue: notificationManager)
        _bleManager = StateObject(wrappedValue: bleManager)
        StartupProfiler.mark("App init end")
    }

    var body: some Scene {
        WindowGroup {
            FullScreenRootView {
                Group {
                    if #available(iOS 16.0, *) {
                        NavigationStack {
                            RootFlowView()
                        }
                    } else {
                        NavigationView {
                            RootFlowView()
                        }
                    }
                }
                .environmentObject(settings)
                .environmentObject(profileStore)
                .environmentObject(addedStore)
                .environmentObject(logStore)
                .environmentObject(notificationManager)
                .environmentObject(bleManager)
            }
        }
    }
}
