import Foundation
import Combine

final class TemperatureLogStore: ObservableObject {
    @Published private(set) var lastUpdateToken = Date.distantPast

    private let fileManager: FileManager
    private let baseURL: URL
    private var lastLoggedAt: [String: Date] = [:]
    private var cancellables = Set<AnyCancellable>()
    private let settings: AppSettings

    init(settings: AppSettings, fileManager: FileManager = .default) {
        self.settings = settings
        self.fileManager = fileManager
        StartupProfiler.mark("TemperatureLogStore init start")
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        baseURL = appSupport.appendingPathComponent("NanoBeaconThermostat", isDirectory: true)
        ensureDirectories()
        scheduleCleanup()
        settings.$snapshot
            .sink { [weak self] _ in
                self?.scheduleCleanup()
            }
            .store(in: &cancellables)
        StartupProfiler.mark("TemperatureLogStore init end")
    }

    func appendIfNeeded(deviceId: String, mac: String?, temperatureC: Double, timestamp: Date, isViolation: Bool) {
        guard settings.snapshot.loggingEnabled else { return }
        let interval = TimeInterval(settings.snapshot.loggingIntervalSeconds)
        guard LogThrottler.shouldLog(lastLoggedAt: lastLoggedAt[deviceId], now: timestamp, interval: interval) else { return }

        let record = TemperatureLogRecord(deviceId: deviceId, mac: mac, timestamp: timestamp, temperatureC: temperatureC, isViolation: isViolation)
        append(record, deviceId: deviceId)
        lastLoggedAt[deviceId] = timestamp
    }

    func fetchRecent(deviceId: String, since: Date) -> [TemperatureLogRecord] {
        let records = load(deviceId: deviceId)
        return records.filter { $0.timestamp >= since }.sorted { $0.timestamp < $1.timestamp }
    }

    func deleteOlderThan(_ date: Date) {
        for url in listDeviceFiles() {
            let records = load(url: url).filter { $0.timestamp >= date }
            save(records, to: url)
        }
    }

    func exportCSV(deviceId: String) -> String {
        let records = load(deviceId: deviceId)
        var lines = ["timestamp,temperatureC,isViolation,mac"]
        let formatter = ISO8601DateFormatter()
        for record in records {
            let line = "\(formatter.string(from: record.timestamp)),\(record.temperatureC),\(record.isViolation),\(record.mac ?? "")"
            lines.append(line)
        }
        return lines.joined(separator: "\n")
    }

    private func append(_ record: TemperatureLogRecord, deviceId: String) {
        var records = load(deviceId: deviceId)
        records.append(record)
        save(records, deviceId: deviceId)
        lastUpdateToken = Date()
    }

    private func load(deviceId: String) -> [TemperatureLogRecord] {
        load(url: fileURL(for: deviceId))
    }

    private func load(url: URL) -> [TemperatureLogRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([TemperatureLogRecord].self, from: data)) ?? []
    }

    private func save(_ records: [TemperatureLogRecord], deviceId: String) {
        save(records, to: fileURL(for: deviceId))
    }

    private func save(_ records: [TemperatureLogRecord], to url: URL) {
        let data = try? JSONEncoder().encode(records)
        try? data?.write(to: url, options: [.atomic])
    }

    private func cleanup(using snapshot: AppSettingsSnapshot) {
        let days = snapshot.maxLogDays
        guard days > 0 else { return }
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date.distantPast
        deleteOlderThan(cutoff)
    }

    private func scheduleCleanup() {
        Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            let snapshot = await MainActor.run { self.settings.snapshot }
            self.cleanup(using: snapshot)
        }
    }

    private func ensureDirectories() {
        try? fileManager.createDirectory(at: baseURL, withIntermediateDirectories: true)
    }

    private func listDeviceFiles() -> [URL] {
        guard let files = try? fileManager.contentsOfDirectory(at: baseURL, includingPropertiesForKeys: nil) else { return [] }
        return files.filter { $0.pathExtension == "json" }
    }

    private func fileURL(for deviceId: String) -> URL {
        let safe = safeFileName(for: deviceId)
        return baseURL.appendingPathComponent(safe).appendingPathExtension("json")
    }

    private func safeFileName(for deviceId: String) -> String {
        guard let data = deviceId.data(using: .utf8) else { return UUID().uuidString }
        let base = data.base64EncodedString()
        let sanitized = base.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
        return sanitized
    }
}
