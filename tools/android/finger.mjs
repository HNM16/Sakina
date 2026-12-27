#!/usr/bin/env node
/**
 * A finger on the emulator's screen, in its own pixels.
 *
 *   node tools/android/finger.mjs tap <x> <y>
 *   node tools/android/finger.mjs swipe <x1> <y1> <x2> <y2> <milliseconds>
 *
 * `adb shell input tap` is not the same: Android does not say that it was a
 * finger, and Flutter then closes the keyboard at every tap beside the field.
 */
import { readFileSync } from "node:fs";
import { connect } from "node:net";
import { homedir } from "node:os";
import { join } from "node:path";
import { setTimeout as wait } from "node:timers/promises";

const [what, ...rest] = process.argv.slice(2);
const at = rest.map(Number);
if (!((what === "tap" && at.length === 2) || (what === "swipe" && at.length === 5)) || at.some(Number.isNaN)) {
  console.error("usage: finger.mjs tap <x> <y> | swipe <x1> <y1> <x2> <y2> <milliseconds>");
  process.exit(2);
}

const socket = connect(Number(process.env.EMULATOR_PORT ?? 5554), "127.0.0.1");
let heard = "";
let answered = null;
const listen = () => {
  if (!answered || !/(^|\n)(OK|KO.*)\r?\n$/.test(heard)) return;
  const [done, failed] = answered;
  const text = heard;
  answered = null;
  heard = "";
  /(^|\n)KO/.test(text) ? failed(new Error(text.trim())) : done();
};
socket.on("data", (data) => { heard += data; listen(); });
const answer = () => new Promise((done, failed) => { answered = [done, failed]; listen(); });
const say = (line) => { const told = answer(); socket.write(`${line}\n`); return told; };
const finger = (x, y, down) => say(`event mouse ${Math.round(x)} ${Math.round(y)} 0 ${down ? 1 : 0}`);

socket.on("error", (error) => { console.error(`no emulator answers: ${error.message}`); process.exit(1); });
await answer();
await say(`auth ${readFileSync(join(homedir(), ".emulator_console_auth_token"), "utf8").trim()}`);

if (what === "tap") {
  await finger(at[0], at[1], true);
  await wait(80);
  await finger(at[0], at[1], false);
} else {
  const [x1, y1, x2, y2, time] = at;
  const steps = Math.max(4, Math.round(time / 16));
  await finger(x1, y1, true);
  for (let i = 1; i <= steps; i += 1) {
    await wait(time / steps);
    await finger(x1 + ((x2 - x1) * i) / steps, y1 + ((y2 - y1) * i) / steps, true);
  }
  await finger(x2, y2, false);
}
socket.end();
