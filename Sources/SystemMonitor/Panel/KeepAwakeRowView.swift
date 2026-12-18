import SwiftUI

struct KeepAwakeRowView: View {
    @ObservedObject private var controller = KeepAwakeController.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let session = controller.session
        let active = session != nil
        let title = L10n.t("Manter tela ativa", "Keep screen awake")
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Toggle(title, isOn: Binding(
                    get: { controller.isActive },
                    set: { _ in controller.toggle() }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
            }
            HStack(spacing: 4) {
                if let session, let end = session.end {
                    TimelineView(.periodic(from: session.start, by: 1)) { context in
                        let now = context.date
                        let seconds = Int(ceil(session.remaining(at: now) ?? 0))
                        let countdown = String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
                        HStack(spacing: 4) {
                            cup(session.fraction(at: now))
                            Text(countdown)
                                .monospacedDigit()
                                .font(.system(size: 11, weight: .medium))
                            Text("· " + L10n.t("até", "until") + " " + end.formatted(date: .omitted, time: .shortened))
                                .detailStyle()
                        }
                        .accessibilityElement(children: .combine)
                    }
                } else {
                    cup(active ? 1 : 0)
                    Text(active ? L10n.t("Sem limite", "No time limit") : L10n.t("Duração", "Duration"))
                        .detailStyle()
                }
                Spacer(minLength: 2)
                Picker(L10n.t("Duração", "Duration"), selection: $settings.keepAwakeDuration) {
                    ForEach(KeepAwakeDuration.allCases) { duration in
                        Text(duration.label).tag(duration)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .fixedSize()
            }
            .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(active ? Color(nsColor: CoffeeCupIcon.coffeeFill).opacity(0.12) : Color.primary.opacity(0.06))
        )
    }

    private func cup(_ fraction: Double) -> some View {
        PanelCup(level: Int((fraction * 20).rounded(.up)), scheme: scheme)
            .equatable()
            .accessibilityHidden(true)
    }
}

private struct PanelCup: View, Equatable {
    let level: Int
    let scheme: ColorScheme

    var body: some View {
        let ink = scheme == .dark ? NSColor.white : NSColor.black
        let image = NSImage(size: CGSize(width: 32, height: 32), flipped: false) { rect in
            CoffeeCupIcon.draw(in: rect.offsetBy(dx: 0, dy: 4), fraction: Double(level) / 20, cupColor: ink.withAlphaComponent(0.8))
            return true
        }
        return Image(nsImage: image)
    }
}
