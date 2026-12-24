// Listy's page: a working copy of the panel, and the card drawer around it.
// Timings and easing are the app's own (DESIGN.md, "Motion").

const T = { summon: 200, dismiss: 140, rowIn: 240, sweep: 280, hold: 220, rowOut: 180, undo: 600, fade: 120 };
const OUT = "cubic-bezier(.25, 1, .5, 1)";
const IN_OUT = "cubic-bezier(.65, 0, .35, 1)";

const $ = (id) => document.getElementById(id);
const root = document.documentElement;
const reduceQuery = matchMedia("(prefers-reduced-motion: reduce)");
const reduced = () => reduceQuery.matches;
const touch = matchMedia("(hover: none)").matches;
const wait = (ms) => new Promise((done) => setTimeout(done, ms));
const clamp = (v, lo, hi) => Math.min(Math.max(v, lo), hi);

const el = (tag, props = {}, ...children) => {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children);
  return node;
};

// ---------------------------------------------------------------- Highlighter

/** A pen stroke in a w x h box: slightly tilted, uneven ends, different every time. */
function strokePath(w, h, scale = 1) {
  const j = (amount) => (Math.random() * 2 - 1) * amount * scale;
  const tilt = j(0.9);
  const tl = [j(2), tilt + j(0.6)], tr = [w + j(3), -tilt + j(0.6)];
  const br = [w + j(3), h - tilt + j(0.6)], bl = [j(2), h + tilt + j(0.6)];
  const e = 3 * scale;
  return `M${tl[0] + e} ${tl[1]} L${tr[0] - e} ${tr[1]} Q${tr[0] + e} ${(tr[1] + br[1]) / 2} ${br[0] - e} ${br[1]}` +
    ` L${bl[0] + e} ${bl[1]} Q${bl[0] - e} ${(tl[1] + bl[1]) / 2} ${tl[0] + e} ${tl[1]}Z`;
}

/** Sweep the highlighter behind the text of `host`, line by line. `trim` cuts the band to part of
 *  a large font's tall line box. Returns the strokes, which stay until removed. */
function sweep(host, { duration = T.sweep, trim = [0, 0], scale = 1, delay = 0 } = {}) {
  host.querySelectorAll(":scope > .ink").forEach((n) => n.remove());
  const base = host.getBoundingClientRect();
  const range = document.createRange();
  range.selectNodeContents(host);
  const lines = [];
  for (const r of range.getClientRects()) {
    const last = lines.at(-1);
    if (last && Math.abs(last.top - r.top) < r.height / 2) {
      last.left = Math.min(last.left, r.left);
      last.right = Math.max(last.right, r.right);
    } else if (r.width) lines.push({ left: r.left, right: r.right, top: r.top, height: r.height });
  }
  return lines.map((line, i) => {
    const w = line.right - line.left + 8 * scale;
    const h = line.height * (1 - trim[0] - trim[1]) + 4;
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("class", "ink");
    svg.setAttribute("aria-hidden", "true");
    svg.setAttribute("viewBox", `0 0 ${w} ${h}`);
    svg.setAttribute("preserveAspectRatio", "none");
    const pct = (v, of) => `${(v / of) * 100}%`;
    svg.style.left = pct(line.left - base.left - 4 * scale, base.width);
    svg.style.top = pct(line.top - base.top + line.height * trim[0] - 2, base.height);
    svg.style.width = pct(w, base.width);
    svg.style.height = pct(h, base.height);
    svg.innerHTML = `<path d="${strokePath(w, h, scale)}"/>`;
    host.prepend(svg);
    if (reduced()) svg.animate({ opacity: [0, 1] }, { duration: T.fade });
    else svg.animate({ clipPath: ["inset(-12px 101% -12px -12px)", "inset(-12px)"] },
      { duration, delay: delay + i * 40, easing: IN_OUT, fill: "backwards" });
    return svg;
  });
}

/** The highlighter wash on a note that came back. */
function wash(host) {
  for (const svg of sweep(host, { duration: 1 })) {
    svg.animate({ opacity: [0, 0.55, 0], offset: [0, 0.15, 1] }, { duration: reduced() ? T.fade * 3 : T.undo, easing: OUT })
      .finished.then(() => svg.remove(), () => {});
  }
}

// ---------------------------------------------------------------- Notebook

let nextID = 1;
const note = (text) => ({ id: nextID++, text });
const makeList = (name, accent, notes) => ({ id: nextID++, name, accent, notes: notes.map(note) });

const book = {
  lists: [
    makeList("Inbox", "", ["Reply to the landlord", "Check the Friday train times", "Renew the library card", "Idea: open the talk with the map"]),
    makeList("Home", "🏠", ["Fix the loose shelf", "Measure the window for blinds", "Descale the kettle"]),
    makeList("To read", "📚", ["Middlemarch, from chapter 12", "The article on paper sizes"]),
  ],
  active: 0,
  undo: [],
};
const activeList = () => book.lists[book.active];

// ---------------------------------------------------------------- Panel

const panel = $("panel"), field = $("capture"), ghost = $("ghost"), listEl = $("list"), listWrap = $("list-wrap");
const tabsEl = $("tabs"), emptyEl = $("empty"), undoBtn = $("undo"), live = $("live"), summonBtn = $("summon");
const say = (text) => { live.textContent = text; };

const ruler = document.createElement("canvas").getContext("2d");
function textWidth(text, input) {
  const style = getComputedStyle(input);
  ruler.font = `${style.fontWeight} ${style.fontSize} ${style.fontFamily}`;
  return ruler.measureText(text).width + text.length * (parseFloat(style.letterSpacing) || 0);
}

const ICONS = { check: "M3 8.5 6.5 12 13 4.5", edit: "M3 13l.7-3L10.8 2.9l2.3 2.3L6 12.3 3 13", del: "M4 4l8 8M12 4l-8 8" };
const glyph = (cls, label, path, run) => {
  const b = el("button", { type: "button", className: `glyph ${cls}`, ariaLabel: label, onclick: run });
  b.innerHTML = `<svg viewBox="0 0 16 16" aria-hidden="true"><path d="${path}"/></svg>`;
  return b;
};

function makeRow(n) {
  const row = el("li", { className: "row", tabIndex: -1 });
  row.dataset.id = n.id;
  const grip = el("span", { className: "grip" });
  grip.addEventListener("pointerdown", (e) => startDrag(e, row, n.id));
  row.append(grip, el("span", { className: "text", textContent: n.text }), el("span", { className: "acts" },
    glyph("ck", `Check off: ${n.text}`, ICONS.check, () => checkOff(row)),
    glyph("ed", `Edit: ${n.text}`, ICONS.edit, () => startEdit(row)),
    glyph("del", `Delete: ${n.text}`, ICONS.del, () => removeRow(row, false))));
  return row;
}

const rows = () => [...listEl.querySelectorAll(".row:not(.leaving)")];
const rowFor = (id) => listEl.querySelector(`.row[data-id="${id}"]`);

