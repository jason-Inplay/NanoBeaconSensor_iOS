import Combine
import Foundation

@MainActor
final class DeviceListViewModel: ObservableObject {
    @Published var devices: [DiscoveredDevice] = []
    @Published var isScanningEnabled = false

    private let bleManager: BLEObserverManager

    init(bleManager: BLEObserverManager) {
        self.bleManager = bleManager

        bleManager.$publishedDevicesSnapshot
            .receive(on: DispatchQueue.main)
            .assign(to: &$devices)

        bleManager.$isScanningEnabled
            .receive(on: DispatchQueue.main)
            .assign(to: &$isScanningEnabled)
    }

    func toggleScan() {
        bleManager.toggleScanningEnabled()
    }

    func restartScan() {
        bleManager.enableScanningFromUser()
    }
}
