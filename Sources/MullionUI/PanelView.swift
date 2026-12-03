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
        case .grid(let stack, let columns):
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: stack.spacing.map { CGFloat($0) },
                                                         alignment: .topLeading), count: columns),
                      alignment: stack.align.horizontal, spacing: stack.spacing.map { CGFloat($0) }) { children(stack) }
        case .group(let title, let stack):
            GroupBox(title) {
                VStack(alignment: stack.align.horizontal, spacing: stack.spacing.map { CGFloat($0) }) { children(stack) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
            }
        case .tabs(let stack, let selected):
            VStack(alignment: .leading, spacing: stack.spacing.map { CGFloat($0) }) {
                Picker("Tab", selection: Binding(get: { selected }, set: { panel.select(node.id, tab: $0) })) {
                    ForEach(stack.children) { tab in
                        if case .tab(let name, let title, _) = tab.content { Text(title).tag(name) }
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                ForEach(stack.children.filter { if case .tab(selected, _, _) = $0.content { true } else { false } }) {
                    NodeView(node: $0, panel: panel)
                }
            }
        case .tab(_, _, let stack):
            VStack(alignment: stack.align.horizontal, spacing: stack.spacing.map { CGFloat($0) }) { children(stack) }
        case .checkbox(let label, let on):
            Toggle(label, isOn: Binding(get: { on }, set: { panel.change(node.id, to: $0) }))
                .toggleStyle(.checkbox)
                .disabled(!node.events.contains("onChange"))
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
            FieldView(kind: .line(placeholder), shown: value, rules: .text(value), follows: follows,
                      revision: panel.revision, send: { panel.change(node.id, to: $0) },
                      submit: { panel.submit(node.id, value: $0) })
        case .numberField(let value, let placeholder):
            FieldView(kind: .line(placeholder), shown: NumberText.format(value), rules: .number(value), follows: follows,
                      revision: panel.revision, send: { panel.change(node.id, to: NumberText.parse($0)) })
        case .textArea(let value):
            FieldView(kind: .area, shown: value, rules: .text(value), follows: follows,
                      revision: panel.revision, send: { panel.change(node.id, to: $0) })
        case .symbol(let name, let label):
            Image(systemName: name).accessibilityLabel(label ?? name)
        case .divider: Divider()
        case .spacer: Spacer(minLength: 0)
        case .drawing(let drawing):
            DrawingView(id: node.id, drawing: drawing, panel: panel)
        }
    }

    private var follows: Bool { node.events.contains("onChange") }

    private func children(_ stack: Node.Stack) -> some View {
        ForEach(stack.children) { NodeView(node: $0, panel: panel) }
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