/** Panel width: the longest note or the draft, 420 to 840, the draft in steps of 48. */
function fitWidth() {
  const longest = Math.max(0, ...rows().map((r) => {
    const span = r.querySelector(".text");
    return span ? textWidth(activeList().notes.find((n) => n.id == r.dataset.id)?.text ?? "", span) : 0;
  })) + 158;
  let draft = textWidth(field.value, field) + 46;
  if (draft > 420) draft = 420 + Math.ceil((draft - 420) / 48) * 48;
  panel.style.setProperty("--panel-w", `${clamp(Math.max(longest, draft), 420, 840)}px`);
  ghost.style.transform = `translateX(${Math.min(textWidth(field.value, field), field.clientWidth - 6)}px)`;
}

function renderTabs() {
  tabsEl.replaceChildren(...book.lists.map((list, i) => {
    const on = i === book.active;
    const tab = el("button", { type: "button", role: "tab", ariaSelected: String(on), tabIndex: on ? 0 : -1, textContent: `${list.accent}\u2002${list.name}`.trim() });
    tab.onclick = () => activate(i);
    tab.ondblclick = () => rename(i);
    return tab;
  }));
  const name = activeList().name;
  field.placeholder = $("quick-field").placeholder = `Add to ${name}`;
  $("quick-caption").textContent = `Adds to ${`${activeList().accent} ${name}`.trim()} \u00a0 ⌃Tab to switch`;
}

function showEmpty(allClear) {
  const isEmpty = activeList().notes.length === 0;
  emptyEl.hidden = !isEmpty;
  emptyEl.classList.toggle("clear", isEmpty && allClear);
  if (isEmpty) emptyEl.textContent = allClear ? "All clear." : "Nothing here yet. Type above and press Return.";
}

function render() {
  renderTabs();
  listEl.replaceChildren(...activeList().notes.map(makeRow));
  showEmpty(false);
  fitWidth();
  renderMirror();
}

function activate(i, focusTab = false) {
  book.active = (i + book.lists.length) % book.lists.length;
  render();
  if (focusTab) tabsEl.children[book.active].focus();
}

function openIn(row) {
  const h = row.offsetHeight;
  if (reduced()) return row.animate({ opacity: [0, 1] }, { duration: T.fade });
  return row.animate([{ height: 0, minHeight: 0, opacity: 0, overflow: "clip", transform: "translateY(-10px)" },
    { height: `${h}px`, minHeight: 0, opacity: 1, overflow: "clip", transform: "none" }], { duration: T.rowIn, easing: OUT });
}

/** What Return does: the note lands on top of the active list. */
function addNote(text) {
  const n = note(text.trim());
  activeList().notes.unshift(n);
  const row = makeRow(n);
  listEl.prepend(row);
  listEl.scrollTop = 0;
  showEmpty(false);
  openIn(row);
  fitWidth();
  renderMirror(n.id);
  say(`Added: ${n.text}`);
}

function removeRow(row, checked) {
  if (row.classList.contains("leaving")) return;
  const list = activeList();
  const index = list.notes.findIndex((n) => n.id == row.dataset.id);
  if (index < 0) return;
  const [gone] = list.notes.splice(index, 1);
  book.undo.push({ note: gone, list, index });
  undoBtn.disabled = false;

  const hadFocus = row.contains(document.activeElement);
  row.classList.add("leaving");
  if (hadFocus) (rows()[Math.min(index, list.notes.length - 1)] ?? field).focus({ preventScroll: true });
  say(`${checked ? "Checked off" : "Deleted"}: ${gone.text}`);

  const h = row.offsetHeight;
  const done = reduced()
    ? row.animate({ opacity: [1, 0] }, { duration: T.fade, fill: "forwards" })
    : row.animate([{ height: `${h}px`, minHeight: 0, opacity: 1, overflow: "clip", transform: "none" },
      { opacity: 0, transform: "translateX(-12px)", offset: 0.6 },
      { height: 0, minHeight: 0, marginBottom: 0, opacity: 0, overflow: "clip", transform: "translateX(-12px)" }],
    { duration: T.rowOut + 60, easing: OUT, fill: "forwards" });
  done.finished.then(() => {
    row.remove();
    if (activeList() === list) { showEmpty(checked); fitWidth(); }
  }, () => {});
  renderMirror();
}

/** The app's one flourish: sweep, strike, hold, leave. */
async function checkOff(row) {
  if (row.classList.contains("checking") || row.classList.contains("leaving")) return;
  row.classList.add("checking");
  const text = row.querySelector(".text");
  const time = reduced() ? T.fade : T.sweep;
  sweep(text);
  await wait(time * 0.8);
  text.classList.add("struck");
  await wait(time * 0.2 + T.hold);
  if (row.isConnected) removeRow(row, true);
}

function undo() {
  const last = book.undo.pop();
  if (!last) return;
  undoBtn.disabled = book.undo.length === 0;
  last.list.notes.splice(Math.min(last.index, last.list.notes.length), 0, last.note);
  const home = book.lists.indexOf(last.list);
  if (home !== book.active) activate(home);
  else {
    const row = makeRow(last.note);
    const next = last.list.notes[last.list.notes.indexOf(last.note) + 1];
    listEl.insertBefore(row, next ? rowFor(next.id) : null);
    showEmpty(false);
    openIn(row);
    fitWidth();
    renderMirror();
  }
  const row = rowFor(last.note.id);
  row.scrollIntoView({ block: "nearest", behavior: "instant" });
  wash(row.querySelector(".text"));
  say(`Restored: ${last.note.text}`);
}

function startEdit(row) {
  const n = activeList().notes.find((x) => x.id == row.dataset.id);
  if (!n || row.classList.contains("editing")) return;
  const text = row.querySelector(".text");
  const input = el("input", { className: "edit", value: n.text, ariaLabel: "Edit note", maxLength: 300 });
  row.classList.add("editing");
  text.replaceWith(input);
  input.focus({ preventScroll: true });
  let open = true;
  const finish = (save, refocus) => {
    if (!open) return;
    open = false;
    const value = input.value.trim();
    if (save && value) n.text = value;
    const fresh = makeRow(n);
    row.replaceWith(fresh);
    if (refocus) fresh.focus({ preventScroll: true });
    fitWidth();
    renderMirror();
  };
  input.onblur = () => finish(true, false);
  input.onkeydown = (e) => {
    e.stopPropagation();
    if (e.isComposing) return;
    if (e.key === "Enter") { e.preventDefault(); finish(true, true); }
    if (e.key === "Escape") finish(false, true);
  };
}

function rename(i) {
  const list = book.lists[i];
  const input = el("input", { value: list.name, ariaLabel: "List name", maxLength: 40 });
  tabsEl.children[i].replaceWith(input);
  input.focus({ preventScroll: true });
  input.select();
  let open = true;
  const finish = (save) => {
    if (!open) return;
    open = false;
    if (save && input.value.trim()) list.name = input.value.trim();
    const refocus = document.activeElement === input;
    render();
    if (refocus) field.focus({ preventScroll: true });
  };
  input.onblur = () => finish(true);
  input.onkeydown = (e) => {
    e.stopPropagation();
    if (e.isComposing) return;
    if (e.key === "Enter") { e.preventDefault(); finish(true); }
    if (e.key === "Escape") finish(false);
  };
}

