import SwiftUI

struct KeepAwakeRowView: View {
    @ObservedObject private var controller = KeepAwakeController.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme

    @State private var choosingTime = false
    @State private var chosenTime = Date().addingTimeInterval(3600)

    var body: some View {
        let session = controller.session
        let active = session != nil
        let title = controller.title
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                if session?.end != nil {
                    Button("+15 min") { controller.extend() }
                        .controlSize(.small)
                        .help(L10n.t("Adicionar 15 minutos à sessão", "Add 15 minutes to this session"))
                }
                Menu {
                    Toggle(L10n.t("Permitir apagar a tela", "Allow display sleep"), isOn: Binding(
                        get: { controller.computerOnly }, set: controller.setComputerOnly
                    ))
                    if controller.hasBattery {
                        Picker(L10n.t("Proteção da bateria", "Battery protection"), selection: $controller.protection) {
                            ForEach(BatteryStop.allCases, id: \.self) { option in
                                Text(option.label).tag(option)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(L10n.t("Tela e bateria", "Display and battery"))
                .help(L10n.t("Tela e bateria", "Display and battery"))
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
                            Text(endLabel(end))
                                .detailStyle()
                        }
                        .accessibilityElement(children: .combine)
                    }
                } else {
                    cup(active ? 1 : 0)
                    Text(active ? L10n.t("Sem limite", "No time limit") : L10n.t("Padrão", "Default") + " · " + settings.keepAwakeDuration.label)
                        .detailStyle()
                }
                Spacer(minLength: 2)
                Menu(active ? L10n.t("Alterar", "Change") : L10n.t("Iniciar", "Start")) {
                    ForEach(KeepAwakeDuration.allCases) { duration in
                        Button(duration.label) {
                            choosingTime = false
                            controller.begin(duration)
                        }
                    }
                    Divider()
                    Button(L10n.t("Até um horário…", "Until a time…")) {
                        chosenTime = session?.end ?? Date().addingTimeInterval(3600)
                        choosingTime = true
                    }
                }
                .controlSize(.small)
                .fixedSize()
            }
            .lineLimit(1)
            if choosingTime {
                let deadline = AwakeSession.deadline(time: chosenTime, after: Date())
                HStack(spacing: 6) {
                    DatePicker(L10n.t("Até", "Until"), selection: $chosenTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.stepperField)
                        .fixedSize()
                    if let deadline, Calendar.current.isDateInTomorrow(deadline) {
                        Text(L10n.t("amanhã", "tomorrow")).detailStyle()
                    }
                    Spacer(minLength: 0)
                    Button(L10n.t("Cancelar", "Cancel")) { choosingTime = false }
                    Button("OK") {
                        if let deadline { controller.until(deadline) }
                        choosingTime = false
                    }
                    .disabled(deadline == nil)
                }
                .controlSize(.small)
            }
            if let message = controller.message {
                Text(message).detailStyle()
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(active ? Color(nsColor: CoffeeCupIcon.coffeeFill).opacity(0.12) : Color.primary.opacity(0.06))
        )
    }

    private func endLabel(_ end: Date) -> String {
        let day = Calendar.current.isDateInTomorrow(end) ? L10n.t("amanhã", "tomorrow") : L10n.t("até", "until")
        return day + " " + end.formatted(date: .omitted, time: .shortened)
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
