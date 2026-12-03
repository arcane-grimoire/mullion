import Mullion
import SwiftUI

struct DrawingView: View {
    var id: String
    var drawing: Drawing
    var panel: Panel

    var body: some View {
        Canvas { context, _ in
            for shape in drawing.shapes { draw(shape, in: &context) }
        }
        .frame(width: drawing.width, height: drawing.height)
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { panel.click(id, atX: $0.x, y: $0.y) }
        .accessibilityLabel(drawing.label)
        .accessibilityChildren {
            // Each clickable shape is a button to VoiceOver.
            ForEach(Array(drawing.shapes.enumerated()), id: \.offset) { _, shape in
                if let centre = shape.centre, shape.id != nil {
                    Button(shape.label ?? shape.id ?? "") { panel.click(id, atX: centre.x, y: centre.y) }
                }
            }
        }
    }

    private func draw(_ shape: Drawing.Shape, in context: inout GraphicsContext) {
        let path: Path
        switch shape.form {
        case .rect(let x, let y, let w, let h, let radius):
            path = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius)
        case .circle(let x, let y, let r):
            path = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        case .line(let x, let y, let x2, let y2):
            path = Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x2, y: y2)) }
        case .label(let x, let y, let text):
            context.draw(Text(text).font(.caption).foregroundStyle((shape.fill ?? .role(.primary)).color),
                         at: CGPoint(x: x, y: y))
            return
        }
        if let fill = shape.fill { context.fill(path, with: .color(fill.color)) }
        if let stroke = shape.stroke { context.stroke(path, with: .color(stroke.color), lineWidth: shape.lineWidth) }
    }
}

private extension Drawing.Shape {
    var centre: CGPoint? {
        switch form {
        case .rect(let x, let y, let w, let h, _): CGPoint(x: x + w / 2, y: y + h / 2)
        case .circle(let x, let y, _): CGPoint(x: x, y: y)
        case .line, .label: nil
        }
    }
}
