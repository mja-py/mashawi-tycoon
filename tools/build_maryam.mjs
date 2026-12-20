// Builds assets/models/crew/maryam.glb: the approved Maryam (raw/maryam-teen, modelled and rigged by
// Meshy from the approved concept) with the game's own clips.
//
//   cd tools && node build_maryam.mjs [--check]
//
// The mesh, skin weights and face are the rigged source, untouched (tangents dropped, the texture resized
// to a 1024 px PNG with her skin graded to the concept's tone). The clips are the approved abaya guest's (assets/models/customers/creek-abaya.glb, already
// calmed and made seamless by build_cast_clips.mjs), retargeted joint by joint: both rigs are Meshy's
// 24-joint skeleton, but each one's rest pose is its own model's A-pose, so rotations cannot be copied.
// For every joint the source's world-space turn away from its rest pose is applied to Maryam's rest pose
// after that rest pose has been lined up with the source's (bone direction to bone direction), and the
// hips' travel is scaled by hip height. Run `Godot --headless --path . --import` afterwards.
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NodeIO } from '@gltf-transform/core';
import { prune } from '@gltf-transform/functions';
import sharp from 'sharp';

const project = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const check = process.argv.includes('--check');
const SOURCE = path.join(project, 'raw/maryam-teen/maryam-rigged.glb');
const CLIPS = path.join(project, 'assets/models/customers/creek-abaya.glb');
const OUT = path.join(project, 'assets/models/crew/maryam.glb');
const PICTURE = path.join(project, 'assets/models/crew/maryam_Image_0.png');
const FPS = 15, TEXTURE = 1024;   // Godot imports the cast's clips at 15 keys a second
const CHILD = { Hips: 'Spine02', Spine02: 'Spine01', Spine01: 'Spine', Spine: 'neck', neck: 'Head', Head: 'head_end' };
for (const s of ['Left', 'Right']) Object.assign(CHILD, { [s + 'Shoulder']: s + 'Arm', [s + 'Arm']: s + 'ForeArm', [s + 'ForeArm']: s + 'Hand', [s + 'UpLeg']: s + 'Leg', [s + 'Leg']: s + 'Foot', [s + 'Foot']: s + 'ToeBase' });

