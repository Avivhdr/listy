// Two hands over the drawn keyboard, cut from the same flat paper as the people on the call: a palm,
// five fingers and a sleeve. The view is from straight above, where a finger that curls only gets
// shorter. So a finger is one tapered stroke from its knuckle to its tip, with no joints.
// Units are the keyboard drawing's: one key is 40, y goes down.

function makeHands(svg) {
  const NS = "http://www.w3.org/2000/svg";

  // ------------------------------------------------------------ Shape, drawn as a right hand

  // Wrist at 0,0, fingers toward -y, thumb on the -x side. Thumb first: the knuckle, where the tip
  // hangs when no key calls it, and the half-width at each end.
  const FINGERS = [
    { base: [-45, -52], loose: [-80, -103], r: [16, 14] },
    { base: [-47, -110], loose: [-53, -177], r: [14.5, 13] },
    { base: [-15, -119], loose: [-16, -192], r: [15, 13.5] },
    { base: [17, -115], loose: [20, -184], r: [14.5, 13] },
    { base: [47, -100], loose: [55, -157], r: [12.5, 11.5] },
  ];
  const PALM = [[-61, -104], [-17, -130], [22, -125], [60, -98], [62, -52], [41, 12], [-39, 12], [-47, -22], [-63, -60]];
  const SLEEVE = [[-47, -8], [47, -8], [60, 440], [-60, 440]];
  const CUFF = 14;
  // The forearm comes in from the outside.
  const LEAN = 0.1;
  // How far each part floats over the keys, which is how far its shadow drops.
  const LIFT = { arm: 12, palm: 10, finger: 6, thumb: 4, down: 0.5 };
  // How far a fingertip goes from where it hangs, across and along the finger. For a key further off
  // than that, the whole hand moves. So a finger never stretches, however far away its key is.
  const REACH = [26, 44];
  // A fingertip lands a little below the middle of its key, and leaves the top of the key in view.
  const TOUCH = 5;

  const hands = [1, -1].map((side) => ({
    side, // 1 right, -1 left
    wrist: [side > 0 ? 470 : 80, 640, 0], wristV: [0, 0, 0], wristTo: [side > 0 ? 470 : 80, 640, 0], home: [side > 0 ? 470 : 80, 640, 0], // x, y, turn
    keys: [null, null, null, null, null], rest: [null, null, null, null, null], lead: -1, press: [0, 0, 0, 0, 0], down: [0, 0, 0, 0, 0],
    tips: FINGERS.map((f) => [...f.loose]), tipV: FINGERS.map(() => [0, 0]), // in the hand's own frame
  }));
  const [right, left] = hands;
  const named = (side) => (side === "left" ? left : right);

  /** The hand's frame to the board's, and back. */
  function out(hand, [x, y], turn = hand.wrist[2], at = hand.wrist) {
    const c = Math.cos(turn), s = Math.sin(turn);
    x *= hand.side;
    return [at[0] + x * c - y * s, at[1] + x * s + y * c];
  }
  function into(hand, [x, y], frame = hand.wrist) {
    const c = Math.cos(frame[2]), s = Math.sin(frame[2]);
    x -= frame[0]; y -= frame[1];
    return [(x * c + y * s) * hand.side, y * c - x * s];
  }

  /** Where the wrist goes so that the loose fingers hang over `keys`. Four fingers outvote a thumb. */
  function fit(hand, turn, keys) {
    let ids = Object.keys(keys);
    if (ids.filter(Number).length > 1) ids = ids.filter(Number);
    const mean = (points) => points.reduce((a, p) => [a[0] + p[0] / points.length, a[1] + p[1] / points.length], [0, 0]);
    const [kx, ky] = mean(ids.map((i) => keys[i])), [lx, ly] = out(hand, mean(ids.map((i) => FINGERS[i].loose)), turn, [0, 0]);
    return [kx - lx, ky - ly];
  }

  // ------------------------------------------------------------ Motion

  /** A finger's key in the hand's frame, as [how far the tip goes to it, how far that leaves]. */
  function toward(hand, i, frame) {
    const loose = FINGERS[i].loose, key = into(hand, [hand.keys[i][0], hand.keys[i][1] + TOUCH], frame);
    const want = [key[0] - loose[0], key[1] - loose[1]];
    const goes = want.map((v, k) => Math.min(Math.max(v, -REACH[k]), REACH[k]));
    return [goes, [want[0] - goes[0], want[1] - goes[1]]];
  }
  function target(hand, i) {
    const loose = FINGERS[i].loose;
    if (!hand.keys[i]) return loose;
    const [goes] = toward(hand, i);
    return [loose[0] + goes[0], loose[1] + goes[1]];
  }
  /** The wrist goes with the finger that was sent out last, by what that finger cannot reach. */
  function follow(hand) {
    const short = hand.lead < 0 ? [0, 0] : toward(hand, hand.lead, hand.home)[1];
    const [x, y] = out(hand, short, hand.home[2], hand.home);
    hand.wristTo = [x, y, hand.home[2]];
  }
  // No spring here rings: the hand arrives and stops.
  const spring = (pos, vel, to, w, dt) => { for (let k = 0; k < pos.length; k++) { vel[k] += (w * w * (to[k] - pos[k]) - 2 * w * vel[k]) * dt; pos[k] += vel[k] * dt; } };
  function step(dt) {
    for (const hand of hands) {
      spring(hand.wrist, hand.wristV, hand.wristTo, 13, dt);
      for (let i = 0; i < 5; i++) {
        spring(hand.tips[i], hand.tipV[i], target(hand, i), hand.keys[i] ? 64 : 30, dt);
        hand.down[i] += (hand.press[i] - hand.down[i]) * (1 - Math.exp(-dt * 60));
      }
    }
  }
  function settle() {
    for (const hand of hands) {
      hand.wrist = [...hand.wristTo]; hand.wristV = [0, 0, 0];
      for (let i = 0; i < 5; i++) { hand.tips[i] = [...target(hand, i)]; hand.tipV[i] = [0, 0]; hand.down[i] = hand.press[i]; }
    }
  }

  // ------------------------------------------------------------ Drawing

  // Every outline runs the same way round, so the pieces of a hand fill as one shape.
  const n = (v) => Math.round(v * 10) / 10;
  const wound = (points) => { let area = 0; points.forEach((p, i) => { const q = points[(i + 1) % points.length]; area += p[0] * q[1] - q[0] * p[1]; }); return area > 0 ? [...points].reverse() : points; };
  const drop = (points, by) => points.map(([x, y]) => [x, y + by]);
  const polygon = (points) => `M${wound(points).map((p) => `${n(p[0])} ${n(p[1])}`).join("L")}Z`;
  /** A closed curve through the points. */
  function blob(points) {
    const p = wound(points), at = (i) => p[(i + p.length) % p.length];
    let d = `M${n(p[0][0])} ${n(p[0][1])}`;
    for (let i = 0; i < p.length; i++) {
      const a = at(i - 1), b = at(i), c = at(i + 1), e = at(i + 2);
      d += `C${n(b[0] + (c[0] - a[0]) / 6)} ${n(b[1] + (c[1] - a[1]) / 6)} ${n(c[0] - (e[0] - b[0]) / 6)} ${n(c[1] - (e[1] - b[1]) / 6)} ${n(c[0])} ${n(c[1])}`;
    }
    return d + "Z";
  }
  /** A round-ended stroke from a to b, as wide as ra at one end and rb at the other. */
  function finger([ax, ay], ra, [bx, by], rb) {
    const len = Math.hypot(bx - ax, by - ay) || 1, nx = -(by - ay) / len, ny = (bx - ax) / len;
    return `M${n(ax + nx * ra)} ${n(ay + ny * ra)}L${n(bx + nx * rb)} ${n(by + ny * rb)}A${n(rb)} ${n(rb)} 0 0 0 ${n(bx - nx * rb)} ${n(by - ny * rb)}` +
      `L${n(ax - nx * ra)} ${n(ay - ny * ra)}A${n(ra)} ${n(ra)} 0 0 0 ${n(ax + nx * ra)} ${n(ay + ny * ra)}Z`;
  }

  const make = (name, parent, cls) => { const node = document.createElementNS(NS, name); if (cls) node.setAttribute("class", cls); return parent.appendChild(node); };
  // One shadow for both hands, so it is no darker where they cross.
  const shade = make("path", svg, "shade");
  for (const hand of [left, right]) {
    const g = make("g", svg);
    hand.skin = make("path", g, "skin"); hand.nails = make("path", g, "nails"); hand.sleeve = make("path", g, "sleeve"); hand.cuff = make("path", g, "cuff");
  }

  function draw() {
    let shadow = "";
    for (const hand of hands) {
      const palm = PALM.map((p) => out(hand, p));
      let skin = blob(palm), nails = "";
      shadow += blob(drop(palm, LIFT.palm));
      for (let i = 0; i < 5; i++) {
        const f = FINGERS[i], down = hand.down[i];
        const a = out(hand, f.base), b = out(hand, hand.tips[i]);
        // A pressed finger is a little further from the eye, and its shadow closes up under it.
        const r = f.r[1] * (1 - 0.07 * down), lift = (i ? LIFT.finger : LIFT.thumb) * (1 - down) + LIFT.down * down;
        skin += finger(a, f.r[0], b, r);
        const len = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, along = [(b[0] - a[0]) / len, (b[1] - a[1]) / len];
        nails += finger([b[0] - along[0] * r * 0.5, b[1] - along[1] * r * 0.5], r * 0.56, [b[0] + along[0] * r * 0.22, b[1] + along[1] * r * 0.22], r * 0.56);
        shadow += finger([a[0], a[1] + LIFT.palm], f.r[0], [b[0], b[1] + lift], r);
      }
      const arm = hand.wrist[2] - hand.side * LEAN;
      const sleeve = SLEEVE.map((p) => out(hand, p, arm));
      const [c0, c1] = [[-47.5, CUFF], [47.5, CUFF]].map((p) => out(hand, p, arm));
      shadow += polygon(drop(sleeve, LIFT.arm));
      hand.skin.setAttribute("d", skin);
      hand.nails.setAttribute("d", nails);
      hand.sleeve.setAttribute("d", polygon(sleeve));
      hand.cuff.setAttribute("d", `M${n(c0[0])} ${n(c0[1])}L${n(c1[0])} ${n(c1[1])}`);
    }
    shade.setAttribute("d", shadow);
  }

  // `awake` says whether there is anything to animate; the loop stops itself when there is not.
  let frame = 0, last = 0, awake = () => true;
  function tick(now) {
    if (!awake()) { frame = 0; return; }
    frame = requestAnimationFrame(tick);
    let dt = Math.min(last ? now - last : 16, 50) / 1000;
    last = now;
    while (dt > 0) { step(Math.min(dt, 0.004)); dt -= 0.004; }
    draw();
  }

  return {
    /** Animate for as long as `check` holds. */
    wake(check) { awake = check; if (!frame) { last = 0; frame = requestAnimationFrame(tick); } },
    /** Jump to the pose with no motion, for a still picture. */
    settle() { settle(); draw(); },
    /** side: "left" or "right". keys: { finger: [x, y] }, thumb is 0 and the little finger 4. Without `at`, the wrist goes where those fingers reach their keys. */
    place(side, turn, keys = {}, at = fit(named(side), turn, keys)) {
      const hand = named(side);
      hand.rest.fill(null); hand.press.fill(0);
      for (const [i, key] of Object.entries(keys)) hand.rest[i] = key;
      hand.keys = [...hand.rest];
      hand.lead = -1;
      hand.home = [...at, turn];
      follow(hand);
    },
    /** Send one finger to a key. Without a key, it goes back to the one `place` gave it. */
    reach(side, finger, key) {
      const hand = named(side);
      hand.keys[finger] = key ?? hand.rest[finger];
      if (key) hand.lead = finger; else if (hand.lead === finger) hand.lead = -1;
      follow(hand);
    },
    press(side, finger, on) { named(side).press[finger] = on ? 1 : 0; },
  };
}
