import SwiftUI

/// Màn Đã đến nơi.
struct ArrivedOverlay: View {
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
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text(nav.glyph)
                        .font(.system(size: 64, weight: .bold))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Đã đến nơi")
                            .font(.largeTitle.bold())
                        Text(nav.destination?.name ?? "")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                if !nav.summary.isEmpty {
                    Text(nav.summary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("Xong") {
                    nav.stop()
                }
                .buttonStyle(PrimaryBigButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground()
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }
}