const dot = (a, b) => a.reduce((s, x, i) => s + x * b[i], 0);
const norm = q => { const l = Math.hypot(...q); return q.map(x => x / l); };
const sub = (a, b) => a.map((x, i) => x - b[i]);
const add = (a, b) => a.map((x, i) => x + b[i]);
const mul = (a, s) => a.map(x => x * s);
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const qmul = (a, b) => [
  a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
  a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
  a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
  a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const inv = q => [-q[0], -q[1], -q[2], q[3]];
const rotate = (q, v) => qmul(qmul(q, [...v, 0]), inv(q)).slice(0, 3);
const angle = (a, b) => 2 * Math.acos(Math.min(1, Math.abs(dot(norm(a), norm(b))))) * 180 / Math.PI;
function slerp(a, b, u) {
  let d = dot(a, b); if (d < 0) { b = b.map(x => -x); d = -d; }
  if (d > 0.9995) return norm(a.map((x, i) => x + (b[i] - x) * u));
  const th = Math.acos(d), s = Math.sin(th);
  return a.map((x, i) => (x * Math.sin((1 - u) * th) + b[i] * Math.sin(u * th)) / s);
}
// the shortest turn that takes direction a onto direction b
function arc(a, b) {
  a = norm(a); b = norm(b);
  const d = dot(a, b);
  if (d > 0.999999) return [0, 0, 0, 1];
  assert(d > -0.99, 'opposite bone directions');
  return norm([...cross(a, b), 1 + d]);
}

const io = new NodeIO();
// A rig as plain data: joints in skin order with parent names, rest pose, and rest world pose.
function rig(doc) {
  const skin = doc.getRoot().listSkins()[0];
  const joints = skin.listJoints();
  const names = joints.map(j => j.getName());
  const out = { names, node: {}, parent: {}, t: {}, r: {}, wr: {}, wp: {} };
  for (const j of joints) {
    const n = j.getName(), p = j.getParentNode();
    out.node[n] = j; out.parent[n] = p && names.includes(p.getName()) ? p.getName() : null;
    out.t[n] = j.getTranslation(); out.r[n] = norm(j.getRotation());
    assert(j.getScale().every(x => Math.abs(x - 1) < 1e-4), n + ' is scaled');
  }
  for (const n of names) {   // skin order lists parents first
    const p = out.parent[n];
    out.wr[n] = p ? qmul(out.wr[p], out.r[n]) : out.r[n];
    out.wp[n] = p ? add(out.wp[p], rotate(out.wr[p], out.t[n])) : out.t[n];
  }
  return out;
}

const src = await io.read(CLIPS), dst = await io.read(SOURCE);
const S = rig(src), T = rig(dst);
assert.deepEqual(S.names, T.names, 'the two rigs must share Meshy\'s joint list');
assert(S.names.every((n, i) => !S.parent[n] || S.names.indexOf(S.parent[n]) < i), 'parents first');

// Maryam's rest pose lined up with the source's: the world rotation each joint would have if her bones
// pointed where the source's point at rest. Leaf joints follow their parent.
const aligned = {};
const fit = {};
for (const n of T.names) {
  const c = CHILD[n];
  fit[n] = c ? arc(sub(T.wp[c], T.wp[n]), sub(S.wp[c], S.wp[n])) : fit[T.parent[n]];
  aligned[n] = qmul(fit[n], T.wr[n]);
}
// Hands: a bone direction says nothing about which way a palm faces, and Maryam was modelled with her
// palms turned forward. Read each hand's own shape (fingers = longest axis, palm = flattest axis) on both
// models and line up the whole hand, so her palms rest where the source's do.
function eigen(m) {   // symmetric 3x3, Jacobi; returns unit axes sorted by spread, widest first
  const a = m.map(r => r.slice()), v = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
  for (let sweep = 0; sweep < 40; sweep++) for (const [p, q] of [[0, 1], [0, 2], [1, 2]]) {
    if (Math.abs(a[p][q]) < 1e-14) continue;
    const th = 0.5 * Math.atan2(2 * a[p][q], a[q][q] - a[p][p]), c = Math.cos(th), sn = Math.sin(th);
    for (let k = 0; k < 3; k++) { const x = a[k][p], y = a[k][q]; a[k][p] = c * x - sn * y; a[k][q] = sn * x + c * y; }
    for (let k = 0; k < 3; k++) { const x = a[p][k], y = a[q][k]; a[p][k] = c * x - sn * y; a[q][k] = sn * x + c * y; }
    for (let k = 0; k < 3; k++) { const x = v[k][p], y = v[k][q]; v[k][p] = c * x - sn * y; v[k][q] = sn * x + c * y; }
  }
  return [0, 1, 2].sort((i, j) => a[j][j] - a[i][i]).map(i => [v[0][i], v[1][i], v[2][i]]);
}
function hand(doc, R, side) {
  const prim = doc.getRoot().listMeshes()[0].listPrimitives()[0];
  const pos = prim.getAttribute('POSITION'), joints = prim.getAttribute('JOINTS_0'), weights = prim.getAttribute('WEIGHTS_0');
  const own = (name) => {
    const id = R.names.indexOf(name), pts = [];
    for (let i = 0; i < pos.getCount(); i++) { const j = joints.getElement(i, []), w = weights.getElement(i, []); let sum = 0; for (let k = 0; k < 4; k++) if (j[k] === id) sum += w[k]; if (sum > 0.6) pts.push(pos.getElement(i, [])); }
    assert(pts.length > 12, name + ' has too few vertices of its own');
    return { pts, mid: mul(pts.reduce(add), 1 / pts.length) };
  };
  const h = own(side + 'Hand'), arm = own(side + 'ForeArm');
  const cov = [[0, 0, 0], [0, 0, 0], [0, 0, 0]];
  for (const p of h.pts) { const d = sub(p, h.mid); for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) cov[i][j] += d[i] * d[j]; }
  const [long, , flat] = eigen(cov);
  const fingers = dot(long, sub(h.mid, arm.mid)) < 0 ? mul(long, -1) : long;
  return { fingers, palm: norm(sub(flat, mul(fingers, dot(flat, fingers)))) };
}
const frame = (f, n) => { const b = cross(f, n); return [f, n, b]; };   // three unit axes
function between(from, to) {   // the rotation that carries one frame of axes onto another
  const m = [[0, 0, 0], [0, 0, 0], [0, 0, 0]];
  for (let k = 0; k < 3; k++) for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) m[i][j] += to[k][i] * from[k][j];
  const tr = m[0][0] + m[1][1] + m[2][2];
  if (tr > 0) { const s2 = Math.sqrt(tr + 1) * 2; return norm([(m[2][1] - m[1][2]) / s2, (m[0][2] - m[2][0]) / s2, (m[1][0] - m[0][1]) / s2, s2 / 4]); }
  const i = m[0][0] > m[1][1] && m[0][0] > m[2][2] ? 0 : m[1][1] > m[2][2] ? 1 : 2, j = (i + 1) % 3, k = (i + 2) % 3;
  const s2 = Math.sqrt(1 + m[i][i] - m[j][j] - m[k][k]) * 2, q = [0, 0, 0, 0];
  q[i] = s2 / 4; q[j] = (m[j][i] + m[i][j]) / s2; q[k] = (m[k][i] + m[i][k]) / s2; q[3] = (m[k][j] - m[j][k]) / s2;
  return norm(q);
}
// the source's first idle frame, to know which side of its hand is the palm: standing at ease, palms face the body
const idleClip = src.getRoot().listAnimations().find(a => a.getName() === 'idle');
const idleRot = {};
for (const ch of idleClip.listChannels()) if (ch.getTargetPath() === 'rotation') idleRot[ch.getTargetNode().getName()] = norm(ch.getSampler().getOutput().getElement(0, []));
const idleWorld = {};
for (const n of S.names) { const p = S.parent[n], l = idleRot[n] || S.r[n]; idleWorld[n] = p ? qmul(idleWorld[p], l) : l; }
const handNote = [];
for (const side of ['Left', 'Right']) {
  const n = side + 'Hand', inward = side === 'Left' ? -1 : 1;   // the left arm is on +X
  const hs = hand(src, S, side), ht = hand(dst, T, side);
  const atEase = rotate(qmul(idleWorld[n], inv(S.wr[n])), hs.palm);
  assert(Math.abs(atEase[0]) > 0.3, n + ': cannot tell the source palm from the back of the hand');
  if (atEase[0] * inward < 0) hs.palm = mul(hs.palm, -1);
  assert(Math.abs(ht.palm[2]) > 0.5, n + ': Maryam\'s palm is expected to face forward at rest');
  if (ht.palm[2] < 0) ht.palm = mul(ht.palm, -1);
  fit[n] = between(frame(ht.fingers, ht.palm), frame(hs.fingers, hs.palm));
  aligned[n] = qmul(fit[n], T.wr[n]);
  handNote.push(`${n}: turned ${angle(fit[n], fit[side + 'ForeArm']).toFixed(0)} deg at the wrist to match the source's palm`);
}
const hipScale = T.t.Hips[1] / S.t.Hips[1];

