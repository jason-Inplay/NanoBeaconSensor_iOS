import SwiftUI
#if canImport(Charts)
import Charts
#endif

struct HistoryChartView: View {
    let records: [TemperatureLogRecord]
    let unit: TemperatureUnit
    let lowThresholdEnabled: Bool
    let lowThresholdC: Double
    let highThresholdEnabled: Bool
    let highThresholdC: Double

    var body: some View {
        Group {
            if #available(iOS 16.0, *), canUseCharts {
                ChartsHistoryView(
                    records: records,
                    unit: unit,
                    lowThresholdEnabled: lowThresholdEnabled,
                    lowThresholdC: lowThresholdC,
                    highThresholdEnabled: highThresholdEnabled,
                    highThresholdC: highThresholdC
                )
            } else {
                SimpleHistoryChart(
                    records: records,
                    unit: unit,
                    lowThresholdEnabled: lowThresholdEnabled,
                    lowThresholdC: lowThresholdC,
                    highThresholdEnabled: highThresholdEnabled,
                    highThresholdC: highThresholdC
                )
            }
        }
        .frame(height: 220)
    }

    private var canUseCharts: Bool {
        #if canImport(Charts)
        return true
        #else
        return false
        #endif
    }
}

#if canImport(Charts)
@available(iOS 16.0, *)
struct ChartsHistoryView: View {
    let records: [TemperatureLogRecord]
    let unit: TemperatureUnit
    let lowThresholdEnabled: Bool
    let lowThresholdC: Double
    let highThresholdEnabled: Bool
    let highThresholdC: Double

    var body: some View {
        Chart {
            ForEach(records) { record in
                let display = TemperatureConverter.toDisplay(record.temperatureC, unit: unit)
                LineMark(
                    x: .value("Time", record.timestamp),
                    y: .value("Temp", display)
                )
                .foregroundStyle(AppStyle.accent)

                PointMark(
                    x: .value("Time", record.timestamp),
                    y: .value("Temp", display)
                )
                .foregroundStyle(record.isViolation ? AppStyle.warning : AppStyle.accent)
            }

            if lowThresholdEnabled {
                let low = TemperatureConverter.toDisplay(lowThresholdC, unit: unit)
                RuleMark(y: .value("Low", low))
                    .foregroundStyle(AppStyle.warning.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }

            if highThresholdEnabled {
                let high = TemperatureConverter.toDisplay(highThresholdC, unit: unit)
                RuleMark(y: .value("High", high))
                    .foregroundStyle(AppStyle.warning.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }
        }
        .chartYAxisLabel(TemperatureConverter.symbol(for: unit))
    }
}
#endif

struct SimpleHistoryChart: View {
    let records: [TemperatureLogRecord]
    let unit: TemperatureUnit
    let lowThresholdEnabled: Bool
    let lowThresholdC: Double
    let highThresholdEnabled: Bool
    let highThresholdC: Double

    var body: some View {
        GeometryReader { proxy in
            let points = normalizedPoints(size: proxy.size)
            ZStack {
                if let low = thresholdLine(value: lowThresholdEnabled ? lowThresholdC : nil, size: proxy.size) {
                    low.stroke(AppStyle.warning.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4]))
                }
                if let high = thresholdLine(value: highThresholdEnabled ? highThresholdC : nil, size: proxy.size) {
                    high.stroke(AppStyle.warning.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4]))
                }
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first.point)
                    for point in points.dropFirst() {
                        path.addLine(to: point.point)
                    }
                }
                .stroke(AppStyle.accent, lineWidth: 2)

                ForEach(points, id: \.id) { point in
                    Circle()
                        .fill(point.isViolation ? AppStyle.warning : AppStyle.accent)
                        .frame(width: 6, height: 6)
                        .position(point.point)
                }
            }
        }
    }

    private func normalizedPoints(size: CGSize) -> [ChartPoint] {
        guard let minDate = records.map({ $0.timestamp }).min(),
              let maxDate = records.map({ $0.timestamp }).max() else { return [] }
        let temps = records.map { TemperatureConverter.toDisplay($0.temperatureC, unit: unit) }
        guard let minTemp = temps.min(), let maxTemp = temps.max() else { return [] }

        let timeSpan = max(maxDate.timeIntervalSince(minDate), 1)
        let tempSpan = max(maxTemp - minTemp, 0.1)

        return records.map { record in
            let displayTemp = TemperatureConverter.toDisplay(record.temperatureC, unit: unit)
            let x = CGFloat(record.timestamp.timeIntervalSince(minDate) / timeSpan) * size.width
            let y = size.height - CGFloat((displayTemp - minTemp) / tempSpan) * size.height
            return ChartPoint(id: record.id, point: CGPoint(x: x, y: y), isViolation: record.isViolation)
        }
    }

    private func thresholdLine(value: Double?, size: CGSize) -> Path? {
        guard let value else { return nil }
        let temps = records.map { TemperatureConverter.toDisplay($0.temperatureC, unit: unit) }
        guard let minTemp = temps.min(), let maxTemp = temps.max() else { return nil }
        let displayValue = TemperatureConverter.toDisplay(value, unit: unit)
        let tempSpan = max(maxTemp - minTemp, 0.1)
        let y = size.height - CGFloat((displayValue - minTemp) / tempSpan) * size.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y))
        path.addLine(to: CGPoint(x: size.width, y: y))
        return path
    }

    private struct ChartPoint: Identifiable {
        let id: UUID
        let point: CGPoint
        let isViolation: Bool
    }
}
