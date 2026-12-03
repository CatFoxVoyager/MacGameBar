import SwiftUI
import MacGameBarCore

public struct TriggerLogListView: View {
    public let entries: [TriggerEvent]
    public let activeChordName: String
    public let onClear: () -> Void

    public init(
        entries: [TriggerEvent],
        activeChordName: String,
        onClear: @escaping () -> Void
    ) {
        self.entries = entries
        self.activeChordName = activeChordName
        self.onClear = onClear
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Last Trigger")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                if !entries.isEmpty {
                    Button("Clear", action: onClear)
                        .buttonStyle(.borderless)
                        .font(.caption)
                }
            }

            if entries.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("No triggers recorded yet")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("Press the Xbox Guide button or hold \(activeChordName) from any app to verify triggers live.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.03))
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 5) {
                        ForEach(entries) { event in
                            TriggerLogRow(event: event)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: 136)
            }
        }
    }
}

private struct TriggerLogRow: View {
    let event: TriggerEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(kindBadgeLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(kindBadgeColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(
                        Capsule()
                            .fill(kindBadgeColor.opacity(0.15))
                    )

                Text(event.source.displayName)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        Capsule()
                            .fill(Color.secondary.opacity(0.12))
                    )

                Spacer(minLength: 4)

                Text("\(event.holdDurationMs) ms")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                Text(event.controllerName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(formattedTimestamp)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var kindBadgeLabel: LocalizedStringKey {
        switch event.kind {
        case .guideShortPress:
            return "Guide Short"
        case .guideLongPress:
            return "Guide Long"
        case .fallbackChord(let preset):
            return "Chord: \(preset.displayName)"
        }
    }

    private var kindBadgeColor: Color {
        switch event.kind {
        case .guideShortPress:
            return .accentColor
        case .guideLongPress:
            return .purple
        case .fallbackChord:
            return .teal
        }
    }

    private var formattedTimestamp: String {
        event.timestamp.formatted(
            .dateTime
                .hour(.twoDigits(amPM: .omitted))
                .minute(.twoDigits)
                .second(.twoDigits)
                .secondFraction(.fractional(3))
        )
    }
}
