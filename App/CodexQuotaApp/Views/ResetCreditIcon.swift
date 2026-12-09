import SwiftUI

struct ResetCreditIcon: View {
    private let stroke = StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 1.5)
                .strokeBorder(style: stroke)

            Path { path in
                path.move(to: CGPoint(x: 4.5, y: 2.5))
                path.addLine(to: CGPoint(x: 3.5, y: 2.5))
                path.addLine(to: CGPoint(x: 3.5, y: 5))
                path.addLine(to: CGPoint(x: 2.75, y: 6))
                path.addLine(to: CGPoint(x: 3.5, y: 7))
                path.addLine(to: CGPoint(x: 3.5, y: 9.5))
                path.addLine(to: CGPoint(x: 4.5, y: 9.5))

                path.move(to: CGPoint(x: 14.5, y: 3))
                path.addLine(to: CGPoint(x: 14.5, y: 9))
            }
            .stroke(style: stroke)
        }
        .frame(width: 18, height: 12)
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}
