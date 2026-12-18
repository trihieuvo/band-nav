import SwiftUI

/// Màn Xem trước: chọn tuyến thay thế, xem cảnh báo cao tốc, bắt đầu dẫn đường.
struct PreviewOverlay: View {
    @EnvironmentObject private var nav: NavigationEngine

    let onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Spacer()
                SettingsGearButton(action: onOpenSettings)
            }
            if let message = nav.errorMessage {
                ErrorBanner(message: message, onDismiss: { nav.errorMessage = nil })
            }
            Spacer(minLength: 0)
            panel
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chọn tuyến")
                        .font(.title2.bold())
                    Text(nav.destination?.name ?? "Đích đến")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if nav.simulating {
                    Label("Mô phỏng", systemImage: "play.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.quaternary, in: Capsule())
                }
            }
            if nav.previewRoutes.isEmpty {
                Text("Chưa có tuyến nào.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                CappedScrollView(maxHeight: 250) {
                    VStack(spacing: 8) {
                        ForEach(Array(nav.previewRoutes.indices), id: \.self) { index in
                            RouteOptionRow(
                                route: nav.previewRoutes[index],
                                index: index,
                                selected: index == nav.selectedRouteIndex
                            ) {
                                nav.selectPreviewRoute(index)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity)
                }
            }
            if let warning = nav.warningMessage {
                WarningBanner(message: warning)
            }
            if !nav.summary.isEmpty {
                Text(nav.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Bắt đầu dẫn đường") {
                nav.startNavigation()
            }
            .buttonStyle(PrimaryBigButtonStyle())
            .disabled(nav.previewRoutes.isEmpty)
            Button("Quay lại") {
                nav.stop()
            }
            .buttonStyle(SecondaryBigButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
    }
}

private struct RouteOptionRow: View {
    let route: NavRoute
    let index: Int
    let selected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(selected ? Color.accentColor : Color.gray)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tuyến \(index + 1)")
                        .font(.headline)
                    Text("\(Geo.format(route.distance)) · \(RouteFormatter.formatDuration(route.expectedTravelTime))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !route.name.isEmpty {
                        Text(route.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if route.hasHighways || route.hasTolls {
                        HStack(spacing: 6) {
                            if route.hasHighways {
                                badge("Có cao tốc", color: .orange)
                            }
                            if route.hasTolls {
                                badge("Thu phí", color: .purple)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                selected ? Color.accentColor.opacity(0.15) : Color.gray.opacity(0.12),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.accentColor : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.18), in: Capsule())
    }
}
