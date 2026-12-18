import SwiftUI

/// Trạng thái đang tính tuyến, có thể huỷ.
struct RoutingOverlay: View {
    @EnvironmentObject private var nav: NavigationEngine

    var body: some View {
        VStack(spacing: 10) {
            if let message = nav.errorMessage {
                ErrorBanner(message: message, onDismiss: { nav.errorMessage = nil })
            }
            Spacer(minLength: 0)
            VStack(spacing: 14) {
                ProgressView()
                    .scaleEffect(1.4)
                Text("Đang tính tuyến…")
                    .font(.title2.weight(.bold))
                if let destination = nav.destination {
                    Text("Đến \(destination.name ?? "đích")")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if nav.simulating {
                    Label("Mô phỏng", systemImage: "play.circle")
                        .foregroundStyle(.secondary)
                }
                Button("Huỷ") {
                    nav.stop()
                }
                .buttonStyle(SecondaryBigButtonStyle())
            }
            .frame(maxWidth: .infinity)
            .cardBackground()
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }
}
