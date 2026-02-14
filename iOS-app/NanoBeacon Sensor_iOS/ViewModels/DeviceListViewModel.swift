import Combine
import Foundation

struct SensorFilterState: Equatable {
    var searchText: String = ""
    var localNameFilterEnabled: Bool = false
    var localNameContains: String = ""
    var companyFilterEnabled: Bool = false
    var companyInput: String = ""
}

@MainActor
final class DeviceListViewModel: ObservableObject {
    @Published private(set) var devices: [DiscoveredDevice] = []
    @Published var isScanningEnabled = false
    @Published var filterState = SensorFilterState() {
        didSet { applyFilters() }
    }
    @Published private(set) var companyInputError: String?

    private var allDevices: [DiscoveredDevice] = []

    private let bleManager: BLEObserverManager

    init(bleManager: BLEObserverManager) {
        self.bleManager = bleManager

        bleManager.$publishedDevicesSnapshot
            .receive(on: DispatchQueue.main)
            .sink { [weak self] devices in
                self?.allDevices = devices
                self?.applyFilters()
            }
            .store(in: &cancellables)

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

    static func matchesFilters(_ sensor: DiscoveredDevice, _ state: SensorFilterState) -> Bool {
        let search = state.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !search.isEmpty {
            let candidate = sensor.displayName
            if candidate.range(of: search, options: [.caseInsensitive, .diacriticInsensitive]) == nil {
                return false
            }
        }

        if state.localNameFilterEnabled {
            let localFilter = state.localNameContains.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !localFilter.isEmpty else { return false }
            guard let localName = sensor.advertisedLocalName, !localName.isEmpty else { return false }
            if localName.range(of: localFilter, options: [.caseInsensitive, .diacriticInsensitive]) == nil {
                return false
            }
        }

        if state.companyFilterEnabled {
            guard let companyId = Self.parseCompanyFilterInput(state.companyInput) else {
                return false
            }
            if !sensor.companyIds.contains(companyId) {
                return false
            }
        }
        return true
    }

    static func parseCompanyFilterInput(_ input: String) -> UInt16? {
        AppSettings.parseCompanyIdInput(input)
    }

    private var cancellables = Set<AnyCancellable>()

    private func applyFilters() {
        if filterState.companyFilterEnabled && Self.parseCompanyFilterInput(filterState.companyInput) == nil {
            companyInputError = "Invalid Company ID"
        } else {
            companyInputError = nil
        }
        devices = allDevices.filter { Self.matchesFilters($0, filterState) }
    }
}