// ---------------------------------------------------------------------------------------------------
// Fingers. Meshy's 24-joint skeleton stops at the wrist, so each hand was one stiff paddle with the
// fingers splayed as modelled. Every hand gets three more joints, read from its own shape: the four
// fingers as one chain bending at the knuckles (Fingers1) and half way along (Fingers2), and the thumb.
// The finger vertices take their weight from the hand's along a soft ramp, so a bend reads as a curl,
// not a hinge. Standing they rest gently curled; when an arm reaches out the hand opens.
const smooth = (a, b, x) => { const u = Math.min(1, Math.max(0, (x - a) / (b - a))); return u * u * (3 - 2 * u); };
const apply = (m, p) => [0, 1, 2].map(r => m[r] * p[0] + m[4 + r] * p[1] + m[8 + r] * p[2] + m[12 + r]);
const turnBy = (m, v) => norm([0, 1, 2].map(r => m[r] * v[0] + m[4 + r] * v[1] + m[8 + r] * v[2]));
function invert(m) {   // a rigid transform with uniform scale, column-major
  const s2 = m[0] * m[0] + m[1] * m[1] + m[2] * m[2], o = new Array(16).fill(0);
  for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) o[c * 4 + r] = m[r * 4 + c] / s2;
  for (let r = 0; r < 3; r++) o[12 + r] = -(o[r] * m[12] + o[4 + r] * m[13] + o[8 + r] * m[14]);
  o[15] = 1; return o;
}
const CURL = {   // degrees: [standing at ease, hand held out open]
  Fingers1: [24, 5], Fingers2: [30, 7], Thumb: [16, 4] };
