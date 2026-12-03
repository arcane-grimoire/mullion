import Mullion
import SwiftUI

/// Draws an open panel with native views.
public struct PanelView: View {
    var panel: Panel

    public init(panel: Panel) { self.panel = panel }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let error = panel.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .padding(8)
            }
            if let root = panel.root { NodeView(node: root, panel: panel) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct NodeView: View {
    var node: Node
    var panel: Panel

    var body: some View {
        content
            .frame(width: node.width.map { CGFloat($0) }, height: node.height.map { CGFloat($0) })
            .padding(CGFloat(node.padding ?? 0))
            .modifier(Tint(paint: node.color))
    }

    @ViewBuilder private var content: some View {
        switch node.content {
        case .column(let stack):
            VStack(alignment: stack.align.horizontal, spacing: stack.spacing.map { CGFloat($0) }) { children(stack) }
        case .row(let stack):
            HStack(alignment: stack.align.vertical, spacing: stack.spacing.map { CGFloat($0) }) { children(stack) }
        case .list(let stack):
            ScrollView {
                LazyVStack(alignment: stack.align.horizontal, spacing: stack.spacing.map { CGFloat($0) }) { children(stack) }
            }
        case .text(let text, let style):
            Text(text).font(style.font)
        case .button(let title, let disabled, let prominent):
            Group {
                if prominent {
                    Button(title) { panel.click(node.id) }.buttonStyle(.borderedProminent)
                } else {
                    Button(title) { panel.click(node.id) }
                }
            }
            .disabled(disabled)
        case .textField(let value, let placeholder):
            FieldView(id: node.id, value: value, placeholder: placeholder,
                      follows: node.events.contains("onChange"), panel: panel)
        case .symbol(let name, let label):
            Image(systemName: name).accessibilityLabel(label ?? name)
        case .divider: Divider()
        case .spacer: Spacer(minLength: 0)
        case .drawing(let drawing):
            DrawingView(id: node.id, drawing: drawing, panel: panel)
        }
    }

    private func children(_ stack: Node.Stack) -> some View {
        ForEach(stack.children) { NodeView(node: $0, panel: panel) }
    }
}

/// A text field keeps its own text, so a redraw doesn't disturb the cursor. It takes the script's value when that
/// changes; with an `onChange`, the script has the last word, so also whenever a redraw leaves the two different.
private struct FieldView: View {
    var id: String
    var value: String
    var placeholder: String
    var follows: Bool
    var panel: Panel
    @State private var text: String

    init(id: String, value: String, placeholder: String, follows: Bool, panel: Panel) {
        (self.id, self.value, self.placeholder, self.follows, self.panel) = (id, value, placeholder, follows, panel)
        _text = State(initialValue: value)
    }

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.roundedBorder)
            .onChange(of: text) { if text != value { panel.change(id, to: text) } }
            .onChange(of: value) { if text != value { text = value } }
            .onChange(of: panel.revision) { if follows && text != value { text = value } }
            .onSubmit { panel.submit(id, value: text) }
    }
}

private struct Tint: ViewModifier {
    var paint: Paint?

    func body(content: Content) -> some View {
        if let paint { content.foregroundStyle(paint.color) } else { content }
    }
}

extension Mullion.Alignment {
    var horizontal: HorizontalAlignment {
        switch self { case .start: .leading; case .center: .center; case .end: .trailing }
    }
    var vertical: VerticalAlignment {
        switch self { case .start: .top; case .center: .center; case .end: .bottom }
    }
}

extension TextStyle {
    var font: Font {
        switch self { case .title: .title2.bold(); case .headline: .headline; case .body: .body; case .caption: .caption }
    }
}

extension Paint {
    var color: Color {
        switch self {
        case .role(let role):
            switch role {
            case .primary: .primary
            case .secondary: .secondary
            case .accent: .accentColor
            case .success: .green
            case .warning: .orange
            case .danger: .red
            case .background: Color(nsColor: .windowBackgroundColor)
            }
        case .rgba(let r, let g, let b, let a): Color(.sRGB, red: r, green: g, blue: b, opacity: a)
        }
    }
}
