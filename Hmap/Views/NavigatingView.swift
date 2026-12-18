import SwiftUI

/// Màn Đang đi: chỉ dẫn lớn, "Sau đó", quãng/thời gian/giờ đến, về vị trí/toàn tuyến, kết thúc có xác nhận.
struct NavigatingOverlay: View {
    @EnvironmentObject private var nav: NavigationEngine

    let onRecenter: () -> Void
    let onOverview: () -> Void
    let onOpenSettings: () -> Void

    @State private var showEndConfirm = false

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Spacer()
                SettingsGearButton(action: onOpenSettings)
            }
            if let message = nav.errorMessage {
                ErrorBanner(message: message, onDismiss: { nav.errorMessage = nil })
            }
            if let warning = nav.warningMessage {
                WarningBanner(message: warning)
            }
            InstructionCard(
                glyph: nav.glyph,
                distance: nav.distanceText,
                instruction: nav.instruction,
                thenInstruction: nav.thenInstruction
            )
            Spacer(minLength: 8)
            bottomControls
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .alert("Kết thúc dẫn đường?", isPresented: $showEndConfirm) {
            Button("Kết thúc", role: .destructive) {
                nav.stop()
            }
            Button("Tiếp tục", role: .cancel) { }
        } message: {
            Text("Chuyến đi sẽ dừng lại và thông báo dẫn đường sẽ được dọn.")
        }
    }

    private var bottomControls: some View {
        VStack(spacing: 10) {
            TripStatsView(
                remainingDistance: nav.remainingDistanceText,
                remainingTime: nav.remainingTimeText,
                eta: nav.etaText
            )
            HStack(spacing: 10) {
                Button {
                    onRecenter()
                } label: {
                    Label("Về vị trí", systemImage: "location.fill")
                }
                .buttonStyle(SecondaryBigButtonStyle())
                Button {
                    onOverview()
                } label: {
                    Label("Toàn tuyến", systemImage: "map")
                }
                .buttonStyle(SecondaryBigButtonStyle())
            }
            Button(role: .destructive) {
                showEndConfirm = true
            } label: {
                Label("Kết thúc", systemImage: "stop.circle.fill")
            }
            .buttonStyle(PrimaryBigButtonStyle(color: .red))
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
    }
}
