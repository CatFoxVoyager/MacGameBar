import SwiftUI
import MacGameBarCore

public struct OverlayConfirmationModalView: View {
    public let modal: ConfirmationModalState
    public let focusedNodeID: FocusNodeID?
    public let onSelectCancel: () -> Void
    public let onSelectConfirm: () -> Void

    public init(
        modal: ConfirmationModalState,
        focusedNodeID: FocusNodeID?,
        onSelectCancel: @escaping () -> Void,
        onSelectConfirm: @escaping () -> Void
    ) {
        self.modal = modal
        self.focusedNodeID = focusedNodeID
        self.onSelectCancel = onSelectCancel
        self.onSelectConfirm = onSelectConfirm
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    Image(systemName: modal.isDestructive ? "exclamationmark.triangle.fill" : "gamecontroller.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(confirmAccentColor)

                    Text(LocalizedStringKey(modal.title))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                }

                Text(LocalizedStringKey(modal.message))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 16) {
                    modalActionButton(
                        label: modal.cancelLabel,
                        glyph: .b,
                        isFocused: focusedNodeID == modal.cancelNodeID,
                        accentColor: Color.white.opacity(0.92),
                        fillColor: Color.white.opacity(0.14),
                        action: onSelectCancel
                    )

                    modalActionButton(
                        label: modal.confirmLabel,
                        glyph: .a,
                        isFocused: focusedNodeID == modal.confirmNodeID,
                        accentColor: confirmAccentColor,
                        fillColor: confirmAccentColor.opacity(0.24),
                        action: onSelectConfirm
                    )
                }
                .padding(.top, 4)
            }
            .padding(28)
            .frame(maxWidth: 480)
            .background {
                ZStack {
                    TranslucentSurfaceView(cornerRadius: 20)
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.black.opacity(0.56))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1.2)
            }
            .shadow(color: Color.black.opacity(0.55), radius: 28, x: 0, y: 12)
        }
        .accessibilityElement(children: .contain)
    }

    private var confirmAccentColor: Color {
        if modal.isDestructive {
            return Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0)
        }
        return CouchFocusRingModifier.defaultAccentColor
    }

    private func modalActionButton(
        label: String,
        glyph: XboxGlyphButton,
        isFocused: Bool,
        accentColor: Color,
        fillColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                XboxGlyphBadge(button: glyph, isCompact: true)
                Text(LocalizedStringKey(label))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isFocused ? fillColor : Color.white.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 14,
            accentColor: accentColor
        )
    }
}
