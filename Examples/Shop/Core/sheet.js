// @ts-check
/// <reference path="../../../Sources/Mullion/Resources/mullion.d.ts" />

// A character sheet made from Mullion's pieces. Counters and pips aren't pieces: they're built here from smaller ones.
// Its own scope, so its names don't meet the shop's.
(() => {
  /** @param {string} label @param {number} value @param {number} max @param {(value: number) => void} set */
  const counter = (label, value, max, set) => ui.column([
    ui.text(label),
    ui.row([
      ui.button("−", { disabled: value <= 0, onClick: () => set(value - 1) }),
      ui.text(`${value}/${max}`),
      ui.button("+", { disabled: value >= max, onClick: () => set(value + 1) }),
    ], { align: "center", spacing: 4 }),
  ], { key: label, spacing: 4 });

  /** A circle for each point; clicking the last filled one empties it.
   * @param {string} label @param {number} value @param {number} max @param {(value: number) => void} set */
  const pips = (label, value, max, set) => ui.row([
    ui.text(label),
    ui.spacer(),
    ui.drawing({
      width: max * 22, height: 20, label: `${label}: ${value} of ${max}`,
      shapes: Array.from({ length: max }, (_, i) => ui.circle({
        id: String(i + 1), label: `${label} ${i + 1}`, x: 11 + i * 22, y: 10, radius: 8,
        fill: i < value ? "accent" : "#00000000", stroke: "accent", lineWidth: 2,
      })),
      onClick: ({ shape }) => { if (shape) set(Number(shape) === value ? value - 1 : Number(shape)); },
    }),
  ], { key: label, align: "center" });

  mullion.panel("sheet", {
    title: "Sheet",
    state: () => ({ tab: "stats", name: "Krag", level: /** @type {number | null} */ (1), life: 6, clues: 2, luck: 2,
                    poisoned: false, notes: "" }),
    render: (s) => ui.column([
      ui.textField({ key: "name", value: s.name, placeholder: "Name", onChange: (v) => { s.name = v; } }),
      ui.tabs([
        ui.tab("stats", "Stats", [
          ui.group("Level", [
            ui.numberField({ value: s.level, placeholder: "Level", onChange: (v) => { s.level = v; } }),
            ui.text(s.level === null ? "No level" : `Level is ${s.level}`, { style: "caption" }),
          ]),
          pips("Luck", s.luck, 5, (v) => { s.luck = v; }),
          ui.checkbox("Poisoned", { value: s.poisoned, onChange: (v) => { s.poisoned = v; } }),
          s.poisoned && ui.text("Lose 1 Life each turn.", { color: "danger" }),
          ui.grid([
            counter("Life", s.life, 9, (v) => { s.life = v; }),
            counter("Clues", s.clues, 3, (v) => { s.clues = v; }),
          ], { columns: 2, spacing: 12 }),
        ], { spacing: 10 }),
        ui.tab("notes", "Notes", [
          ui.textArea({ value: s.notes, height: 120, onChange: (v) => { s.notes = v; } }),
          ui.text(`${s.notes.length} characters`, { style: "caption" }),
        ]),
      ], { selected: s.tab, onSelect: (name) => { s.tab = name; }, spacing: 10 }),
    ], { padding: 14, spacing: 10 }),
  });
})();