const skinT = dst.getRoot().listSkins()[0];
const prim0 = dst.getRoot().listMeshes()[0].listPrimitives()[0];
const POS = prim0.getAttribute('POSITION'), JNT = prim0.getAttribute('JOINTS_0'), WGT = prim0.getAttribute('WEIGHTS_0');
const ibmT = skinT.getInverseBindMatrices();
const fingers = {};   // side -> { nodes, axis (hand-local), report }
const extraIbm = [];
for (const side of ['Left', 'Right']) {
  const n = side + 'Hand', id = T.names.indexOf(n), ibm = ibmT.getElement(id, []);
  const wrist = apply(invert(ibm), [0, 0, 0]);
  const ht = hand(dst, T, side), f = ht.fingers, palm = ht.palm[2] < 0 ? mul(ht.palm, -1) : ht.palm, across = cross(palm, f);
  // the hand's own vertices in its frame: along the fingers, across the palm, out of the palm
  const own = [];
  for (let i = 0; i < POS.getCount(); i++) {
    const j = JNT.getElement(i, []), w = WGT.getElement(i, []);
    let h = 0; for (let k = 0; k < 4; k++) if (j[k] === id) h += w[k];
    if (h <= 0) continue;
    const d = sub(POS.getElement(i, []), wrist);
    own.push({ i, h, x: dot(d, f), y: dot(d, across) });
  }
  const tip = Math.max(...own.map(v => v.x));
  const knuckle = 0.54 * tip, mid = knuckle + 0.45 * (tip - knuckle);
  // the thumb is the side that sticks out beside the palm
  const band = own.filter(v => v.h > 0.6 && v.x > 0.35 * tip && v.x < 0.72 * tip);
  const thumbSide = Math.max(...band.map(v => v.y)) > -Math.min(...band.map(v => v.y)) ? 1 : -1;
  const edge = Math.max(...own.filter(v => v.h > 0.6 && v.x > 0.22 * tip && v.x < 0.34 * tip).map(v => thumbSide * v.y));
  const thumbBase = add(wrist, add(mul(f, 0.36 * tip), mul(across, thumbSide * edge)));
  // joints: positions in the hand joint's own space, rest rotation none (so they share its axes)
  const local = p => apply(ibm, p);
  const k1 = local(add(wrist, mul(f, knuckle))), k2 = local(add(wrist, mul(f, mid))), th = local(thumbBase);
  const node = (name, parent, t) => { const x = dst.createNode(side + name).setTranslation(t); parent.addChild(x); skinT.addJoint(x); return x; };
  const f1 = node('Fingers1', T.node[n], k1), f2 = node('Fingers2', f1, sub(k2, k1)), thumb = node('Thumb', T.node[n], th);
  const shift = t => { const m = ibm.slice(); for (let r = 0; r < 3; r++) m[12 + r] -= t[r]; return m; };   // T(-t) x the hand's
  extraIbm.push(shift(k1), shift(k2), shift(th));
  // the bend axes, in the hand's own space: fingers fold toward the palm; the thumb toward the palm and
  // across it, about its own direction
  const tdir = norm(add(f, mul(across, thumbSide * 0.7)));
  const axis = { Fingers1: turnBy(ibm, cross(f, palm)), Fingers2: turnBy(ibm, cross(f, palm)), Thumb: turnBy(ibm, norm(add(cross(tdir, palm), mul(f, -thumbSide * 0.35)))) };
  // weights: the hand's share of each vertex passes to the finger joints along soft ramps
  const ids = { F1: T.names.length + extraIbm.length - 3, F2: T.names.length + extraIbm.length - 2, TH: T.names.length + extraIbm.length - 1 };
  let moved = 0;
  for (const v of own) {
    const tm = smooth(0, 0.008, thumbSide * v.y - edge) * smooth(0.30 * tip, 0.40 * tip, v.x) * (1 - smooth(0.80 * tip, 0.86 * tip, v.x));
    const r1 = smooth(knuckle - 0.012, knuckle + 0.008, v.x) * (1 - tm), r2 = smooth(mid - 0.008, mid + 0.008, v.x);
    if (tm + r1 < 1e-3) continue;
    const j = JNT.getElement(v.i, []), w = WGT.getElement(v.i, []);
    const inf = new Map();
    for (let k = 0; k < 4; k++) if (w[k] > 0) inf.set(j[k], (inf.get(j[k]) || 0) + w[k]);
    inf.set(id, v.h * (1 - r1 - tm));
    inf.set(ids.F1, v.h * r1 * (1 - r2)); inf.set(ids.F2, v.h * r1 * r2); inf.set(ids.TH, v.h * tm);
    const top = [...inf.entries()].filter(e => e[1] > 1e-4).sort((a, b) => b[1] - a[1]).slice(0, 4);
    const sum = top.reduce((s2, e) => s2 + e[1], 0);
    const jj = [0, 0, 0, 0], ww = [0, 0, 0, 0];
    top.forEach((e, k) => { jj[k] = e[0]; ww[k] = e[1] / sum; });
    JNT.setElement(v.i, jj); WGT.setElement(v.i, ww); moved++;
  }
  fingers[side] = { nodes: { Fingers1: f1, Fingers2: f2, Thumb: thumb }, axis };
  handNote.push(`${side} fingers: ${moved} vertices, knuckles ${(knuckle * 100).toFixed(1)} cm and ${(mid * 100).toFixed(1)} cm from the wrist, tips ${(tip * 100).toFixed(1)} cm, thumb on the ${thumbSide > 0 ? '+' : '-'} side`);
}
{ // the skin's inverse bind matrices, with the six new joints at the end
  const all = new Float32Array((T.names.length + extraIbm.length) * 16);
  all.set(ibmT.getArray().slice(0, T.names.length * 16));
  extraIbm.forEach((m, k) => all.set(m, (T.names.length + k) * 16));
  ibmT.setArray(all);
  if (JNT.getArray() instanceof Uint8Array) assert(T.names.length + extraIbm.length < 256);
}
// how far an arm reaches out, from the source's pose: the forearm's turn away from standing at ease
const easeDir = {};
for (const side of ['Left', 'Right']) easeDir[side] = norm(rotate(idleWorld[side + 'ForeArm'], S.t[side + 'Hand']));
const reach = (ws, side) => angle([0, 0, 0, 1], arc(easeDir[side], rotate(ws[side + 'ForeArm'], S.t[side + 'Hand'])));
// A wrist twist bends only the ring of vertices between forearm and hand, and the sleeve's cuff
// caved in. Most of the twist (about the forearm's own axis) moves to the forearm, which turns the
// whole sleeve with it; the hand ends where it was.
const TWIST_SHARE = 0.6;
const qpow = (q, u) => slerp([0, 0, 0, 1], q, u);

