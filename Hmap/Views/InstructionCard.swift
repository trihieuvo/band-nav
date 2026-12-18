import SwiftUI

/// Thẻ chỉ dẫn lớn trên cùng khi đang dẫn đường.
/// Mũi tên tối thiểu 60pt ở cỡ chữ mặc định và co giãn theo Dynamic Type.
struct InstructionCard: View {
    let glyph: String
    let distance: String
    let instruction: String
    let thenInstruction: String

    @ScaledMetric(relativeTo: .largeTitle) private var glyphSize: CGFloat = 68
    @ScaledMetric(relativeTo: .largeTitle) private var distanceSize: CGFloat = 44

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(glyph)
                .font(.system(size: glyphSize, weight: .bold))
                .frame(minWidth: glyphSize, alignment: .center)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if !distance.isEmpty {
                    Text(distance)
                        .font(.system(size: distanceSize, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                }
                if !instruction.isEmpty {
                    Text(instruction)
                        .font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !thenInstruction.isEmpty {
                    Text(thenInstruction)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.14), radius: 8, y: 2)
    }
}

/// Quãng còn lại, thời gian còn lại, giờ đến.
struct TripStatsView: View {
    let remainingDistance: String
    let remainingTime: String
    let eta: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            stat(title: "Còn lại", value: remainingDistance)
            Divider().frame(height: 36)
            stat(title: "Thời gian", value: remainingTime)
            Divider().frame(height: 36)
            stat(title: "Đến lúc", value: eta)
        }
        .frame(maxWidth: .infinity)
    }

    private func stat(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
        .frame(maxWidth: .infinity)
    }
}
