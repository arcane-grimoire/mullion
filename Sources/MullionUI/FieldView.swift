import Mullion
import SwiftUI

/// What a field may hold, and when its text and the script's value say the same.
struct FieldRules {
    var allows: (String) -> Bool
    var matches: (String) -> Bool
    /// Still being typed: not sent, and not overwritten while the field has the keyboard.
    var isUnfinished: (String) -> Bool

    static func text(_ value: String) -> FieldRules {
        FieldRules(allows: { _ in true }, matches: { $0 == value }, isUnfinished: { _ in false })
    }

    static func number(_ value: Double?) -> FieldRules {
        FieldRules(allows: NumberText.allows, matches: { NumberText.parse($0) == value && NumberText.allows($0) },
                   isUnfinished: NumberText.isUnfinished)
    }
}

/// Every field keeps its own text, so a redraw doesn't disturb the cursor. It takes the script's value when that
/// changes; with an `onChange`, the script has the last word, so also whenever a redraw leaves the two different.
struct FieldView: View {
    enum Kind { case line(String), area }

    var kind: Kind
    /// The script's value, as text.
    var shown: String
    var rules: FieldRules
    var follows: Bool
    var revision: Int
    var send: (String) -> Void
    var submit: (String) -> Void = { _ in }
    @State private var text: String
    @FocusState private var focused: Bool

    init(kind: Kind, shown: String, rules: FieldRules, follows: Bool, revision: Int, send: @escaping (String) -> Void,
         submit: @escaping (String) -> Void = { _ in }) {
        (self.kind, self.shown, self.rules, self.follows, self.revision) = (kind, shown, rules, follows, revision)
        (self.send, self.submit) = (send, submit)
        _text = State(initialValue: shown)
    }

    var body: some View {
        field
            .focused($focused)
            .onChange(of: text) { old, new in
                guard rules.allows(new) else { text = old; return }
                if !rules.matches(new) && !rules.isUnfinished(new) { send(new) }
            }
            .onChange(of: shown) { if !rules.matches(text) { text = shown } }
            .onChange(of: revision) {
                if follows && !rules.matches(text) && !(focused && rules.isUnfinished(text)) { text = shown }
            }
            .onChange(of: focused) {
                guard !focused, rules.isUnfinished(text) else { return }
                // Left empty is a value of its own; "-" or "." is nothing, so the script's value comes back.
                if text.isEmpty && !rules.matches(text) { send(text) } else { text = shown }
            }
            .onSubmit { submit(text) }
    }

    @ViewBuilder private var field: some View {
        switch kind {
        case .line(let placeholder):
            TextField(placeholder, text: $text).textFieldStyle(.roundedBorder)
        case .area:
            TextEditor(text: $text)
                .font(.body)
                .frame(minHeight: 60)
                .border(.separator)
        }
    }
}
