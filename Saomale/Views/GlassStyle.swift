import SwiftUI

/// 液态玻璃风格（兼容实现）：
/// 不使用 iOS 26 的 glassEffect API（CI 的 Xcode 版本不确定），
/// 用 ultraThinMaterial + 高光描边 + 柔和阴影模拟，保证 iOS 17 可编译运行。
struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = 28

    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.65),
                                     Color.white.opacity(0.15),
                                     Color.white.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing),
                        lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(0.12), radius: 18, x: 0, y: 8)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 28) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius))
    }
}

/// 全局渐变背景，让玻璃材质有东西可透
struct AppBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.85, green: 0.90, blue: 1.00),
                     Color(red: 0.93, green: 0.87, blue: 1.00),
                     Color(red: 1.00, green: 0.92, blue: 0.85)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing)
        .ignoresSafeArea()
    }
}

/// 三颗星点选（再点同一颗取消）
struct StarPicker: View {
    @Binding var stars: Int
    var size: CGFloat = 30

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...3, id: \.self) { i in
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                        stars = (stars == i) ? 0 : i
                    }
                } label: {
                    Image(systemName: i <= stars ? "star.fill" : "star")
                        .font(.system(size: size))
                        .foregroundStyle(i <= stars ? Color.orange : Color.secondary.opacity(0.55))
                        .scaleEffect(i <= stars ? 1.12 : 1.0)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(i) 星")
            }
        }
    }
}