$("add-list").onclick = () => {
  if (book.lists.length >= 20) return;
  book.lists.push(makeList("New list", "", []));
  activate(book.lists.length - 1);
  rename(book.active);
  tabsEl.scrollLeft = tabsEl.scrollWidth;
};

// Reorder

function slideRows(change) {
  const before = new Map(rows().map((r) => [r, r.offsetTop]));
  change();
  if (reduced()) return;
  for (const [r, top] of before) {
    const delta = top - r.offsetTop;
    if (delta) r.animate({ transform: [`translateY(${delta}px)`, "none"] }, { duration: T.rowIn, easing: OUT });
  }
}

function moveNote(id, to) {
  const notes = activeList().notes;
  const from = notes.findIndex((n) => n.id == id);
  if (from < 0 || to < 0 || to >= notes.length || to === from) return;
  notes.splice(to, 0, ...notes.splice(from, 1));
  const row = rowFor(id);
  const keepFocus = row.contains(document.activeElement);
  slideRows(() => {
    const next = notes[to + 1];
    listEl.insertBefore(row, next ? rowFor(next.id) : null);
  });
  if (keepFocus) row.focus({ preventScroll: true });
  renderMirror();
  say(`Moved to position ${to + 1} of ${notes.length}`);
}

function startDrag(e, row, id) {
  if (e.button) return;
  e.preventDefault();
  const grip = e.currentTarget;
  grip.setPointerCapture(e.pointerId);
  const line = el("div", { className: "dropline", hidden: true });
  listWrap.append(line);
  let target = null, tab = null, dragging = false;

  const move = (ev) => {
    if (!dragging && Math.abs(ev.clientY - e.clientY) < 4) return;
    dragging = true;
    row.classList.add("lift");
    row.style.transform = `translateY(${ev.clientY - e.clientY}px)`;
    tabsEl.querySelector(".drop")?.classList.remove("drop");
    tab = [...tabsEl.children].findIndex((t) => {
      const r = t.getBoundingClientRect();
      return ev.clientX > r.left && ev.clientX < r.right && ev.clientY > r.top - 4 && ev.clientY < r.bottom + 4;
    });
    if (tab === book.active) tab = -1;
    line.hidden = tab >= 0;
    if (tab >= 0) { tabsEl.children[tab].classList.add("drop"); return; }
    const all = rows();
    const y = ev.clientY - listEl.getBoundingClientRect().top + listEl.scrollTop;
    target = all.findIndex((r) => y < r.offsetTop + r.offsetHeight / 2);
    if (target < 0) target = all.length;
    const at = target < all.length ? all[target].offsetTop : all.at(-1).offsetTop + all.at(-1).offsetHeight;
    line.style.top = `${at - listEl.scrollTop - 2}px`;
  };
  const end = (ev) => {
    grip.removeEventListener("pointermove", move);
    line.remove();
    row.classList.remove("lift");
    row.style.transform = "";
    tabsEl.querySelector(".drop")?.classList.remove("drop");
    if (!dragging || ev.type === "pointercancel") return;
    const notes = activeList().notes;
    const from = notes.findIndex((n) => n.id == id);
    if (tab >= 0) {
      const [n] = notes.splice(from, 1);
      book.lists[tab].notes.unshift(n);
      say(`Moved to ${book.lists[tab].name}`);
      render();
    } else if (target !== null) moveNote(id, target > from ? target - 1 : target);
  };
  grip.addEventListener("pointermove", move);
  grip.addEventListener("pointerup", end, { once: true });
  grip.addEventListener("pointercancel", end, { once: true });
}

// Summon and dismiss

let isOpen = true, returnTo = null, leaving = null;

function summon({ focus = true } = {}) {
  if (focus && document.activeElement !== document.body) returnTo = document.activeElement;
  if (!isOpen) {
    isOpen = true;
    leaving?.cancel();
    delete panel.dataset.closed;
    panel.animate(reduced() ? { opacity: [0, 1] }
      : { opacity: [0, 1], transform: ["translateY(-8px) scale(.97)", "none"] },
    { duration: reduced() ? T.fade : T.summon, easing: OUT });
  }
  syncOpen();
  // On touch, focusing would throw the keyboard over the panel before you have seen it.
  if (focus && !touch) {
    field.focus({ preventScroll: true });
    field.setSelectionRange(field.value.length, field.value.length);
  }
}

function dismiss() {
  if (!isOpen) return;
  isOpen = false;
  const hadFocus = panel.contains(document.activeElement);
  leaving = panel.animate(reduced() ? { opacity: [1, 0] }
    : { opacity: [1, 0], transform: ["none", "translateY(-4px)"] },
  { duration: reduced() ? T.fade : T.dismiss, easing: OUT, fill: "forwards" });
  leaving.finished.then(() => { panel.dataset.closed = ""; leaving.cancel(); }, () => {});
  syncOpen();
  // Keep your place: focus goes back to where it was.
  if (hadFocus) (returnTo?.isConnected && !panel.contains(returnTo) ? returnTo : summonBtn).focus({ preventScroll: true });
}

function syncOpen() {
  root.classList.toggle("panel-open", isOpen);
  summonBtn.setAttribute("aria-expanded", String(isOpen));
  $("summon-label").textContent = isOpen ? "Close the list" : "Open the list";
  $("summon-keys").innerHTML = isOpen ? "<kbd>Esc</kbd>" : "<kbd>⌥</kbd><kbd>L</kbd>";
  tray.setOpen(isOpen);
}

const toggle = () => (isOpen ? dismiss() : summon());

summonBtn.onclick = () => { stopTour(); returnTo = summonBtn; toggle(); };
undoBtn.onclick = () => { stopTour(); if (!isOpen) summon({ focus: false }); undo(); };
$("aside").addEventListener("change", (e) => { panel.dataset.look = e.target.value; });

document.querySelector(".hero").addEventListener("click", (e) => {
  if (!e.composedPath().some((n) => n === panel || n === $("aside") || n === summonBtn)) { stopTour(); dismiss(); }
});

document.addEventListener("keydown", (e) => {
  // ⌥L, which the page shows, or the app's default with every modifier.
  if (e.code === "KeyL" && e.altKey && e.ctrlKey === e.shiftKey && e.shiftKey === e.metaKey) {
    e.preventDefault();
    stopTour();
    if (cards[current] === scene.card) return scene.press();
    $("listy").scrollIntoView();
    toggle();
  }
});