// a sampler read at any time (the source clips are linear)
function reader(sampler, size) {
  assert(sampler.getInterpolation() !== 'CUBICSPLINE', 'cubic clips are not handled');
  const input = sampler.getInput(), output = sampler.getOutput(), step = sampler.getInterpolation() === 'STEP';
  const times = Array.from({ length: input.getCount() }, (_, i) => input.getElement(i, [])[0]);
  return t => {
    if (t <= times[0]) return output.getElement(0, []);
    const last = times.length - 1;
    if (t >= times[last]) return output.getElement(last, []);
    let i = 0; while (times[i + 1] < t) i++;
    const a = output.getElement(i, []), b = output.getElement(i + 1, []), u = (t - times[i]) / (times[i + 1] - times[i]);
    if (step) return a;
    return size === 4 ? slerp(norm(a), norm(b), u) : a.map((x, k) => x + (b[k] - x) * u);
  };
}

const buffer = dst.getRoot().listBuffers()[0];
for (const a of dst.getRoot().listAnimations()) {   // Meshy's one-frame rest clip
  for (const c of a.listChannels()) c.dispose();
  for (const s of a.listSamplers()) s.dispose();
  a.dispose();
}
const report = [];
for (const clip of src.getRoot().listAnimations()) {
  const rot = {}, hips = { read: null };
  let length = 0;
  for (const ch of clip.listChannels()) {
    const n = ch.getTargetNode().getName(), s = ch.getSampler(), input = s.getInput();
    if (!S.names.includes(n)) continue;
    length = Math.max(length, input.getElement(input.getCount() - 1, [])[0]);
    if (ch.getTargetPath() === 'rotation') rot[n] = reader(s, 4);
    if (ch.getTargetPath() === 'translation' && n === 'Hips') hips.read = reader(s, 3);
  }
  const count = Math.max(2, Math.round(length * FPS) + 1);
  const times = new Float32Array(count);
  const tracks = Object.fromEntries(T.names.map(n => [n, new Float32Array(count * 4)]));
  const travel = new Float32Array(count * 3);
  const before = {};
  const fingerTracks = {};
  for (const side of ['Left', 'Right']) for (const part of ['Fingers1', 'Fingers2', 'Thumb']) fingerTracks[side + part] = new Float32Array(count * 4);
  let twistMax = 0;
  for (let k = 0; k < count; k++) {
    const t = k === count - 1 ? length : k / FPS;   // the last key is the clip's own end, so loops still close
    times[k] = t;
    const ws = {}, wt = {};
    for (const n of T.names) {
      const p = S.parent[n];
      const local = rot[n] ? norm(rot[n](t)) : S.r[n];
      ws[n] = p ? qmul(ws[p], local) : local;
      const turn = qmul(ws[n], inv(S.wr[n]));          // how far the source joint has turned from rest, in the world
      wt[n] = norm(qmul(turn, aligned[n]));
      let q = p ? norm(qmul(inv(wt[p]), wt[n])) : wt[n];
      if (before[n] && dot(before[n], q) < 0) q = q.map(x => -x);
      before[n] = q;
      tracks[n].set(q, k * 4);
    }
    const h = hips.read ? hips.read(t) : S.t.Hips;
    travel.set(add(T.t.Hips, mul(sub(h, S.t.Hips), hipScale)), k * 3);
    for (const side of ['Left', 'Right']) {
      const fa = side + 'ForeArm', hn = side + 'Hand', a = norm(T.t[hn]);
      const qf = Array.from(tracks[fa].slice(k * 4, k * 4 + 4)), qh = Array.from(tracks[hn].slice(k * 4, k * 4 + 4));
      const d = qmul(qh, inv(T.r[hn])), along = dot(d.slice(0, 3), a);
      const tw = Math.hypot(along, d[3]) > 1e-6 ? norm([...mul(a, along), d[3]]) : [0, 0, 0, 1];
      const share = qpow(tw[3] < 0 ? tw.map(x => -x) : tw, TWIST_SHARE);
      let nf = norm(qmul(qf, share)), nh = norm(qmul(inv(share), qh));
      for (const [name, q] of [[fa, nf], [hn, nh]]) {
        const prev = k > 0 ? Array.from(tracks[name].slice((k - 1) * 4, k * 4)) : null;
        tracks[name].set(prev && dot(prev, q) < 0 ? q.map(x => -x) : q, k * 4);
      }
      twistMax = Math.max(twistMax, angle([0, 0, 0, 1], tw));
      const open = smooth(12, 40, reach(ws, side));
      for (const part of ['Fingers1', 'Fingers2', 'Thumb']) {
        const deg = CURL[part][0] + (CURL[part][1] - CURL[part][0]) * open, ax = fingers[side].axis[part];
        const half = deg * Math.PI / 360;
        fingerTracks[side + part].set([...mul(ax, Math.sin(half)), Math.cos(half)], k * 4);
      }
    }
  }
  const anim = dst.createAnimation(clip.getName());
  const input = dst.createAccessor().setType('SCALAR').setArray(times).setBuffer(buffer);
  const channel = (node, pathName, type, array) => {
    const sampler = dst.createAnimationSampler().setInput(input).setOutput(dst.createAccessor().setType(type).setArray(array).setBuffer(buffer)).setInterpolation('LINEAR');
    anim.addSampler(sampler).addChannel(dst.createAnimationChannel().setTargetNode(node).setTargetPath(pathName).setSampler(sampler));
  };
  for (const n of T.names) channel(T.node[n], 'rotation', 'VEC4', tracks[n]);
  channel(T.node.Hips, 'translation', 'VEC3', travel);
  // Fingers change slowly: every other key is enough (the last one kept, so loops close), and a hand
  // that never changes needs only its first and last. The key times are shared by all six joints.
  const keep = Array.from({ length: count }, (_, k) => k).filter(k => k % 2 === 0 || k === count - 1);
  let half = null, two = null;
  for (const side of ['Left', 'Right']) for (const part of ['Fingers1', 'Fingers2', 'Thumb']) {
    const arr = fingerTracks[side + part];
    const still = keep.every(k => angle(Array.from(arr.slice(0, 4)), Array.from(arr.slice(k * 4, k * 4 + 4))) < 0.05);
    const pick = still ? [0, 0] : keep;
    const out = new Float32Array(pick.length * 4);
    pick.forEach((k, i) => out.set(arr.slice(k * 4, k * 4 + 4), i * 4));
    if (still) two = two || dst.createAccessor().setType('SCALAR').setArray(new Float32Array([0, length])).setBuffer(buffer);
    else half = half || dst.createAccessor().setType('SCALAR').setArray(new Float32Array(keep.map(k => times[k]))).setBuffer(buffer);
    const sampler = dst.createAnimationSampler().setInput(still ? two : half).setOutput(dst.createAccessor().setType('VEC4').setArray(out).setBuffer(buffer)).setInterpolation('LINEAR');
    anim.addSampler(sampler).addChannel(dst.createAnimationChannel().setTargetNode(fingers[side].nodes[part]).setTargetPath('rotation').setSampler(sampler));
  }
  const seam = Math.max(...T.names.map(n => angle(Array.from(tracks[n].slice(0, 4)), Array.from(tracks[n].slice((count - 1) * 4)))));
  report.push(`${clip.getName().padEnd(10)} ${length.toFixed(2)} s, ${count} keys, first to last pose ${seam.toFixed(2)} deg, wrist twist up to ${twistMax.toFixed(0)} deg (${Math.round(TWIST_SHARE * 100)}% to the forearm)`);
}

