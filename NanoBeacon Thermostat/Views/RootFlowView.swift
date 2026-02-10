import SwiftUI

struct RootFlowView: View {
    @AppStorage("NanoBeaconThermostat.OnboardingComplete") private var onboardingComplete = false
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject var bleManager: BLEObserverManager

    var body: some View {
        Group {
            if onboardingComplete {
                DashboardView()
            } else {
                OnboardingView()
            }
        }
        .onAppear {
            bleManager.handleScenePhase(active: scenePhase == .active)
        }
        .onChange(of: scenePhase) { phase in
            bleManager.handleScenePhase(active: phase == .active)
        }
    }
}
