import SwiftUI
import UIKit

struct OnboardingView: View {
    @EnvironmentObject var bleManager: BLEObserverManager
    @AppStorage("NanoBeaconThermostat.OnboardingComplete") private var onboardingComplete = false
    @State private var step: Int = 0

    var body: some View {
        VStack(spacing: 24) {
            TabView(selection: $step) {
                onboardingCard(
                    title: "Set up your IN120 Temperature Sensor",
                    bullets: ["Live temperature", "Alerts", "History"],
                    systemImage: "thermometer.medium"
                )
                .tag(0)

                onboardingCard(
                    title: "How it works",
                    bullets: ["Power on your sensor", "Keep it nearby", "The app scans for IN120 broadcasts"],
                    systemImage: "dot.radiowaves.left.and.right"
                )
                .tag(1)

                permissionCard
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            HStack {
                Button(step == 0 ? "" : "Back") {
                    step = max(step - 1, 0)
                }
                .opacity(step == 0 ? 0 : 1)

                Spacer()

                Button(step == 2 ? "Get Started" : "Next") {
                    if step < 2 {
                        step += 1
                    } else {
                        onboardingComplete = true
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal)
        }
        .padding(.vertical)
        .background(AppStyle.background.ignoresSafeArea())
    }

    private func onboardingCard(title: String, bullets: [String], systemImage: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 52))
                .foregroundColor(AppStyle.accent)

            Text(title)
                .font(.title2)
                .fontWeight(.semibold)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(bullets, id: \.self) { bullet in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(AppStyle.accent)
                        Text(bullet)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }
            }
        }
        .padding(.horizontal)
    }

    private var permissionCard: some View {
        VStack(spacing: 16) {
            Image(systemName: "bolt.horizontal.circle")
                .font(.system(size: 52))
                .foregroundColor(AppStyle.accent)

            Text("Bluetooth permission")
                .font(.title2)
                .fontWeight(.semibold)

            Text("We use Bluetooth to scan for IN120 advertisements. The app does not pair or connect.")
                .font(.subheadline)
                .foregroundColor(AppStyle.secondaryText)
                .multilineTextAlignment(.center)

            Button("Allow Bluetooth") {
                bleManager.enableScanningFromUser()
            }
            .buttonStyle(.borderedProminent)

            if bleManager.bluetoothState == .unauthorized {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal)
    }
}
