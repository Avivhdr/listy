// Two hands over the drawn keyboard. Each is a small skeleton (wrist, five jointed fingers) whose
// fingertips are sent to real keys; the joints in between are solved, and a fragment shader draws
// the skin around them. Units are the keyboard drawing's: one key is 40, y goes down, z comes up.
//
// makeHands(canvas) returns null where WebGL is missing or would run on the CPU. The demo then
// plays without hands: the keys still light up.

function makeHands(canvas) {
  // The canvas covers more than the keyboard, so a wrist can run off its edges.
  const VIEW = { x: -130, y: -90, w: 840, h: 440 };
  const gl = canvas.getContext("webgl", { alpha: true, premultipliedAlpha: true, antialias: false, failIfMajorPerformanceCaveat: true });
  if (!gl) return null;

  // ------------------------------------------------------------ Skeleton, drawn as a right hand

  // Thumb first. Knuckle in the hand's own frame (wrist at 0,0), bone lengths, joint radii.
  const FINGERS = [
    { base: [-27, -34, 20], bones: [58, 47, 36], r: [18, 16.5, 14.6, 12] },
    { base: [-33, -136, 33], bones: [74, 44, 31], r: [17, 14.6, 13, 11] },
    { base: [-3, -144, 36], bones: [82, 50, 33], r: [17.5, 15, 13.3, 11.3] },
    { base: [26, -137, 33], bones: [76, 46, 32], r: [16.5, 14.2, 12.6, 10.8] },
    { base: [51, -121, 27], bones: [64, 37, 30], r: [14.6, 12.2, 11, 9.5] },
  ];
  // Where the tips hang when nothing calls them: a loose curl.
  const LOOSE = [[-92, -156, 22], [-54, -256, 24], [-10, -274, 26], [33, -262, 25], [74, -224, 23]];
  const HOVER = 17;

  const hands = [1, -1].map((side) => ({
    side, // 1 right, -1 left
    wrist: [side > 0 ? 440 : 100, 620, 0], wristV: [0, 0, 0], wristTo: [side > 0 ? 440 : 100, 620, 0], // x, y, turn
    keys: [null, null, null, null, null], press: [0, 0, 0, 0, 0],
    tips: LOOSE.map(() => [0, 0, 0]), tipV: LOOSE.map(() => [0, 0, 0]), first: true,
  }));

  const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k];
  const sub = (a, b) => add(a, b, -1);
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
  const unit = (a) => mul(a, 1 / (Math.hypot(...a) || 1));

  /** The hand's frame to the board's. */
  function out(hand, [x, y, z]) {
    const c = Math.cos(hand.wrist[2]), s = Math.sin(hand.wrist[2]);
    x *= hand.side;
    return [hand.wrist[0] + x * c - y * s, hand.wrist[1] + x * s + y * c, z];
  }
  const turned = (hand, v) => sub(out(hand, v), out(hand, [0, 0, 0]));

  /** Joints from knuckle to tip: two-bone reach, with the last two bones held in a slight bend. */
  function solve(hand, i) {
    const f = FINGERS[i], [a, b, c] = f.bones;
    const from = out(hand, f.base);
    let to = hand.tips[i];
    const bend = i ? 0.24 : 0.3;
    const rest = Math.sqrt(b * b + c * c + 2 * b * c * Math.cos(bend));
    let span = Math.hypot(...sub(to, from));
    const reach = (a + rest) * 0.992;
    if (span > reach) { to = add(from, sub(to, from), reach / span); span = reach; }
    const along = unit(sub(to, from));
    // Fingers bend up out of the keyboard; the thumb bends out to its own side.
    const pole = i ? turned(hand, [0, 0, 1]) : turned(hand, [-0.8, 0.1, 0.62]);
    const flat = unit([pole[0], pole[1], i ? 1 : 0.62]);
    const lift = unit(sub(flat, mul(along, dot(flat, along))));
    const x = (a * a - rest * rest + span * span) / (2 * span);
    const mid = add(add(from, along, x), lift, Math.sqrt(Math.max(a * a - x * x, 0)));
    const down = unit(sub(to, mid));
    const lift2 = unit(sub(lift, mul(down, dot(lift, down))));
    const u = (b * b - c * c + rest * rest) / (2 * rest);
    const last = add(add(mid, down, u), lift2, Math.sqrt(Math.max(b * b - u * u, 0)));
    const tipDir = unit(sub(to, last));
    return { joints: [from, mid, last, to], back: unit(sub(lift2, mul(tipDir, dot(lift2, tipDir)))) };
  }

  // ------------------------------------------------------------ Motion

  let clock = 0;
  function target(hand, i) {
    const key = hand.keys[i];
    if (!key) {
      const t = out(hand, LOOSE[i]);
      // A resting hand is never quite still.
      t[2] += Math.sin(clock * 1.7 + i * 1.3 + hand.side) * 0.9;
      return t;
    }
    const at = hand.tips[i];
    const far = Math.hypot(key[0] - at[0], key[1] - at[1]);
    const r = FINGERS[i].r[3];
    return [key[0], key[1], hand.press[i] ? r - 3 + Math.min(far * 0.4, 16) : r + HOVER * (i ? 1 : 0.5) + Math.min(far * 0.35, 16)];
  }
  function step(dt) {
    clock += dt;
    for (const hand of hands) {
      const spring = (pos, vel, to, w, z) => { for (let k = 0; k < 3; k++) { vel[k] += (w * w * (to[k] - pos[k]) - 2 * z * w * vel[k]) * dt; pos[k] += vel[k] * dt; } };
      const sway = [Math.sin(clock * 1.1 + hand.side) * 0.8, Math.sin(clock * 0.9 + hand.side * 2) * 0.9, Math.sin(clock * 0.7) * 0.006];
      spring(hand.wrist, hand.wristV, add(hand.wristTo, sway), 13, 0.86);
      for (let i = 0; i < 5; i++) spring(hand.tips[i], hand.tipV[i], target(hand, i), hand.press[i] ? 62 : hand.keys[i] ? 34 : 26, 0.82);
    }
  }
  function settle() {
    for (const hand of hands) {
      hand.wrist = [...hand.wristTo]; hand.wristV = [0, 0, 0];
      for (let i = 0; i < 5; i++) { hand.tipV[i] = [0, 0, 0]; if (hand.keys[i]) hand.tips[i] = [hand.keys[i][0], hand.keys[i][1], 0]; hand.tips[i] = target(hand, i); }
    }
  }

  // ------------------------------------------------------------ Skin

  const VERT = "attribute vec2 a; uniform vec4 box; uniform vec4 view; varying vec2 at; void main(){ at = mix(box.xy, box.zw, a); vec2 q = (at - view.xy) / view.zw; gl_Position = vec4(q.x * 2. - 1., 1. - q.y * 2., 0., 1.); }";
  const FRAG = `
precision highp float;
varying vec2 at;
uniform vec4 J[20];   // joints: x, y, z, radius
uniform vec3 N[5];    // the nail side of each fingertip
uniform vec4 C[5];    // back of the hand, wrist end: thumb unused, then one per finger
uniform vec4 arm[3];  // wrist, cuff, elbow side
uniform vec4 glow[2]; // x, y, strength, age
uniform float px;

float seg(vec3 p, vec4 a, vec4 b) {
  vec3 q = p - a.xyz, d = b.xyz - a.xyz;
  float t = clamp(dot(q, d) / dot(d, d), 0., 1.);
  return length(q - d * t) - mix(a.w, b.w, t);
}
float blend(float a, float b, float k) { float h = max(k - abs(a - b), 0.) / k; return min(a, b) - h * h * k * .25; }

float sleeve(vec3 p) {
  vec3 q = p; q.z = (q.z - 20.) * 1.25 + 20.;
  float d = seg(q, arm[1], arm[2]);
  vec3 axis = normalize(arm[2].xyz - arm[1].xyz);
  float s = dot(p - arm[1].xyz, axis);
  return max(d + .5 * smoothstep(3., 0., abs(s - 15.)), -s) * .8;
}
float skin(vec3 p) {
  vec3 q = p; q.z = (q.z - 18.) * 1.12 + 18.;
  float palm = seg(q, arm[0], arm[2]);
  float bones = 1e4;
  for (int i = 1; i < 5; i++) bones = blend(bones, seg(q, C[i], J[i * 4]), 15.);
  palm = blend(palm, bones, 22.);
  palm = blend(palm, seg(q, C[0], J[0]), 20.);
  float d = palm;
  for (int i = 0; i < 5; i++) {
    vec4 a = J[i * 4], b = J[i * 4 + 1], c = J[i * 4 + 2], e = J[i * 4 + 3];
    float f = blend(blend(seg(p, a, b), seg(p, b, c), 3.), seg(p, c, e), 3.);
    d = min(d, blend(palm, f, i == 0 ? 20. : 11.));
  }
  return d;
}
float map(vec3 p) { return min(skin(p), sleeve(p)); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

const vec3 L = vec3(-.42, -.52, .744);

float shade(vec3 p, float soft, float far) {
  float s = 1., t = 2.5;
  for (int i = 0; i < 24; i++) {
    float d = map(p + L * t);
    s = min(s, .5 + .5 * d * soft / t);
    if (s < 0. || t > far) break;
    t += clamp(d * .65, 1.5, 12.);
  }
  s = clamp(s, 0., 1.);
  return s * s * (3. - 2. * s);
}

void main() {
  vec3 p = vec3(at, 150.);
  float d = 0., near = 1e3;
  bool hit = false;
  for (int i = 0; i < 52; i++) {
    d = map(p);
    near = min(near, d);
    if (d < .12) { hit = true; break; }
    p.z -= max(d * .9, .1);
    if (p.z < 0.) break;
  }

  // The keyboard under the hand: a soft shadow, and the light a pressed key gives off.
  vec3 g = vec3(at, 0.);
  float open = map(g + vec3(0, 0, 1.));
  float dark = 0.;
  if (open < 90.) {
    dark = (1. - shade(g, 5., 90.)) * .36;
    dark = 1. - (1. - dark) * (1. - .34 * exp(-max(open, 0.) * .16));
  }
  vec3 lit = vec3(0.);
  for (int i = 0; i < 2; i++) {
    float r = length(at - glow[i].xy), age = glow[i].w;
    lit += vec3(1., .72, .16) * glow[i].z * (.5 * exp(-r * r / 900.) + .32 * exp(-pow((r - 24. - age * 120.) / 9., 2.)) * exp(-age * 5.));
  }
  float la = clamp(max(lit.r, lit.g), 0., 1.) * .8;
  vec4 ground = vec4(lit * .8 + vec3(.10, .07, .03) * dark * (1. - la), la + dark * (1. - la));

  float cover = hit ? 1. : clamp(1. - near / px, 0., 1.);
  if (cover <= 0.) { gl_FragColor = ground; return; }

  vec2 e = vec2(1., -1.) * .55;
  vec3 n = normalize(e.xyy * map(p + e.xyy) + e.yyx * map(p + e.yyx) + e.yxy * map(p + e.yxy) + e.xxx * map(p + e.xxx));
  vec3 color; float gloss = .16, tight = 22., soft = 1.;

  if (sleeve(p) < skin(p)) {
    vec3 axis = normalize(arm[2].xyz - arm[1].xyz);
    float s = dot(p - arm[1].xyz, axis);
    vec3 side = normalize(cross(axis, vec3(0, 0, 1)));
    float w = dot(p - arm[1].xyz, side);
    color = vec3(.115, .135, .10) * (.9 + .2 * noise(vec2(w, s) * 1.6));
    // A knitted cuff.
    n = normalize(n + side * sin(w * 1.5) * (s < 15. ? .38 : .10));
    gloss = .03; soft = .25;
  } else {
    // Skin is warmer and redder where it is thin: tips, knuckles, the sides of the fingers.
    float warm = 0., crease = 0., nail = 0., rim = 0., moon = 0., white = 0.;
    vec3 bump = vec3(0.), nn = n;
    for (int i = 0; i < 5; i++) {
      vec4 k0 = J[i * 4], k1 = J[i * 4 + 1], k2 = J[i * 4 + 2], tip = J[i * 4 + 3];
      vec3 a = normalize(tip.xyz - k2.xyz), b = normalize(k2.xyz - k1.xyz), c = normalize(k1.xyz - k0.xyz);
      warm += .9 * exp(-dot(p - tip.xyz, p - tip.xyz) / 260.) + .5 * exp(-dot(p - k1.xyz, p - k1.xyz) / 300.);
      if (i > 0) warm += .45 * exp(-dot(p - k0.xyz, p - k0.xyz) / 420.);
      for (int j = 0; j < 2; j++) {
        vec4 k = j == 0 ? k1 : k2; vec3 ax = normalize(j == 0 ? b + c : a + b);
        vec3 q = p - k.xyz;
        float inside = smoothstep(k.w + 5., k.w + 1., length(q));
        float s = dot(q, ax) + (noise(p.xy * .35 + float(i) * 7.) - .5) * 2.2;
        float amp = j == 0 ? 1. : .6;
        for (int m = -1; m < 2; m++) {
          float u = s - float(m) * (j == 0 ? 3.6 : 2.7), wd = 1.1;
          float v = exp(-u * u / (wd * wd)) * inside * amp * (m == 0 ? 1. : .7);
          crease += v * .5; bump -= ax * u * v * .42;
        }
      }
      // The nail: a rounded plate on the back of the last bone.
      vec3 up = N[i], across = normalize(cross(a, up)), q = p - tip.xyz;
      float r = tip.w, x = dot(q, across) / r, y = dot(q, a) / r;
      if (dot(q, up) > r * .1) {
        vec2 bx = abs(vec2(x, y + .22)) - vec2(.64, .86) + .42;
        float edge = length(max(bx, 0.)) + min(max(bx.x, bx.y), 0.) - .42;
        float in1 = smoothstep(.05, -.03, edge);
        nail = max(nail, in1);
        rim = max(rim, exp(-pow(edge / .075, 2.)));
        moon = max(moon, in1 * smoothstep(.40, .30, length(vec2(x * .8, y + 1.08))));
        white = max(white, in1 * smoothstep(.50, .58, y + x * x * .22));
        if (in1 > 0.) nn = normalize(mix(n, up + across * x * .55 - a * .02, .8));
      }
    }
    float grain = noise(p.xy * 1.9) * .5 + noise(p.xy * .22) * .5;
    color = mix(vec3(.60, .335, .205), vec3(.66, .255, .155), clamp(warm, 0., 1.) * .7) * (.90 + .20 * grain);
    color *= .94 + .12 * noise(p.xy * .06 + 3.);
    color *= 1. - clamp(crease, 0., 1.) * .30;
    n = normalize(n + bump + vec3(noise(p.xy * 2.3) - .5, noise(p.yx * 2.3 + 9.) - .5, 0.) * .10);
    vec3 plate = mix(vec3(.80, .42, .33), vec3(.88, .66, .56), moon * .7);
    plate = mix(plate, vec3(.90, .80, .70), white * .85);
    color = mix(color, plate, nail);
    color *= 1. - rim * .42;
    n = normalize(mix(n, nn, nail));
    gloss = mix(gloss, .62, nail); tight = mix(tight, 90., nail);
  }

  float sh = shade(p + n * 1.2, 7., 70.);
  float ao = clamp(.35 + .65 * map(p + n * 7.) / 7., 0., 1.) * clamp(.55 + .45 * map(p + n * 16.) / 16., 0., 1.);
  ao = .16 + .84 * ao * mix(.62, 1., smoothstep(0., 34., p.z));
  float nl = dot(n, L);
  // Light goes a little way into skin, red furthest, so the shadow's edge is warm.
  vec3 wrap = vec3(.42, .20, .12) * soft;
  vec3 dif = clamp((nl + wrap) / (1. + wrap), 0., 1.) * pow(vec3(sh), mix(vec3(1.), vec3(.55, .85, 1.), soft));
  vec3 sky = mix(vec3(.60, .44, .30), vec3(.80, .86, .95), n.z * .5 + .5) * .40;
  vec3 h = normalize(L + vec3(0, 0, 1));
  float spec = pow(max(dot(n, h), 0.), tight) * gloss * sh;
  spec += pow(1. - max(n.z, 0.), 4.) * .10 * ao * soft;
  color = color * (dif * vec3(1.42, 1.30, 1.12) + sky * ao) + spec;
  for (int i = 0; i < 2; i++) {
    vec3 q = vec3(glow[i].xy, 2.) - p; float r2 = dot(q, q);
    color += vec3(1., .62, .10) * glow[i].z * exp(-r2 / 620.) * (.10 + .42 * clamp(1. - n.z, 0., 1.));
  }
  color = pow(color / (color * .22 + .86), vec3(1. / 2.2));
  gl_FragColor = vec4(color, 1.) * cover + ground * (1. - cover);
}`;

  const program = gl.createProgram();
  for (const [type, source] of [[gl.VERTEX_SHADER, VERT], [gl.FRAGMENT_SHADER, FRAG]]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return null;
  gl.useProgram(program);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.bindAttribLocation(program, 0, "a");
  gl.vertexAttribPointer(gl.getAttribLocation(program, "a"), 2, gl.FLOAT, false, 0, 0);
  gl.enable(gl.BLEND);
  gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
  const U = Object.fromEntries(["box", "view", "J", "N", "C", "arm", "glow", "px"].map((n) => [n, gl.getUniformLocation(program, n)]));

  // Keys that were just pressed give off light for a moment.
  const glows = [];
  let quality = 1, lost = false;
  canvas.addEventListener("webglcontextlost", () => { lost = true; canvas.hidden = true; });

  function size() {
    const scale = Math.min(devicePixelRatio || 1, 2) * quality;
    const w = Math.round(canvas.clientWidth * scale), h = Math.round(canvas.clientHeight * scale);
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; gl.viewport(0, 0, w, h); }
  }

  function draw() {
    if (lost || !canvas.clientWidth) return;
    size();
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.uniform4f(U.view, VIEW.x, VIEW.y, VIEW.w, VIEW.h);
    gl.uniform1f(U.px, VIEW.w / canvas.width);
    const lights = glows.slice(-2).map((g) => [g.x, g.y, Math.min((clock - g.at) / 0.05, 1) * (g.held ? 1 : Math.exp(-(clock - g.off) * 9)), clock - g.at]);
    while (lights.length < 2) lights.push([0, 0, 0, 0]);
    for (const hand of hands) {
      const joints = [], backs = [];
      for (let i = 0; i < 5; i++) {
        const s = solve(hand, i);
        s.joints.forEach((j, k) => joints.push(...j, FINGERS[i].r[k]));
        backs.push(...s.back);
      }
      const at = (x, y, z, r) => [...out(hand, [x, y, z]), r];
      const palm = [at(-10, -16, 20, 19), at(-15, -14, 24, 17), at(-4, -12, 26, 17), at(7, -12, 25, 17), at(17, -14, 22, 16)];
      // The forearm comes in from the outside, whatever way the hand is turned.
      const lean = hand.wrist[2] * hand.side * -0.35 + 0.16;
      const arm = (len, r, z) => { const c = Math.cos(hand.wrist[2]), s = Math.sin(hand.wrist[2]); const x = Math.sin(lean) * len * hand.side, y = Math.cos(lean) * len;
        return [hand.wrist[0] + x * c - y * s, hand.wrist[1] + x * s + y * c, z, r]; };
      const arms = [arm(2, 25, 21), arm(46, 34, 21), arm(330, 46, 21)];
      const xs = [], ys = [];
      for (let k = 0; k < 20; k++) { xs.push(joints[k * 4]); ys.push(joints[k * 4 + 1]); }
      for (const a of arms) { xs.push(a[0] - 44, a[0] + 44); ys.push(a[1]); }
      const box = [Math.max(Math.min(...xs) - 34, VIEW.x), Math.max(Math.min(...ys) - 34, VIEW.y), Math.min(Math.max(...xs) + 80, VIEW.x + VIEW.w), VIEW.y + VIEW.h];
      if (box[0] >= box[2] || box[1] >= box[3]) continue;
      // Each key's light belongs to the hand on it, so it is drawn once.
      const mine = lights.map((l, k) => (glows.slice(-2)[k]?.side === hand.side ? l : [0, 0, 0, 0]));
      for (const l of mine) if (l[2] > 0.01) { box[0] = Math.min(box[0], l[0] - 130); box[1] = Math.min(box[1], l[1] - 130); box[2] = Math.max(box[2], l[0] + 130); }
      gl.uniform4f(U.box, ...box);
      gl.uniform4fv(U.J, joints);
      gl.uniform3fv(U.N, backs);
      gl.uniform4fv(U.C, palm.flat());
      gl.uniform4fv(U.arm, arms.flat());
      gl.uniform4fv(U.glow, mine.flat());
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    }
  }

  // `awake` says whether there is anything to animate; the loop stops itself when there is not.
  let frame = 0, last = 0, slow = 0, awake = () => true;
  function tick(now) {
    if (!awake()) { frame = 0; return; }
    frame = requestAnimationFrame(tick);
    const gap = last ? now - last : 16;
    last = now;
    // Two dozen slow frames in a row: draw fewer pixels.
    slow = gap > 26 && gap < 400 ? slow + 1 : Math.max(slow - 2, 0);
    if (slow > 24 && quality > 0.45) { quality *= 0.72; slow = 0; }
    let dt = Math.min(gap, 50) / 1000;
    while (dt > 0) { step(Math.min(dt, 0.004)); dt -= 0.004; }
    draw();
  }

  const [right, left] = hands;
  const free = (hand) => { hand.keys.fill(null); hand.press.fill(0); };

  return {
    draw,
    /** Animate for as long as `check` holds. */
    wake(check) { awake = check; if (!frame && !lost) { last = 0; frame = requestAnimationFrame(tick); } },
    /** Jump to the pose with no motion, for a still picture. */
    settle() { settle(); draw(); },
    /** side: "left" or "right". keys: { finger: [x, y] }, thumb is 0 and the little finger 4. */
    place(side, x, y, turn, keys = {}) {
      const hand = side === "left" ? left : right;
      free(hand);
      hand.home = [x, y, turn];
      hand.wristTo = [x, y, turn];
      for (const [i, key] of Object.entries(keys)) hand.keys[i] = key;
    },
    /** Send one finger to a key; the wrist follows by `dx, dy`. */
    reach(side, finger, key, dx = 0, dy = 0) {
      const hand = side === "left" ? left : right;
      hand.keys[finger] = key;
      hand.wristTo = [hand.home[0] + dx, hand.home[1] + dy, hand.home[2]];
    },
    press(side, finger, on, light = false) {
      const hand = side === "left" ? left : right;
      hand.press[finger] = on ? 1 : 0;
      if (on && light && hand.keys[finger]) { const [x, y] = hand.keys[finger]; glows.push({ x, y, at: clock, held: true, side: hand.side, finger }); if (glows.length > 6) glows.shift(); }
      if (!on) for (const g of glows) if (g.held && g.side === hand.side && g.finger === finger) { g.held = false; g.off = clock; }
    },
  };
}