field.addEventListener("input", fitWidth);
panel.addEventListener("keydown", (e) => {
  if (e.isComposing) return;
  const inField = e.target === field;
  const row = e.target.closest(".row");
  const onRow = row && e.target === row;
  const all = rows();
  const i = all.indexOf(row);
  const go = (target) => { e.preventDefault(); target?.focus({ preventScroll: true }); target?.scrollIntoView({ block: "nearest", behavior: "instant" }); };

  if (e.key === "Escape") { e.preventDefault(); return dismiss(); }
  if ((e.metaKey || e.ctrlKey) && !e.shiftKey && e.key.toLowerCase() === "z" && !(inField && field.value)) { e.preventDefault(); return undo(); }
  if (e.ctrlKey && e.key === "Tab") { e.preventDefault(); activate(book.active + (e.shiftKey ? -1 : 1)); return field.focus({ preventScroll: true }); }

  if (inField) {
    if (e.key === "Enter" && field.value.trim()) { const text = field.value; field.value = ""; addNote(text); }
    if (e.key === "ArrowDown") go(all[0]);
  } else if (e.target.role === "tab") {
    if (e.key === "ArrowRight") activate(book.active + 1, true);
    if (e.key === "ArrowLeft") activate(book.active - 1, true);
    if (e.key === "ArrowDown") go(all[0]);
  } else if (row) {
    if (e.key === "ArrowDown") { if (e.altKey) { e.preventDefault(); moveNote(row.dataset.id, i + 1); } else go(all[Math.min(i + 1, all.length - 1)]); }
    if (e.key === "ArrowUp") { if (e.altKey) { e.preventDefault(); moveNote(row.dataset.id, i - 1); } else go(i ? all[i - 1] : field); }
    if (!onRow) return;
    if (e.key === " ") { e.preventDefault(); checkOff(row); }
    else if (e.key === "Enter") { e.preventDefault(); startEdit(row); }
    else if (e.key === "Backspace" || e.key === "Delete") { e.preventDefault(); removeRow(row, false); }
    // Typing while a note is selected goes to the field.
    else if (e.key.length === 1 && !e.metaKey && !e.ctrlKey) field.focus({ preventScroll: true });
  }
});

// ---------------------------------------------------------------- The tray

/** Index cards behind the panel. They part where the panel stands, and riffle under the pointer. */
const tray = (() => {
  const box = $("tray");
  const names = ["Groceries", "Ideas", "Books", "Errands", "Work", "Packing", "Gifts", "Recipes", "Films", "Repairs", "Questions", "Trips", "Garden", "Letters", "Talks", "Someday"];
  const count = names.length;
  const cuts = [1, 3, 0, 4, 2];
  const leaves = names.map((name, i) => {
    const leaf = el("div", { className: "leaf" }, el("b", { textContent: name }));
    leaf.style.setProperty("--cut", cuts[i % 5]);
    leaf.style.setProperty("--leaf", `color-mix(in srgb, #FCF9F0, #DDD3BA ${Math.round((i / (count - 1)) * 100)}%)`);
    return leaf;
  });
  box.append(...[...leaves].reverse());

  let amp = 0, ampGoal = 0, at = 4.5, atGoal = 4.5, pointer = null, frame = 0, last = 0;
  // The projection is worked out here and handed over as one flat matrix from a 0,0 origin.
  // WebKit drew the tray wrong with CSS perspective, and flat layers need no depth sorting.
  const EYE = 1300, EYE_UP = 920, GAP = 74, HEIGHT = 300;
  let width = 0;
  function project(depth, degrees) {
    const a = (degrees * Math.PI) / 180, cos = Math.cos(a), sin = Math.sin(a);
    // A point (x, y) on the card: up = HEIGHT - y from its foot. Leaning back moves it away.
    // w = 1 + distance / EYE is the perspective divide, written as w = wy * y + w0.
    const wy = -sin / EYE, w0 = 1 + (depth + HEIGHT * sin) / EYE;
    const cx = width / 2, cy = HEIGHT - EYE_UP;
    // Screen x = cx + (x - cx) / w, screen y = cy + (EYE_UP - up * cos) / w.
    const m = [1, 0, 0, 0,
      cx * wy, cos + cy * wy, 0, wy,
      0, 0, 1, 0,
      cx * (w0 - 1), EYE_UP - HEIGHT * cos + cy * w0, 0, w0];
    // Divided through by w0: WebKit ignores a last element that is not 1.
    return `matrix3d(${m.map((v) => (v / w0).toFixed(7)).join()})`;
  }
  function draw() {
    leaves.forEach((leaf, i) => {
      const d = i - at;
      const lean = amp * Math.tanh(d * 1.4) * Math.exp(-Math.abs(d) / 3.2);
      leaf.style.transform = project(i * GAP, 9 + lean);
    });
  }
  new ResizeObserver(() => { width = leaves[0].offsetWidth; draw(); }).observe(box);
  function tick(now) {
    const k = 1 - Math.exp(-Math.min(now - last, 50) / 95);
    last = now;
    amp += (ampGoal - amp) * k;
    at += (atGoal - at) * k;
    draw();
    frame = Math.abs(ampGoal - amp) + Math.abs(atGoal - at) > 0.01 ? requestAnimationFrame(tick) : 0;
  }
  function aim() {
    const open = root.classList.contains("panel-open");
    const scrolled = clamp(scrollY / innerHeight, 0, 1);
    ampGoal = reduced() ? 0 : pointer !== null ? 34 : open ? 30 : 0;
    atGoal = pointer ?? 4.5 + scrolled * 10;
    if (scrolled > 0.02 && !reduced()) ampGoal = 32;
    if (reduced()) { amp = 0; at = 4.5; return draw(); }
    if (!frame) { last = performance.now(); frame = requestAnimationFrame(tick); }
  }
  const hero = document.querySelector(".hero");
  hero.addEventListener("pointermove", (e) => {
    if (e.pointerType !== "mouse") return;
    const r = box.getBoundingClientRect();
    const y = (e.clientY - r.top) / (r.height - 60);
    pointer = y < 0 || panel.contains(e.target) ? null : clamp((1 - y) * count, 0, count - 1);
    aim();
  });
  hero.addEventListener("pointerleave", () => { pointer = null; aim(); });
  addEventListener("scroll", () => { if (scrollY < innerHeight * 1.1) aim(); }, { passive: true });
  reduceQuery.addEventListener("change", aim);
  width = leaves[0].offsetWidth;
  draw();
  return { setOpen: aim };
})();

// ---------------------------------------------------------------- First visit: one run of the loop

let touring = false;
const stopTour = () => {
  if (!touring) return;
  touring = false;
  field.value = "";
  fitWidth();
};

async function tour() {
  if (reduced() || scrollY > 40 || location.hash.length > 1 || document.hidden) return syncOpen();
  touring = true;
  isOpen = false;
  panel.dataset.closed = "";
  syncOpen();
  const step = async (ms) => { await wait(ms); return touring; };
  if (!await step(900)) return;
  summon({ focus: false });
  if (!await step(650)) return;
  for (const ch of "Book the dentist") {
    field.value += ch;
    fitWidth();
    if (!await step(38 + Math.random() * 34)) return;
  }
  if (!await step(240)) return;
  addNote(field.value);
  field.value = "";
  fitWidth();
  if (!await step(800)) return;
  touring = false;
  const done = rows()[2];
  if (done) checkOff(done);
}
for (const type of ["pointerdown", "keydown", "focusin"]) panel.addEventListener(type, stopTour, { capture: true });