// lighter mesh data and texture; the face is not repainted, only resized
let triangles = 0;
for (const mesh of dst.getRoot().listMeshes()) for (const prim of mesh.listPrimitives()) {
  const tangent = prim.getAttribute('TANGENT');
  if (tangent) { prim.setAttribute('TANGENT', null); if (!tangent.listParents().some(p => p !== dst.getRoot())) tangent.dispose(); }
  triangles += prim.getIndices().getCount() / 3;
}
// Meshy's de-lit texture left her skin much paler than the approved concept, and the game's daylight
// then bleaches it (the cast's skin sits near 186/114/76; hers came out 240/178/147). Grade the skin
// only, toward the concept's warm tan: a soft mask by colour (warm hue, some saturation, not dark), so
// the whites of her eyes, her irises, brows and the black cloth keep their painted values.
const SKIN = { deeper: 0.21, warmer: 0.48 };
let texture = null;
async function gradeSkin(image) {
  const { data, info } = await sharp(image).removeAlpha().raw().toBuffer({ resolveWithObject: true });
  const count = info.width * info.height, mask = Buffer.alloc(count);
  const step = (a, b, x) => { const u = Math.min(1, Math.max(0, (x - a) / (b - a))); return u * u * (3 - 2 * u); };
  for (let i = 0; i < count; i++) {
    const r = data[i * 3], g = data[i * 3 + 1], b = data[i * 3 + 2], max = Math.max(r, g, b), min = Math.min(r, g, b);
    if (max !== r || max === min) continue;
    const hue = 60 * (g - b) / (max - min), sat = (max - min) / max, val = max / 255;
    mask[i] = Math.round(255 * step(-4, 4, hue) * (1 - step(38, 46, hue)) * step(0.10, 0.20, sat) * (1 - step(0.70, 0.85, sat)) * step(0.42, 0.58, val));
  }
  const blurred = await sharp(mask, { raw: { width: info.width, height: info.height, channels: 1 } }).blur(1.6).raw().toBuffer({ resolveWithObject: true });
  const soft = blurred.data, stride = blurred.info.channels;
  assert(soft.length === count * stride && info.channels === 3);
  let graded = 0;
  for (let i = 0; i < count; i++) {
    const w = soft[i * stride] / 255;
    graded += w;
    if (w === 0) continue;
    const r = data[i * 3], g = data[i * 3 + 1], b = data[i * 3 + 2], max = Math.max(r, g, b);
    const gain = 1 - SKIN.deeper * w, sat = 1 + SKIN.warmer * w;   // darker, then pushed away from grey
    for (let k = 0; k < 3; k++) data[i * 3 + k] = Math.max(0, Math.min(255, Math.round((max - (max - data[i * 3 + k]) * sat) * gain)));
  }
  assert(graded / count > 0.02 && graded / count < 0.25, 'the skin mask covers ' + (100 * graded / count).toFixed(1) + '% of the texture');
  return sharp(data, { raw: { width: info.width, height: info.height, channels: 3 } });
}
for (const tex of dst.getRoot().listTextures()) {
  const png = await (await gradeSkin(Buffer.from(tex.getImage()))).resize(TEXTURE, TEXTURE, { kernel: 'lanczos3' }).png({ compressionLevel: 9, palette: true, colours: 256, dither: 0.6, effort: 10 }).toBuffer();
  tex.setImage(new Uint8Array(png)).setMimeType('image/png');
  texture = png;
}
for (const m of dst.getRoot().listMaterials()) m.setRoughnessFactor(0.88);   // the cast's own matte

