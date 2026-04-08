import SwiftUI

/// Navy card back with diagonal crosshatch pattern — drawn with SwiftUI Canvas, no image assets.
struct CardBackView: View {
    var body: some View {
        Canvas { context, size in
            // Navy base (already set by CardView's fill, but we fill rounded rect cleanly)
            let rect = CGRect(origin: .zero, size: size)
            context.fill(
                Path(roundedRect: rect, cornerRadius: 7),
                with: .color(Color(red: 0.12, green: 0.22, blue: 0.55))
            )

            // --- Crosshatch diagonals ---
            let spacing: CGFloat = 8
            var path = Path()

            // Forward diagonals (top-left → bottom-right)
            var x: CGFloat = -size.height
            while x < size.width + size.height {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                x += spacing
            }

            // Backward diagonals (top-right → bottom-left)
            x = 0
            while x < size.width + size.height {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x - size.height, y: size.height))
                x += spacing
            }

            context.stroke(path, with: .color(.white.opacity(0.14)), lineWidth: 0.6)

            // Thin inner border
            context.stroke(
                Path(roundedRect: rect.insetBy(dx: 3, dy: 3), cornerRadius: 5),
                with: .color(.white.opacity(0.25)),
                lineWidth: 0.8
            )
        }
    }
}

#Preview {
    ZStack {
        Color(red: 0.18, green: 0.42, blue: 0.22)
        HStack(spacing: 8) {
            ForEach(0..<4) { _ in
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color(red: 0.12, green: 0.22, blue: 0.55))
                    CardBackView()
                }
                .frame(width: 56, height: 80)
                .shadow(radius: 2)
            }
        }
    }
    .ignoresSafeArea()
}
