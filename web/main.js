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
  if (e.ctrlKey && e.altKey && e.shiftKey && e.metaKey && e.code === "KeyL") {
    e.preventDefault();
    stopTour();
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
  mirror.replaceChildren(...activeList().notes.slice(0, 6).map((n) => {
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

$("run").onclick = () => addNote(new URL($("cmd").textContent.match(/"(.+)"/)[1]).searchParams.get("text"));

$("copy")?.addEventListener("click", async (e) => {
  const button = e.currentTarget;
  try {
    await navigator.clipboard.writeText($("build").textContent);
    button.textContent = "Copied";
  } catch {
    getSelection().selectAllChildren($("build"));
    button.textContent = "Selected, now copy";
  }
  setTimeout(() => { button.textContent = "Copy commands"; }, 1800);
});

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

// ---------------------------------------------------------------- Start

render();
measure();
document.fonts.ready.then(() => { fitWidth(); markTab(); });
tour();