// ---------------------------------------------------------------- Add without opening

const mirror = $("mirror");
function renderMirror(freshID) {
  $("mirror-name").textContent = `${activeList().accent} ${activeList().name}`.trim();
  mirror.replaceChildren(...activeList().notes.slice(0, 4).map((n) => {
    const item = el("li", {}, el("span", { textContent: n.text }));
    item.dataset.id = n.id;
    return item;
  }));
  if (!activeList().notes.length) mirror.append(el("li", {}, el("span", { textContent: "Nothing here yet." })));
  const fresh = freshID && mirror.querySelector(`[data-id="${freshID}"]`);
  if (fresh) { openIn(fresh); wash(fresh.firstChild); }
}

const quick = $("quick"), quickField = $("quick-field");
let quickBusy = false;
quick.addEventListener("submit", async (e) => {
  e.preventDefault();
  const text = quickField.value;
  if (!text.trim() || quickBusy) return;
  quickBusy = true;
  stopTour();
  // The app sweeps what you typed, saves it, and closes. The page then brings the field back.
  if (!reduced()) {
    const copy = el("span", { className: "qtext", textContent: text });
    copy.style.maxWidth = `${quickField.clientWidth}px`;
    quick.prepend(copy);
    const [stroke] = sweep(copy, { duration: 200, trim: [0.14, 0.06] });
    copy.style.visibility = "visible";
    copy.style.color = "transparent";
    await wait(260);
    await quick.animate({ opacity: [1, 0], transform: ["none", "translateY(-4px)"] }, { duration: T.dismiss, easing: OUT, fill: "forwards" }).finished;
    stroke?.remove();
    copy.remove();
  }
  quickField.value = "";
  addNote(text);
  await wait(reduced() ? 0 : 420);
  quick.getAnimations().forEach((a) => a.cancel());
  if (!reduced()) quick.animate({ opacity: [0, 1], transform: ["translateY(-8px) scale(.97)", "none"] }, { duration: T.summon, easing: OUT });
  quickBusy = false;
});
quickField.addEventListener("keydown", (e) => {
  if (e.ctrlKey && e.key === "Tab") { e.preventDefault(); activate(book.active + (e.shiftKey ? -1 : 1)); }
});

// The agent's commands, run one at a time. Each lands on the list the way `listy://add` does.
let agentBusy = false;
async function runAgent() {
  if (agentBusy) return;
  agentBusy = true;
  stopTour(); // The intro checks a note off, and it must not be one of these.
  const agent = $("agent"), lines = agent.querySelectorAll("code");
  agent.classList.remove("done");
  lines.forEach((line) => line.classList.remove("ran"));
  for (const line of lines) {
    if (!reduced()) await wait(650);
    line.classList.add("ran");
    addNote(new URL(line.textContent.match(/"(.+)"/)[1]).searchParams.get("text"));
  }
  if (!reduced()) await wait(500);
  agent.classList.add("done");
  agentBusy = false;
}
$("run").onclick = runAgent;
$("teach").onclick = async (e) => {
  const button = e.currentTarget, before = button.textContent;
  try {
    await navigator.clipboard.writeText($("lesson").textContent.trim());
    button.textContent = "Copied. Paste it to your agent.";
  } catch {
    $("lesson-box").open = true;
    getSelection().selectAllChildren($("lesson"));
    button.textContent = "Selected, now copy";
  }
  setTimeout(() => { button.textContent = before; }, 2200);
};

for (const button of document.querySelectorAll("[data-copy]")) {
  const target = $(button.dataset.copy), before = button.textContent;
  button.onclick = async () => {
    try {
      await navigator.clipboard.writeText(target.textContent);
      button.textContent = "Copied";
    } catch {
      getSelection().selectAllChildren(target);
      button.textContent = "Selected, now copy";
    }
    setTimeout(() => { button.textContent = before; }, 1800);
  };
}

// ---------------------------------------------------------------- Download

// The page offers a download only when the update feed has a release. The release script publishes
// the files first and the feed last, so the button and the Homebrew command work when they appear.
(async () => {
  try {
    const answer = await fetch("/appcast.xml", { cache: "no-cache" });
    if (!answer.ok) return;
    const feed = new DOMParser().parseFromString(await answer.text(), "text/xml");
    if (feed.querySelector("parsererror") || !feed.querySelector("rss > channel")) return;
    const version = feed.getElementsByTagName("sparkle:shortVersionString")[0]?.textContent.trim();
    if (!version && feed.querySelector("item")) return;
    if (version) $("version").textContent = version;
    root.dataset.release = version ? "live" : "none";
  } catch { /* The page keeps what is true either way: a link to the releases. */ }
})();

// ---------------------------------------------------------------- The drawer

const cards = [...document.querySelectorAll(".card")], tabs = [...document.querySelectorAll(".tab")];
const marks = [...document.querySelectorAll(".mark")];
const RAIL = 48, TAB = 38;

function measure() {
  for (const card of cards) card.style.setProperty("--stick", `${Math.min(RAIL, innerHeight - TAB - card.offsetHeight)}px`);
}
const sizes = new ResizeObserver(measure);
cards.forEach((c) => sizes.observe(c));
addEventListener("resize", measure);
root.classList.add("stack");

let current = -1;
function markTab() {
  const line = innerHeight * 0.45;
  let i = marks.findLastIndex((m) => m.getBoundingClientRect().top <= line);
  if (i < 0) i = 0;
  if (i === current) return;
  if (current >= 0) {
    tabs[current].classList.remove("on");
    tabs[current].removeAttribute("aria-current");
    tabs[current].querySelectorAll(".ink").forEach((n) => n.remove());
  }
  current = i;
  tabs[i].classList.add("on");
  tabs[i].setAttribute("aria-current", "true");
  sweep(tabs[i].firstElementChild);
}
addEventListener("scroll", markTab, { passive: true });
tabs.forEach((tab, i) => tab.addEventListener("click", (e) => {
  if (e.metaKey || e.ctrlKey) return;
  e.preventDefault();
  marks[i].scrollIntoView({ behavior: reduced() ? "instant" : "smooth" });
  history.replaceState(null, "", i ? tab.hash : location.pathname);
}));

// A focused control must not stay hidden under a card that slid over it.
document.addEventListener("focusin", (e) => {
  const card = e.target.closest?.(".card");
  if (!card || reduced() || !e.target.matches(":focus-visible")) return;
  const next = marks[cards.indexOf(card) + 1];
  if (next && next.getBoundingClientRect().top < e.target.getBoundingClientRect().bottom + 12) {
    marks[cards.indexOf(card)].scrollIntoView({ behavior: "instant" });
  }
});

