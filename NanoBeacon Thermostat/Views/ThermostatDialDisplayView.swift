import SwiftUI

struct ThermostatDialDisplayView: View {
    let temperatureC: Double?
    let isViolation: Bool
    let lastUpdated: Date?
    let unit: TemperatureUnit
    let lowThreshold: Double?
    let highThreshold: Double?

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let lineWidth = size * 0.08
            let ringColor = isViolation ? AppStyle.warning : AppStyle.accent

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [AppStyle.dialInner, AppStyle.dialOuter],
                            center: .center,
                            startRadius: size * 0.05,
                            endRadius: size * 0.6
                        )
                    )
                    .shadow(color: AppStyle.shadow, radius: 14, x: 0, y: 8)

                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [ringColor.opacity(0.2), ringColor.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: lineWidth + 6
                    )

                Circle()
                    .stroke(ringColor.opacity(0.2), lineWidth: lineWidth)

                Circle()
                    .trim(from: 0.05, to: 0.95)
                    .stroke(
                        AngularGradient(
                            colors: [ringColor, ringColor.opacity(0.6), ringColor],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.65), Color.white.opacity(0.20), Color.white.opacity(0.0)],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )
                    .blendMode(.screen)
                    .clipShape(Circle())

                VStack(spacing: 8) {
                    Text(displayTemperature)
                        .font(.system(size: size * 0.22, weight: .medium, design: .rounded))
                        .foregroundColor(AppStyle.primaryText)
                    Text(TemperatureConverter.symbol(for: unit))
                        .font(.system(size: size * 0.08, weight: .semibold))
                        .foregroundColor(AppStyle.secondaryText)
                    Text(lastUpdatedText)
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
        }
    }

    private var displayTemperature: String {
        guard let temperatureC else { return "--" }
        let display = TemperatureConverter.toDisplay(temperatureC, unit: unit)
        return String(format: "%.1f", display)
    }

    private var lastUpdatedText: String {
        guard let lastUpdated else { return "No recent data" }
        let seconds = Int(Date().timeIntervalSince(lastUpdated))
        if seconds < 5 { return "Updated just now" }
        return "Updated \(seconds)s ago"
    }

    private var accessibilityLabel: String {
        let unitSymbol = TemperatureConverter.symbol(for: unit)
        if let temperatureC {
            let display = TemperatureConverter.toDisplay(temperatureC, unit: unit)
            return String(format: "Temperature %.1f %@", display, unitSymbol)
        }
        return "Temperature unavailable"
    }
}
