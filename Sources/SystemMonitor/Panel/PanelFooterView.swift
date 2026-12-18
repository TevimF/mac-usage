import AppKit
import SwiftUI

struct PanelFooterView: View {
    var alertLabel: String?
    var onOpenActivityMonitor: () -> Void
    var onOpenSettings: () -> Void
    var onOpenAbout: () -> Void

    private var isCritical: Bool { alertLabel != nil }

    var body: some View {
        VStack(spacing: 9) {
            // One centered capsule group holding every action — no lone
            // button hanging off to the side.
            GlassGroup(spacing: 6) {
                if isCritical {
                    Button(L10n.t("Abrir Monitor de Atividade", "Open Activity Monitor"), action: onOpenActivityMonitor)
                        .font(.system(size: 11.5, weight: .semibold))
                        .glassProminentButton(tint: DesignColor.critical)
                } else {
                    Button(L10n.t("Monitor de Atividade", "Activity Monitor"), action: onOpenActivityMonitor)
                        .font(.system(size: 11.5))
                        .glassButton()
                    Button(L10n.t("Ajustes", "Settings"), action: onOpenSettings)
                        .font(.system(size: 11.5))
                        .glassButton()
                    Button(L10n.t("Sobre", "About"), action: onOpenAbout)
                        .font(.system(size: 11.5))
                        .glassButton()
                }
            }
            .frame(maxWidth: .infinity)

        }
        .padding(.top, 12)
        .overlay(alignment: .top) {
            Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5)
        }
    }
}