// 16-bit indices (10 thousand vertices) and what is left unused removed
for (const mesh of dst.getRoot().listMeshes()) for (const prim of mesh.listPrimitives()) {
  const idx = prim.getIndices();
  if (prim.getAttribute('POSITION').getCount() < 65535 && !(idx.getArray() instanceof Uint16Array)) idx.setArray(new Uint16Array(idx.getArray()));
}
await dst.transform(prune());
const sizes = {};
for (const a of dst.getRoot().listAccessors()) { const use = a.listParents().map(p => p.propertyType).filter(t => t !== 'Root')[0] || 'none'; sizes[use] = (sizes[use] || 0) + a.getArray().byteLength; }
sizes.Texture = dst.getRoot().listTextures().reduce((n, t) => n + t.getImage().byteLength, 0);
console.log(Object.entries(sizes).map(([k, v]) => `${k} ${(v / 1e3).toFixed(0)} KB`).join(', '));
const bytes = await io.writeBinary(dst);
assert(bytes.byteLength <= 1500000, 'maryam.glb exceeds the cast budget of 1.5 MB: ' + bytes.byteLength);
for (const line of [...handNote, ...report]) console.log(line);
console.log(`maryam.glb: ${(bytes.byteLength / 1e6).toFixed(3)} MB, ${triangles} triangles, ${TEXTURE} px, hips ${hipScale.toFixed(3)} of the source's`);
if (check) {
  const have = await fs.readFile(OUT).catch(() => null);
  assert(have && Buffer.compare(Buffer.from(bytes), have) === 0, 'assets/models/crew/maryam.glb is not what this script builds');
  const picture = await fs.readFile(PICTURE).catch(() => null);
  assert(picture && Buffer.compare(texture, picture) === 0, 'assets/models/crew/maryam_Image_0.png is not the texture inside maryam.glb');
  console.log('maryam.glb is up to date');
} else {
  await fs.writeFile(OUT, bytes);
  // Godot copies the texture out of the model once and never again: keep that copy in step
  await fs.writeFile(PICTURE, texture);
}