function once(node, threshold, run) {
  new IntersectionObserver((entries, watcher) => {
    if (entries.some((x) => x.isIntersecting)) { watcher.disconnect(); run(); }
  }, { threshold }).observe(node);
}

root.classList.toggle("motion", !reduced());
once($("hand"), 0.35, () => $("hand").classList.add("dealt"));
once($("words"), 0.45, async () => {
  for (const word of $("words").children) {
    const size = parseFloat(getComputedStyle(word).fontSize);
    sweep(word, { duration: 340, trim: [0.27, 0.2], scale: clamp(size / 60, 1, 1.7) });
    setTimeout(() => word.classList.add("struck"), reduced() ? 0 : 280);
    if (!reduced()) await wait(230);
  }
});

// Press a key while the Keys card is up, and its entry is marked.
const ledger = $("ledger");
document.addEventListener("keydown", (e) => {
  if (e.repeat || !cards[current]?.contains(ledger)) return;
  const hyper = e.ctrlKey && e.altKey && e.shiftKey && e.metaKey;
  const name = hyper ? `hyper+${e.code.slice(3).toLowerCase()}`
    : e.altKey && /^Arrow(Up|Down)$/.test(e.key) ? "alt+arrow"
    : (e.metaKey || e.ctrlKey) && e.key === "z" ? "meta+z"
    : e.ctrlKey && e.key === "Tab" ? "ctrl+tab"
    : e.key === " " ? "space" : e.key.toLowerCase();
  for (const entry of ledger.querySelectorAll(`[data-key="${CSS.escape(name)}"]`)) {
    const label = entry.querySelector("dd span");
    const strokes = sweep(label);
    setTimeout(() => strokes.forEach((s) => s.animate({ opacity: [1, 0] }, { duration: T.undo, easing: OUT, fill: "forwards" })
      .finished.then(() => s.remove(), () => {})), 700);
  }
});

// ---------------------------------------------------------------- On top of another app

