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
            StartupProfiler.mark("RootFlowView appeared")
            bleManager.handleScenePhase(active: scenePhase == .active)
            Task { @MainActor in
                await Task.yield()
                bleManager.setUIReady()
            }
        }
        .onChange(of: scenePhase) { phase in
            bleManager.handleScenePhase(active: phase == .active)
        }
    }
}
