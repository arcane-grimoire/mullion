// Types for Mullion scripts. Put `// @ts-check` at the top of a script and `/// <reference path="mullion.d.ts" />`.
// A test keeps everything a script is given declared here.

/** A colour by what it's for, which follows light and dark, or "#rrggbb" / "#rrggbbaa". */
type Paint = "primary" | "secondary" | "accent" | "success" | "warning" | "danger" | "background" | `#${string}`;
type TextStyle = "title" | "headline" | "body" | "caption";

/** What every piece takes. */
interface Common {
  /** Tells pieces apart when a list changes. Without one, a piece is known by its place. */
  key?: string | number;
  padding?: number;
  width?: number;
  height?: number;
  color?: Paint;
}
interface Stack extends Common { spacing?: number; align?: "start" | "center" | "end"; }
interface Piece extends Common { type: string; }
/** A piece, or nothing: false and null leave a gap that keeps the places of the pieces after it. */
type Child = Piece | Child[] | false | null | undefined;

interface Shape {
  type: string;
  /** A shape with an id can be clicked. */
  id?: string;
  /** What VoiceOver calls a shape with an id. */
  label?: string;
  fill?: Paint;
  stroke?: Paint;
  lineWidth?: number;
}

declare const ui: {
  column(children: Child[], props?: Stack): Piece;
  row(children: Child[], props?: Stack): Piece;
  /** A column that scrolls. */
  list(children: Child[], props?: Stack): Piece;
  /** Pieces in equal columns, filled row by row. */
  grid(children: Child[], props?: Stack & { columns?: number }): Piece;
  /** A titled box. */
  group(title: string, children: Child[], props?: Stack): Piece;
  /** Shows one of its tabs. Keep which in the panel's state: `selected`, changed by `onSelect`. */
  tabs(tabs: Child[], props?: Stack & { selected?: string; onSelect?: (name: string) => void }): Piece;
  tab(name: string, title: string, children: Child[], props?: Stack): Piece;
  checkbox(label: string, props: Common & { value: boolean; onChange?: (value: boolean) => void }): Piece;
  /** Only numbers can be typed. `onChange` gets null once it's left empty. */
  numberField(props: Common & { value: number | null; placeholder?: string; onChange?: (value: number | null) => void }): Piece;
  /** Text of several lines. */
  textArea(props: Common & { value: string; onChange?: (value: string) => void }): Piece;
  text(text: string | number, props?: Common & { style?: TextStyle }): Piece;
  button(title: string, props?: Common & { disabled?: boolean; prominent?: boolean; onClick?: () => void }): Piece;
  textField(props: Common & { value: string; placeholder?: string; onChange?: (value: string) => void;
                              onSubmit?: (value: string) => void }): Piece;
  /** An SF Symbol. */
  symbol(name: string, props?: Common & { label?: string }): Piece;
  divider(props?: Common): Piece;
  spacer(props?: Common): Piece;
  /** Shapes drawn in order, in points from the top-left. */
  drawing(props: Common & { width: number; height: number; label: string; shapes: Shape[];
                            onClick?: (at: { x: number; y: number; shape: string | null }) => void }): Piece;
  rect(props: Omit<Shape, "type"> & { x: number; y: number; width: number; height: number; radius?: number }): Shape;
  circle(props: Omit<Shape, "type"> & { x: number; y: number; radius: number }): Shape;
  line(props: Omit<Shape, "type"> & { x: number; y: number; x2: number; y2: number }): Shape;
  /** Text centred on x, y. */
  label(props: Omit<Shape, "type" | "label"> & { x: number; y: number; text: string }): Shape;
};

declare const mullion: {
  panel<State extends object>(name: string, definition: {
    title?: string;
    /** A panel's screen-only values, made when it opens and forgotten when it closes. */
    state?: () => State;
    /** Describes the panel. Mullion calls it again after any handler, and when the app's own values change. */
    render: (state: State) => Piece;
  }): void;
};

/** The functions the app offers. Declare yours beside your script. */
declare const host: Record<string, (...args: any[]) => any>;
