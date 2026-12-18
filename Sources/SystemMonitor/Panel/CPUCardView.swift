import SwiftUI

struct CPUCardView: View {
    var sample: MetricSample
    var accent: Color
    var isCritical: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CPU")
                        .eyebrowStyle()
                    Text(sample.gpuPercent == nil
                         ? "\(sample.cpuModel) · \(sample.cpuCoreCount) \(L10n.t("núcleos", "cores"))"
                         : "\(sample.cpuModel) · GPU \(sample.gpuText)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                HStack(alignment: .top, spacing: 1) {
                    Text(Formatting.percent(sample.cpuPercent))
                        .font(.system(size: 30, weight: .semibold))
                        .monospacedDigit()
                    Text("%")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(isCritical ? DesignColor.critical : Color.primary)
            }

            SparklineChartView(history: sample.cpuHistory, positions: sample.historyPositions, color: isCritical ? DesignColor.critical : accent)
                .frame(height: 54)

            HStack {
                Text("\(L10n.t("usuário", "user")) \(Formatting.percent(sample.cpuUserPercent))%")
                Spacer()
                Text("\(L10n.t("sistema", "system")) \(sample.displayedSystemPercent)%")
                Spacer()
                Text("\(sample.historySeconds) s")
            }
            .detailStyle()
            .monospacedDigit()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isCritical ? DesignColor.critical.opacity(0.12) : Color.primary.opacity(0.06))
        )
    }
}
