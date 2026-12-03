// What a script sees: `mullion.panel` to say what a panel is, `ui` to describe it, and `host` for the functions the
// app offers. Everything here is declared in mullion.d.ts.
(function (global) {
  "use strict";
  var definitions = Object.create(null);
  var open = Object.create(null);
  var nextID = 0;
  var maxDepth = 64;
  var maxPieces = 5000;

  function piece(type, props, extra) {
    var out = {}, k;
    for (k in props || {}) out[k] = props[k];
    for (k in extra || {}) out[k] = extra[k];
    out.type = type;
    return out;
  }
  function container(type) {
    return function (children, props) { return piece(type, props, { children: children || [] }); };
  }
  function shape(type) {
    return function (props) { return piece(type, props); };
  }

  global.ui = Object.freeze({
    column: container("column"),
    row: container("row"),
    list: container("list"),
    grid: container("grid"),
    group: function (title, children, props) { return piece("group", props, { title: String(title), children: children || [] }); },
    tabs: container("tabs"),
    tab: function (name, title, children, props) {
      return piece("tab", props, { name: String(name), key: String(name), title: String(title), children: children || [] });
    },
    checkbox: function (label, props) { return piece("checkbox", props, { label: String(label) }); },
    numberField: function (props) { return piece("numberField", props); },
    textArea: function (props) { return piece("textArea", props); },
    text: function (text, props) { return piece("text", props, { text: String(text) }); },
    button: function (title, props) { return piece("button", props, { title: String(title) }); },
    textField: function (props) { return piece("textField", props); },
    symbol: function (name, props) { return piece("symbol", props, { name: String(name) }); },
    divider: function (props) { return piece("divider", props); },
    spacer: function (props) { return piece("spacer", props); },
    drawing: function (props) { return piece("drawing", props); },
    rect: shape("rect"),
    circle: shape("circle"),
    line: shape("line"),
    label: shape("label")
  });

  // Turns what render returned into plain data, keeping its functions aside under each piece's id. A piece's id is
  // its `key`, or its place among its siblings; an empty place (false, null) still counts, so a piece that comes and
  // goes doesn't move the ones after it.
  function plain(tree) {
    var handlers = Object.create(null);
    var count = 0;
    function list(items, path, depth) {
      if (depth > maxDepth) throw new Error("The interface is nested more than " + maxDepth + " deep");
      var out = [], keys = Object.create(null);
      items.forEach(function (item, index) {
        if (item === null || item === undefined || item === false) return;
        if (Array.isArray(item)) {
          out.push.apply(out, list(item, path + "/" + index, depth + 1));
          return;
        }
        out.push(one(item, path, index, keys, depth));
      });
      return out;
    }
    function one(item, path, index, keys, depth) {
      if (typeof item !== "object" || typeof item.type !== "string") {
        throw new Error("Expected a piece made with ui.*, not " + String(item));
      }
      if (++count > maxPieces) throw new Error("The interface has more than " + maxPieces + " pieces");
      var segment;
      if (item.key !== undefined && item.key !== null) {
        segment = "=" + encodeURIComponent(String(item.key));
        if (keys[segment]) throw new Error("Two pieces side by side have the key \"" + item.key + "\"");
        keys[segment] = true;
      } else {
        segment = item.type + ":" + index;
      }
      var id = path + "/" + segment;
      var out = { id: id, events: [] };
      Object.keys(item).forEach(function (name) {
        if (name === "children") out.children = list(item.children, id, depth + 1);
        else if (typeof item[name] === "function") { handlers[id + " " + name] = item[name]; out.events.push(name); }
        else if (name !== "id") out[name] = item[name];
      });
      return out;
    }
    var roots = list([tree], "", 0);
    if (roots.length !== 1) throw new Error("render must return one piece");
    return { root: roots[0], handlers: handlers };
  }

  global.mullion = Object.freeze({
    panel: function (name, definition) {
      if (!definition || typeof definition.render !== "function") {
        throw new Error("mullion.panel(\"" + name + "\") needs a render function");
      }
      definitions[name] = definition;
    }
  });
  global.host = {};

  return {
    names: function () { return JSON.stringify(Object.keys(definitions)); },
    open: function (name) {
      var definition = definitions[name];
      if (!definition) throw new Error("There is no panel called \"" + name + "\"");
      var id = String(++nextID);
      open[id] = {
        definition: definition,
        state: definition.state ? definition.state() : {},
        handlers: Object.create(null)
      };
      return JSON.stringify({ id: id, title: String(definition.title || name) });
    },
    render: function (id) {
      var panel = open[id];
      var made = plain(panel.definition.render(panel.state));
      var json = JSON.stringify(made.root);
      panel.handlers = made.handlers;
      return json;
    },
    event: function (id, pieceID, name, payload) {
      var handler = open[id] && open[id].handlers[pieceID + " " + name];
      if (!handler) return false;
      if (payload === null) handler(); else handler(JSON.parse(payload));
      return true;
    },
    close: function (id) { delete open[id]; },
    offer: function (name, call) {
      global.host[name] = function () {
        var result = call(name, JSON.stringify(Array.prototype.slice.call(arguments)));
        return result === undefined ? undefined : JSON.parse(result);
      };
    }
  };
})(this)
