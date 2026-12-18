import SwiftUI
import UIKit

/// Mở trang Cài đặt của app trong iOS.
enum AppSystemSettings {
    @MainActor
    static func open() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// Nút chính lớn, cao tối thiểu 56pt để bấm một tay.
struct PrimaryBigButtonStyle: ButtonStyle {
    var color: Color
    @Environment(\.isEnabled) private var isEnabled

    init(color: Color = .accentColor) {
        self.color = color
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 12)
            .foregroundStyle(.white)
            .background(
                color.opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.9 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Nút phụ nền kính, cao tối thiểu 56pt.
struct SecondaryBigButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    init() { }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 12)
            .foregroundStyle(.primary)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.15), lineWidth: 1)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    /// Nền thẻ bo góc, tự thích ứng sáng/tối.
    func cardBackground(cornerRadius: CGFloat = 20) -> some View {
        self
            .padding(14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.14), radius: 8, y: 2)
    }
}

/// ScrollView chỉ chiếm đúng chiều cao nội dung (tối đa `maxHeight`),
/// để phần trống bên dưới không chặn chạm/kéo bản đồ.
struct CappedScrollView<Content: View>: View {
    let maxHeight: CGFloat
    let showsIndicators: Bool
    let defaultAnchor: UnitPoint?
    private let content: Content

    init(
        maxHeight: CGFloat,
        showsIndicators: Bool = false,
        defaultAnchor: UnitPoint? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.maxHeight = maxHeight
        self.showsIndicators = showsIndicators
        self.defaultAnchor = defaultAnchor
        self.content = content()
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView(.vertical, showsIndicators: showsIndicators) {
                content
            }
            .defaultScrollAnchor(defaultAnchor)
        }
        .frame(maxHeight: maxHeight)
    }
}

/// Nút mở Cài đặt dùng chung ở các màn.
struct SettingsGearButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape.fill")
                .font(.title2)
                .frame(width: 52, height: 52)
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cài đặt")
    }
}

/// Chọn phương tiện bằng các nút lớn (≥52pt) thay cho segmented control nhỏ.
struct TransportPicker: View {
    @Binding var selection: Transport

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Transport.allCases) { item in
                Button {
                    selection = item
                } label: {
                    Label(item.rawValue, systemImage: symbol(for: item))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(selection == item ? Color.white : Color.primary)
                        .background(
                            selection == item ? Color.accentColor : Color.gray.opacity(0.18),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func symbol(for item: Transport) -> String {
        switch item {
        case .motorbike: return "bicycle"
        case .car: return "car.fill"
        case .walking: return "figure.walk"
        }
    }
}
