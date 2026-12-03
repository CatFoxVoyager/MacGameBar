import SwiftUI
import MacGameBarCore

public struct ControllerStatusRow: View {
    public let snapshot: ControllerSnapshot

    public init(snapshot: ControllerSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "gamecontroller.fill")
                .font(.body)
                .foregroundStyle(snapshot.isActive ? Color.accentColor : Color.secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(snapshot.name)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)

                    if snapshot.isActive {
                        Text("Active")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(
                                Capsule()
                                    .fill(Color.accentColor.opacity(0.16))
                            )
                    }
                }

                HStack(spacing: 8) {
                    Text(snapshot.transport.displayLabel)
                        .font(.caption2.monospaced().weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(
                            Capsule()
                                .fill(Color.secondary.opacity(0.14))
                        )

                    if let percentage = snapshot.batteryPercentage {
                        HStack(spacing: 3) {
                            Image(systemName: batterySymbolName(percentage: percentage))
                                .font(.caption2)
                                .foregroundStyle(batteryTint(percentage: percentage))
                            Text("\(percentage)%")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    } else if snapshot.batteryState == .charging {
                        HStack(spacing: 3) {
                            Image(systemName: "battery.100.bolt")
                                .font(.caption2)
                                .foregroundStyle(.green)
                            Text("Charging")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private func batterySymbolName(percentage: Int) -> String {
        if snapshot.batteryState == .charging {
            return "battery.100.bolt"
        }

        switch percentage {
        case 88...100:
            return "battery.100"
        case 63..<88:
            return "battery.75"
        case 38..<63:
            return "battery.50"
        case 13..<38:
            return "battery.25"
        default:
            return "battery.0"
        }
    }

    private func batteryTint(percentage: Int) -> Color {
        if snapshot.batteryState == .charging {
            return .green
        }
        if percentage <= 20 {
            return .orange
        }
        return .secondary
    }
}
