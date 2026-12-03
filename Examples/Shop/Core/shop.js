// @ts-check
/// <reference path="../../../Sources/Mullion/Resources/mullion.d.ts" />

const shelves = [
  { id: "weapons", name: "Weapons", x: 10 },
  { id: "supplies", name: "Supplies", x: 150 },
];

mullion.panel("shop", {
  title: "Shop",
  // Screen-only: forgotten when the panel closes, and never part of undo.
  state: () => ({ shelf: "weapons", search: "", basket: /** @type {string[]} */ ([]) }),

  render(state) {
    const shop = host.shop();
    const find = (id) => shop.items.find((item) => item.id === id);
    const cost = state.basket.reduce((sum, id) => sum + find(id).price, 0);
    const shown = shop.items.filter((item) =>
      item.shelf === state.shelf && item.name.toLowerCase().includes(state.search.toLowerCase()));

    return ui.column([
      ui.row([
        ui.text("Shop", { style: "title" }),
        ui.spacer(),
        ui.text(`${shop.gold} gold`, { style: "headline", color: "accent" }),
      ]),
      ui.drawing({
        key: "shelves",
        width: 280,
        height: 54,
        label: "Shelves",
        shapes: shelves.flatMap((shelf) => [
          ui.rect({ id: shelf.id, label: shelf.name, x: shelf.x, y: 4, width: 120, height: 44, radius: 8,
                    fill: state.shelf === shelf.id ? "#7a5c3a" : "#7a5c3a40", stroke: "#7a5c3a", lineWidth: 2 }),
          ui.label({ x: shelf.x + 60, y: 26, text: shelf.name,
                     fill: state.shelf === shelf.id ? "#ffffff" : "primary" }),
        ]),
        onClick: ({ shape }) => { if (shape) state.shelf = shape; },
      }),
      ui.textField({ key: "search", value: state.search, placeholder: "Search this shelf",
                     onChange: (value) => { state.search = value; } }),
      ui.list(shown.map((item) =>
        ui.row([
          ui.text(item.name),
          ui.spacer(),
          ui.text(`${item.price} gold`, { color: "secondary" }),
          ui.button("Add", { onClick: () => { state.basket.push(item.id); } }),
        ], { key: item.id, align: "center" })
      ), { key: "items", spacing: 6, height: 150 }),
      shown.length === 0 && ui.text("Nothing matches.", { color: "secondary" }),
      ui.divider(),
      ui.text(state.basket.length ? `Basket: ${state.basket.map((id) => find(id).name).join(", ")}` : "Basket is empty"),
      cost > shop.gold && ui.text("Not enough gold.", { color: "danger" }),
      ui.row([
        ui.button("Empty", { disabled: !state.basket.length, onClick: () => { state.basket = []; } }),
        ui.spacer(),
        ui.button(`Buy for ${cost}`, {
          prominent: true,
          disabled: !state.basket.length || cost > shop.gold,
          onClick: () => { host.buy(state.basket); state.basket = []; },
        }),
      ]),
      ui.text(`Owned: ${shop.owned.map((id) => find(id).name).join(", ") || "nothing"}`, { style: "caption" }),
    ], { padding: 14, spacing: 10 });
  },
});