const scene = (() => {
  const screen = $("screen"), mini = $("mini"), input = $("mini-field"), miniGhost = $("mini-ghost"), miniList = $("mini-list");
  const board = $("board"), stepEl = $("step"), pressBtn = $("press"), pauseBtn = $("pause"), card = screen.closest(".card");
  const NS = "http://www.w3.org/2000/svg";

  // What each app is doing when the thought arrives. `|` is where the typing stops for it.
  const SCENES = {
    call: { app: "Call", note: "Check the projector", steps: ["You are on a call, and you remember something.", "Press your shortcut. Listy opens on top.", "Type the note. Press Return.", "Press Esc. You never left the call."],
      say: ["The room holds sixty people.", "Can someone check the projector before Friday?", "Great. Next, the seating plan."] },
    chat: { app: "Slack", note: "Send Sam the room plan", into: "chat-text", steps: ["You are in Slack, and there is one more thing to do.", "Press your shortcut. Listy opens on top.", "Type the note. Press Return.", "Press Esc. Finish your reply."],
      text: "Yes, I will send it after lu|nch." },
    write: { app: "Editor", note: "Buy stamps", into: "write-text", steps: ["You are writing, and something else comes to mind.", "Press your shortcut. Listy opens on top.", "Type the note. Press Return.", "Press Esc. Carry on from the same letter."],
      text: "By ten every chair is taken, and the only sound is pages turning and the old radi|ator ticking under the shelves." },
  };
  const NAMES = Object.keys(SCENES);

  // The people on the call: plain shapes, no portraits.
  const people = [["#C9BB99", "#7C705A", "M-24-6C-26-38 26-38 24-6 14-20-10-22-24-6z"], ["#AFA98F", "#5F6350", "M-26 14C-37-48 37-48 26 14 22-8 14-16 0-17-14-16-22-8-25 14z"],
    ["#B8A78A", "#6E5A48", "M-23-8C-20-34 24-36 24-4 18-14 4-10-6-20-10-12-18-12-23-8z"], ["#D3C8AC", "#8A7C62", "M-8-31a9 9 0 1 1 16 0C26-28 26-10 23-6 12-20-12-20-23-6-26-10-26-28-8-31z"]];
  $("tiles").innerHTML = people.map(([wall, shirt, hair], i) => `<div class="tile${i === 1 ? " talk" : ""}" style="--wall:${wall}">
    <svg viewBox="-80 -44 160 132"><path d="M-66 90C-64 48-36 40 0 40S64 48 66 90z" fill="${shirt}"/><g class="head"><path d="M-10 20h20v24q-10 9-20 0z" fill="#E3D3B4"/>
    <ellipse rx="23" ry="28" fill="#F4E8CF"/><path d="${hair}" fill="#3A3226"/><circle cx="-8.500" cy="-1" r="2" fill="#1E1B16"/><circle cx="8.500" cy="-1" r="2" fill="#1E1B16"/>
    ${i === 1 ? '<ellipse class="mouth" cy="13" rx="5" ry="3.600" fill="#1E1B16"/>' : '<path d="M-5 12q5 4 10 0" fill="none" stroke="#1E1B16" stroke-width="1.800" stroke-linecap="round"/>'}</g></svg>
    ${i === 3 ? "<small>You</small>" : ""}</div>`).join("");

  // The keyboard, in 40-unit keys.
  const U = 40, keys = {};
  const put = (id, label, x, row, w = 1) => {
    const g = document.createElementNS(NS, "g");
    g.setAttribute("class", "key");
    g.innerHTML = `<rect x="${x * U}" y="${row * U}" width="${w * U - 4}" height="${U - 4}" rx="6"/><text x="${x * U + 8}" y="${row * U + 15}">${label}</text>`;
    board.append(g);
    g.center = [x * U + w * U / 2 - 2, row * U + U / 2 - 2];
    keys[id] = g;
  };
  const row = (letters, x, r) => [...letters].forEach((c, i) => put(c, c.toUpperCase(), x + i, r));
  put("esc", "esc", 0, -1); row("1234567890-=", 1, -1); put("back", "delete", 13, -1, 1.5);
  put("tab", "tab", 0, 0, 1.5); row("qwertyuiop[]", 1.5, 0); put("\\", "\\", 13.5, 0);
  put("caps", "caps", 0, 1, 1.75); row("asdfghjkl;'", 1.75, 1); put("enter", "return", 12.75, 1, 1.75);
  put("shift", "⇧", 0, 2, 2.25); row("zxcvbnm,./", 2.25, 2); put("shift2", "⇧", 12.25, 2, 2.25);
  put("fn", "fn", 0, 3); put("ctrl", "⌃", 1, 3); put("alt", "⌥", 2, 3); put("meta", "⌘", 3, 3, 1.25); put(" ", "", 4.25, 3, 5);
  put("meta2", "⌘", 9.25, 3, 1.25); put("alt2", "⌥", 10.5, 3); put("left", "←", 11.5, 3); put("up", "↑", 12.5, 3); put("right", "→", 13.5, 3);
  // The demo's own choice of shortcut: the right hand, index finger on L and thumb on the ⌥ beside
  // the space bar. Esc puts the panel away.
  const CHORD = ["alt2", "l"], ESC = ["esc"];

  // The hands (hands.js). Touch typing: every key has a finger, thumb 0 to little finger 4.
  const FINGER = {};
  const assign = (side, finger, ids) => { for (const id of ids) FINGER[id] = [side, finger]; };
  assign("left", 4, [..."1qaz", "tab", "caps", "shift"]); assign("left", 3, [..."2wsx", "esc"]); assign("left", 2, "3edc"); assign("left", 1, "45rtfgvb");
  assign("right", 1, "67yuhjnm"); assign("right", 2, "8ik,"); assign("right", 3, "9ol."); assign("right", 4, [..."0p;/-'", "enter"]); assign("right", 0, " ");
  const HOME = { left: [150, 318, 0.05, [246, 142], "f", "d", "s", "a"], right: [386, 318, -0.05, [290, 142], "j", "k", "l", ";"] };
  const spot = (id) => keys[id].center;
  const homeKey = (side, finger) => { const k = HOME[side][3 + finger]; return typeof k === "string" ? spot(k) : k; };
  const settleOn = (side) => hands.place(side, ...HOME[side].slice(0, 3), Object.fromEntries([0, 1, 2, 3, 4].map((f) => [f, homeKey(side, f)])));
  const POSES = {
    away() { hands.place("left", 90, 640, 0.1); hands.place("right", 460, 640, -0.1); },
    rest() { settleOn("left"); settleOn("right"); },
    // One hand: index finger on L, thumb tucked onto the ⌥ beside the space bar.
    chord() { hands.place("left", 90, 640, 0.1); hands.place("right", 584, 276, -0.58, { 0: [432, 152], 1: [414, 68] }); },
    esc() { hands.place("left", 46, 246, 0.1, { 3: [20, -13] }); hands.place("right", 460, 640, -0.1); },
  };
  let hands = null, posed = "chord", stirred = 0;
  const lively = () => watching() && !paused && !reduced() && (state === "playing" || performance.now() - stirred < 1600);
  const stir = () => { stirred = performance.now(); if (!hands) return; if (reduced()) hands.settle(); else hands.wake(lively); };
  const pose = (next) => { posed = next; if (hands) POSES[next](); stir(); };
  const point = (id) => {
    if (!hands || !FINGER[id]) return;
    const [side, finger] = FINGER[id], to = spot(id), from = homeKey(side, finger);
    hands.reach(side, finger, finger ? to : [clamp(from[0], to[0] - 80, to[0] + 80), to[1]], (to[0] - from[0]) * (finger ? 0.42 : 0), (to[1] - from[1]) * 0.4);
  };
  const strikeKey = (id, on, light) => {
    if (!hands) return;
    const [side, finger] = posed === "chord" ? ["right", id === "l" ? 1 : 0] : FINGER[id] ?? [];
    if (side) hands.press(side, finger, on, light);
    stir();
  };
  // The shader takes a moment to compile, so it waits for a quiet moment. A busy page may never have
  // one, so the wait has a limit.
  const later = window.requestIdleCallback ? (f) => requestIdleCallback(f, { timeout: 800 }) : (f) => setTimeout(f, 600);
  addEventListener("load", () => later(() => {
    hands = makeHands($("hands"));
    if (!hands) return $("hands").remove();
    POSES[posed]();
    hands.settle();
    if (posed === "chord" && open) { CHORD.forEach((id) => strikeKey(id, true)); hands.settle(); }
    new ResizeObserver(() => hands.draw()).observe($("hands"));
    stir();
  }));
  const down = (ids, on) => {
    ids.forEach((id) => keys[id]?.classList.toggle("down", on));
    // Fingers cover the labels, so the shortcut is also spelled out beside the keyboard.
    $("chord").classList.toggle("down", (closes ? ESC : CHORD).every((id) => keys[id].classList.contains("down")));
  };
  let closes = false;
  const spell = (closing) => {
    closes = closing;
    $("chord").classList.toggle("closing", closing);
    $("chord-keys").innerHTML = closing ? "<kbd>Esc</kbd>" : "<kbd>⌥</kbd><kbd>L</kbd>";
  };
  const allUp = () => down(Object.keys(keys), false);

  let name = "call", run = 0, paused = false, open = true, mine = false, closing = null;
  const STOP = Symbol("stop");

  const addMini = (text, animate) => {
    const item = el("li", { className: "row" }, el("span", { className: "grip" }), el("span", { className: "text", textContent: text }));
    miniList.prepend(item);
    while (miniList.children.length > 4) miniList.lastChild.remove();
    if (animate) openIn(item);
  };
  function moveGhost() { miniGhost.style.transform = `translateX(${Math.min(textWidth(input.value, input), 372)}px)`; }

  function show(on) {
    if (on === open) return;
    open = on;
    // The app behind loses the cursor to the panel, and gets it back.
    screen.classList.toggle("away", on);
    if (on) {
      closing?.cancel();
      delete mini.dataset.closed;
      mini.animate(reduced() ? { opacity: [0, 1] } : { opacity: [0, 1], transform: ["translateY(-8px) scale(.97)", "none"] },
        { duration: reduced() ? T.fade : T.summon, easing: OUT });
    } else {
      const going = closing = mini.animate(reduced() ? { opacity: [1, 0] } : { opacity: [1, 0], transform: ["none", "translateY(-4px)"] },
        { duration: reduced() ? T.fade : T.dismiss, easing: OUT, fill: "forwards" });
      going.finished.then(() => { mini.dataset.closed = ""; going.cancel(); }, () => {});
    }
  }

  function set(next) {
    name = next;
    screen.dataset.scene = next;
    screen.classList.remove("replied");
    const s = SCENES[next];
    $("app-name").textContent = s.app;
    if (s.into) $(s.into).textContent = "";
    $("caption").textContent = "";
    stepEl.textContent = s.steps[0];
    document.querySelector(`#pick [value="${next}"]`).checked = true;
    miniList.replaceChildren();
    ["Renew the library card", "Reply to the landlord"].forEach((t) => addMini(t));
    input.value = "";
    input.readOnly = true;
    mine = false;
    moveGhost();
    spell(false);
    allUp();
    show(false);
  }

  /** The picture without the film: the panel open over the app, fingers on the keys. */
  function still(next) {
    run++;
    set(next);
    const s = SCENES[next];
    if (s.into) $(s.into).textContent = s.text.split("|")[0];
    else $("caption").textContent = s.say[1];
    stepEl.textContent = s.steps[1];
    pose("chord");
    down(CHORD, true);
    CHORD.forEach((id) => strikeKey(id, true));
    show(true);
    label("done");
    syncPause();
  }

  const watching = () => !document.hidden && cards[current] === card;

  /** One pass through a scene. Everything waits on `hold`, which stops while paused or off screen. */
  async function play(next, startAtPress = false) {
    const me = ++run;
    const hold = async (ms) => {
      await wait(ms);
      if (paused || !watching()) {
        while (me === run && (paused || !watching())) await wait(90);
        stir();
      }
      if (me !== run) throw STOP;
    };
    // While one finger is down, the next one is already on its way.
    const tap = async (ch, ms, next) => {
      const id = ch.toLowerCase(), [side, finger] = FINGER[id] ?? [];
      point(id);
      down([id], true);
      strikeKey(id, true);
      await hold(ms * 0.5);
      if (next) point(next.toLowerCase());
      down([id], false);
      strikeKey(id, false);
      const then = FINGER[next?.toLowerCase()];
      if (hands && side && !(then && then[0] === side && then[1] === finger)) hands.reach(side, finger, homeKey(side, finger));
      await hold(ms * 0.5);
    };
    const ready = async (ch) => { if (ch) point(ch.toLowerCase()); await hold(180); };
    const strike = async (on) => {
      const ids = on ? CHORD : ESC;
      spell(!on);
      pose(on ? "chord" : "esc");
      await hold(560);
      down(ids, true);
      ids.forEach((id) => strikeKey(id, true, true));
      await hold(90);
      show(on);
      await hold(520);
      down(ids, false);
      ids.forEach((id) => strikeKey(id, false));
    };
    set(next);
    syncPause();
    const s = SCENES[next];
    const [before, after] = (s.text ?? "|").split("|");
    const type = async (text, ms) => { for (let i = 0; i < text.length; i++) { $(s.into).textContent += text[i]; await tap(text[i], ms, text[i + 1]); } };
    let talking = null;
    try {
      if (s.say) {
        pose("away");
        // The call does not wait for you: the captions run on behind the panel.
        talking = (async () => {
          for (const line of s.say) {
            const words = line.split(" ");
            for (let i = 1; i <= words.length; i++) { $("caption").textContent = words.slice(0, i).join(" "); await hold(230); }
            await hold(1300);
          }
        })().catch(() => {});
        await hold(startAtPress ? 300 : 4300);
      } else {
        pose("rest");
        const lead = before.length - (startAtPress ? 0 : 26);
        $(s.into).textContent = before.slice(0, lead);
        await hold(500);
        await ready(before[lead]);
        await type(before.slice(lead), 92);
        await hold(350);
      }
      stepEl.textContent = s.steps[1];
      await strike(true);
      stepEl.textContent = s.steps[2];
      pose("rest");
      await hold(380);
      await ready(s.note[0]);
      for (let i = 0; i < s.note.length; i++) { input.value += s.note[i]; moveGhost(); await tap(s.note[i], 96, s.note[i + 1]); }
      point("enter");
      await hold(300);
      screen.classList.add("replied");
      down(["enter"], true);
      strikeKey("enter", true);
      input.value = "";
      moveGhost();
      addMini(s.note, true);
      await hold(170);
      down(["enter"], false);
      strikeKey("enter", false);
      pose("rest");
      await hold(900);
      stepEl.textContent = s.steps[3];
      await strike(false);
      if (s.into) { pose("rest"); await hold(560); await ready(after[0]); await type(after, 92); } else pose("away");
      await hold(2200);
      const following = NAMES[NAMES.indexOf(next) + 1];
      if (following) play(following); else still("call");
    } catch (e) { if (e !== STOP) throw e; }
  }

  /** The visitor's own press: same keys, same panel, and now the field is theirs. */
  async function press(byEsc = false) {
    const me = ++run;
    paused = false;
    const opening = !(open && mine);
    const ids = byEsc ? ESC : CHORD;
    allUp();
    spell(byEsc);
    if (opening) {
      const s = SCENES[name];
      if (open) { open = false; mini.dataset.closed = ""; }
      if (s.into && !$(s.into).textContent) $(s.into).textContent = s.text.split("|")[0];
      input.value = "";
      moveGhost();
    }
    pose(byEsc ? "esc" : "chord");
    if (!reduced()) await wait(340);
    if (me !== run) return;
    down(ids, true);
    ids.forEach((id) => strikeKey(id, true, true));
    if (!reduced()) await wait(80);
    mine = opening;
    input.readOnly = !opening;
    const hadFocus = mini.contains(document.activeElement);
    show(opening);
    stepEl.textContent = opening ? "Type a note, press Return, then Esc." : SCENES[name].steps[3].replace("Press Esc. ", "");
    if (opening && !touch) input.focus({ preventScroll: true });
    if (!opening && hadFocus) pressBtn.focus({ preventScroll: true });
    syncPause();
    await wait(450);
    if (me !== run) return;
    allUp();
    pose(SCENES[name].into || opening ? "rest" : "away");
  }

  let state = "";
  function syncPause() {
    pressBtn.textContent = open && mine ? "Close the list" : "Press it yourself";
    card.classList.toggle("paused", paused);
  }
  // Playing or not is decided by what `run` is doing, so the button asks for it by name.
  const label = (next) => { state = next; pauseBtn.textContent = { playing: "Pause", paused: "Play", done: "Play again" }[next]; };
  pauseBtn.onclick = () => {
    if (state === "done") return start(name);
    paused = !paused;
    label(paused ? "paused" : "playing");
    syncPause();
  };
  function start(next, fromPress) { paused = false; label("playing"); play(next, fromPress); }

  const choose = (next) => (reduced() ? still(next) : start(next));
  $("pick").addEventListener("change", (e) => choose(e.target.value));
  pressBtn.onclick = () => { label("done"); press(open && mine); };
  document.addEventListener("keydown", (e) => {
    if (e.defaultPrevented || e.isComposing || cards[current] !== card) return;
    if (e.key === "Escape" && open && mine) { e.preventDefault(); return press(true); }
    // Left and right change the scene from anywhere on this card. The chooser and the field keep their own arrows.
    if (e.altKey || e.ctrlKey || e.metaKey || e.shiftKey || !/^Arrow(Left|Right)$/.test(e.key) || e.target.closest?.("input")) return;
    e.preventDefault();
    choose(NAMES[(NAMES.indexOf(name) + (e.key === "ArrowRight" ? 1 : NAMES.length - 1)) % NAMES.length]);
  });
  input.addEventListener("input", moveGhost);
  input.addEventListener("keydown", (e) => {
    if (e.isComposing || input.readOnly) return;
    if (e.key === "Enter" && input.value.trim()) { addMini(input.value.trim(), true); say(`Added: ${input.value.trim()}`); input.value = ""; moveGhost(); }
  });
  new ResizeObserver(() => screen.style.setProperty("--z", clamp((screen.clientWidth * 0.29) / 420, 0.58, 0.9).toFixed(3))).observe(screen);

  still("call");
  return { card, press: () => { label("done"); press(); }, begin: () => { if (!reduced()) start("call"); } };
})();

// ---------------------------------------------------------------- Start

render();
measure();
document.fonts.ready.then(() => { fitWidth(); markTab(); });
tour();
once($("screen"), 0.6, () => scene.begin());
once($("agent"), 0.7, () => { if (!reduced()) runAgent(); });
