import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var notificationManager: NotificationManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("IN120 sensors broadcast temperature via BLE advertisements (Tx-only). The app does not connect but listens for broadcasts.")
                        Text("Device-specific parsing settings are available in each device screen.")
                    }
                        .font(.subheadline)
                        .foregroundColor(AppStyle.secondaryText)
                }

                SectionHeader(title: "Notifications")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Notifications")
                            Spacer()
                            Text(notificationStatusText)
                                .foregroundColor(AppStyle.secondaryText)
                        }

                        Button("Request Permission") {
                            notificationManager.requestAuthorization()
                        }
                    }
                }

                SectionHeader(title: "Logging")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Enable Logging", isOn: Binding(
                            get: { settings.snapshot.loggingEnabled },
                            set: { settings.snapshot.loggingEnabled = $0 }
                        ))

                        Stepper("Interval: \(settings.snapshot.loggingIntervalSeconds)s", value: Binding(
                            get: { settings.snapshot.loggingIntervalSeconds },
                            set: { settings.snapshot.loggingIntervalSeconds = $0 }
                        ), in: 5...300)

                        Stepper("Retention: \(settings.snapshot.maxLogDays)d", value: Binding(
                            get: { settings.snapshot.maxLogDays },
                            set: { settings.snapshot.maxLogDays = $0 }
                        ), in: 1...90)
                    }
                }

                SectionHeader(title: "Onboarding")
                Card {
                    Button("Replay Onboarding") {
                        UserDefaults.standard.set(false, forKey: "NanoBeaconThermostat.OnboardingComplete")
                    }
                    .buttonStyle(.bordered)
                }

                SectionHeader(title: "About")
                Card {
                    NavigationLink {
                        AboutView()
                    } label: {
                        HStack {
                            Text("About")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(AppStyle.secondaryText)
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("App Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { notificationManager.refreshAuthorizationStatus() }
    }

    private var numberFormatter: NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 4
        return formatter
    }

    private var notificationStatusText: String {
        switch notificationManager.authorizationStatus {
        case .authorized: return "Authorized"
        case .denied: return "Denied"
        case .provisional: return "Provisional"
        case .ephemeral: return "Ephemeral"
        case .notDetermined: return "Not Determined"
        @unknown default: return "Unknown"
        }
    }
}
