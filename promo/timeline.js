// Single source of truth for picture and sound. index.html animates from this
// object, audio.py reads it via `bun timeline.js`, check_holds.js lints captions.
//
// Every claim on screen comes from README.md. Tile geometry is a port of
// Layouts.tree in Sources/NookKit/Layout.swift (grid, columns, rows, side,
// ultrawide side), so the windows land where Nook would put them.
(function () {
  const duration = 30.0;

  const S = {
    A: [0.0, 2.9], // title, screen arrives, first window
    B: [2.9, 9.0], // the rule: 2, 3, 4 windows
    C: [9.0, 12.0], // close one, the rest fill
    D: [12.0, 16.0], // layouts, ultrawide
    E: [16.0, 19.6], // stacks, tabs or split
    F: [19.6, 22.6], // drag an edge
    G: [22.6, 25.6], // no peek
    H: [25.6, 30.0], // match cut into the icon, end card
  };

  const cap = {
    A: { text: ["Open a window."], t0: 0.15, t1: 2.3 },
    B: { text: ["Each new window", "takes half of the", "newest space."], t0: 3.0, t1: 8.75 },
    C: { text: ["Close one.", "The rest fill the space."], t0: 8.95, t1: 11.95 },
    D: { text: ["Grid, Columns,", "Rows, Side."], t0: 12.0, t1: 15.9 },
    Daux: { text: ["Ultrawide and vertical screens", "get their own."], t0: 12.5, t1: 15.9, aux: true },
    E: { text: ["More windows", "than tiles?", "They stack."], t0: 16.0, t1: 19.5 },
    Eaux: { text: ["⌃⌥T: tabs or split"], t0: 17.5, t1: 19.5, aux: true },
    F: { text: ["Drag an edge.", "The neighbours follow."], t0: 19.6, t1: 22.5 },
    Faux: { text: ["Sizes stay when windows", "open and close."], t0: 20.0, t1: 22.5, aux: true },
    G: { text: ["No peek."], t0: 22.6, t1: 25.5 },
    Gaux: { text: ["Dims and blurs everything", "except the window you're in."], t0: 22.9, t1: 25.5, aux: true },
    H: { text: ["nook"], t0: 27.0, t1: 30.0 },
    H2: { text: ["Automatic tiling for macOS."], t0: 27.3, t1: 30.0 },
    H3: { text: ["macOS 15 or later"], t0: 27.7, t1: 30.0, aux: true },
    H4: { text: ["github.com/mithunreddyy/nook"], t0: 27.9, t1: 30.0, aux: true },
  };

  // Windows (other people's apps, drawn as plain shapes; only their positions matter).
  const wins = {
    1: { kind: "editor", title: "Editor" },
    2: { kind: "browser", title: "Browser" },
    3: { kind: "terminal", title: "Terminal" },
    4: { kind: "notes", title: "Notes" },
    5: { kind: "mail", title: "Mail" },
    6: { kind: "terminal2", title: "Logs" },
  };

  // Screen shapes, in video pixels. "icon" is the glyph inside the app icon at the end.
  const ICON = { x: 850, y: 236, size: 220 };
  const k = ICON.size / 1024;
  const screens = {
    standard: { x: 780, y: 221, w: 1020, h: 638, menu: 24, pad: 7, gap: 7, r: 16 },
    ultrawide: { x: 740, y: 304, w: 1100, h: 472, menu: 24, pad: 7, gap: 7, r: 16 },
    icon: { x: ICON.x + 240 * k, y: ICON.y + 256 * k, w: 544 * k, h: 512 * k, menu: 0, pad: 0, gap: 33 * k, r: 0 },
  };

  // Layout states. slots: each entry is a window id or a stack [ids...], top of stack last.
  // main: share of the first split, or "drag" (follows the cursor live).
  const states = [
    { t: 0, slots: [], layout: "grid", screen: "standard", main: 0.5 },
    { t: 2.9, slots: [1], layout: "grid", screen: "standard", main: 0.5 },
    { t: 4.0, slots: [1, 2], layout: "grid", screen: "standard", main: 0.5 },
    { t: 5.3, slots: [1, 2, 3], layout: "grid", screen: "standard", main: 0.5 },
    { t: 6.6, slots: [1, 2, 3, 4], layout: "grid", screen: "standard", main: 0.5 },
    { t: 9.65, slots: [1, 3, 4], layout: "grid", screen: "standard", main: 0.5 },
    { t: 10.9, slots: [1, 3, 4, 5], layout: "grid", screen: "standard", main: 0.5 },
    { t: 12.6, slots: [1, 3, 4, 5], layout: "columns", screen: "standard", main: 0.5 },
    { t: 13.3, slots: [1, 3, 4, 5], layout: "rows", screen: "standard", main: 0.5 },
    { t: 14.0, slots: [1, 3, 4, 5], layout: "side", screen: "standard", main: 0.5 },
    { t: 14.8, slots: [1, 3, 4, 5], layout: "side", screen: "ultrawide", main: 0.5, dur: 0.85 },
    { t: 15.75, slots: [1, 3, 4, 5], layout: "grid", screen: "standard", main: 0.5, dur: 0.8 },
    { t: 16.9, slots: [[1, 6], 3, 4, 5], layout: "grid", screen: "standard", main: 0.5, stack: "tabs" },
    { t: 18.2, slots: [[1, 6], 3, 4, 5], layout: "grid", screen: "standard", main: 0.5, stack: "split" },
    { t: 20.3, slots: [[1, 6], 3, 4, 5], layout: "grid", screen: "standard", main: "drag", stack: "split", dur: 0.001 },
    { t: 25.85, slots: [6, 3, 4], layout: "grid", screen: "standard", main: 0.5 },
    { t: 26.2, slots: [6, 3, 4], layout: "grid", screen: "icon", main: 0.5, dur: 0.85 },
  ];

  // Opening windows grow out of the fold drawn just before them (fractions of the work area).
  const opens = [
    { id: 1, t: 2.9 },
    { id: 2, t: 4.0, fold: [0.5, 0, 0.5, 1] },
    { id: 3, t: 5.3, fold: [0.5, 0.5, 1, 0.5] },
    { id: 4, t: 6.6, fold: [0, 0.5, 0.5, 0.5] },
    { id: 5, t: 10.9, fold: [0, 0.5, 0.5, 0.5] },
    { id: 6, t: 16.9 },
  ];
  const closes = [
    { id: 2, t: 9.4 },
    { id: 1, t: 25.6 },
    { id: 5, t: 25.6 },
  ];
  // Active window (bordered, coloured traffic lights).
  const active = [
    [0, null], [2.9, 1], [4.0, 2], [5.3, 3], [6.6, 4], [9.4, 3], [10.9, 5], [16.9, 6], [19.6, 3], [25.6, null],
  ];
  // Edge drag: cursor grabs the centre line and moves main 0.5 -> 0.62.
  const drag = { show: 19.9, press: 20.25, t0: 20.3, t1: 21.5, release: 21.6, hide: 22.2, from: 0.5, to: 0.62 };
  const noPeek = { t0: 23.1, t1: 25.3, active: 3 };
  const at = { screenIn: 2.1, morph: 26.2, iconBg: 26.8, iconPng: 27.3 };

  // Sound cues: s = voice, t = seconds, g = gain, p = pitch.
  const cues = [];
  const cue = (t, s, g = 1, p = 1) => cues.push({ t: +t.toFixed(3), s, g, p });
  cue(0.15, "soft", 0.5);
  cue(1.95, "whoosh", 0.8, 0.7);
  cue(2.55, "thump", 0.55);
  opens.forEach((o, i) => {
    if (o.fold) cue(o.t - 0.32, "line", 0.9, 1 + i * 0.08);
    cue(o.t - 0.04, "whoosh", 0.5, 0.9);
    cue(o.t + 0.02, "pop", 0.85, [1, 1, 1.12, 1.26, 1.41, 1.12, 0.94][o.id] || 1);
  });
  closes.forEach((c) => cue(c.t, "thunk", 0.55));
  cue(9.62, "whoosh", 0.45, 0.8);
  [12.6, 13.3, 14.0].forEach((t, i) => { cue(t, "glass", 0.7, 1 + i * 0.12); cue(t, "whoosh", 0.35, 1.1); });
  cue(14.78, "whoosh", 0.8, 0.6);
  cue(15.73, "whoosh", 0.6, 0.75);
  cue(16.9, "thunk", 0.5);
  cue(17.1, "line", 0.6, 1.3);
  cue(17.18, "line", 0.5, 1.5);
  cue(18.18, "key", 1.0);
  cue(18.22, "whoosh", 0.45, 1.0);
  cue(drag.press, "key", 1.0);
  cue(drag.t0, "roll", 0.8);
  cue(drag.release, "key", 0.8, 0.9);
  cue(noPeek.t0, "fall", 0.9);
  cue(noPeek.t1, "soft", 0.5, 1.2);
  cue(25.6, "thunk", 0.45);
  cue(26.15, "whoosh", 0.9, 0.55);
  cue(27.0, "chord", 1.0);
  cue(27.95, "ding", 0.55);
  Object.values(cap).forEach((c) => { if (!c.aux && c.t0 > 1) cue(c.t0, "tick", 0.35); });

  const TL = { duration, S, cap, wins, screens, ICON, states, opens, closes, active, drag, noPeek, at, cues };
  if (typeof module !== "undefined") {
    process.stdout.write(JSON.stringify(TL));
  } else {
    window.TL = TL;
  }
})();
