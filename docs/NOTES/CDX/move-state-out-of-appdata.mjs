#!/usr/bin/env node
// Moves the state of Neovim and testing.nvim out of AppData, once (setup-claude-code.ps1 sets the variables).
//
//   node move-state-out-of-appdata.mjs [--dry-run] [--to=<state home>] [--metrics-to=<file>]
//
// The Claude desktop app (MSIX) redirects new files its sessions write below %LOCALAPPDATA% into its own folder
// (Packages\Claude_<id>\LocalCache\Local); programs outside it never see them, and a session no longer sees later
// writes from outside to a file it has written once. So there are up to three views of %LOCALAPPDATA%\nvim-data:
// the real one (read through \\localhost\<drive>$, which the redirection leaves alone), the redirected one of the
// app, and the merged one a session sees. This copies, per file, the newest of them to
// <state home>\nvim-data (XDG_STATE_HOME, default %USERPROFILE%\.local\state), and never over a newer file there:
// it can run again (after the app and the hub were restarted with the new variables, to take what was written in
// between). Nothing is deleted.
//
// Left out: the data of Neovim that stays where it is (lazy, mason, site: stdpath('data') is not moved), swap files
// of running editors, the locks of running suites and the traces of runs.
//
// The metrics of testing.nvim (%LOCALAPPDATA%\testing\metrics.jsonl, one line per heavy run) are joined from all
// views into TESTING_METRICS_FILE (default %USERPROFILE%\.local\share\testing\metrics.jsonl): every line once, by
// their time.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const args = process.argv.slice(2);
const opt = (name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
const dryRun = args.includes('--dry-run');
if (args.some((a) => !/^--(dry-run|to=.+|metrics-to=.+)$/.test(a))) {
  console.error('usage: node move-state-out-of-appdata.mjs [--dry-run] [--to=<state home>] [--metrics-to=<file>]');
  process.exit(2);
}

const local = process.env.LOCALAPPDATA;
if (process.platform !== 'win32' || !local) {
  console.log('nothing to do: not Windows, or no LOCALAPPDATA');
  process.exit(0);
}
const home = os.homedir();
const appName = `${process.env.NVIM_APPNAME || 'nvim'}-data`;
const stateHome = path.resolve(opt('to') || process.env.XDG_STATE_HOME || path.join(home, '.local', 'state'));
const metricsTo = path.resolve(
  opt('metrics-to') || process.env.TESTING_METRICS_FILE || path.join(home, '.local', 'share', 'testing', 'metrics.jsonl'),
);
const inAppData = (p) => path.resolve(p).toLowerCase().startsWith(path.resolve(local).toLowerCase() + path.sep);
if (inAppData(stateHome) || inAppData(metricsTo)) {
  console.error(`error: the target is inside ${local}, which is what this moves away from`);
  process.exit(2);
}

/** The views of a folder below %LOCALAPPDATA%: merged (as this process sees it), real, redirected by the app. */
function views(rel) {
  const out = [path.join(local, rel)];
  const m = /^([A-Za-z]):\\(.*)$/.exec(path.resolve(local));
  if (m) out.push(`\\\\localhost\\${m[1].toLowerCase()}$\\${m[2]}\\${rel}`);
  const packages = path.join(local, 'Packages');
  let names = [];
  try {
    names = fs.readdirSync(packages).filter((n) => /^Claude_/i.test(n));
  } catch {
    // no Packages folder: no app that redirects
  }
  for (const n of names) out.push(path.join(packages, n, 'LocalCache', 'Local', rel));
  return out.filter((p) => fs.existsSync(p));
}

const SKIP_TOP = new Set(['lazy', 'mason', 'site', 'swap', 'testing-traces']);
const skipTop = (name) => SKIP_TOP.has(name.toLowerCase()) || /^suite-lock-/i.test(name);

/** Every file below root, as relative path -> { file, mtimeMs }. */
function walk(root, into) {
  const stack = [''];
  while (stack.length) {
    const rel = stack.pop();
    let entries;
    try {
      entries = fs.readdirSync(path.join(root, rel), { withFileTypes: true });
    } catch {
      continue;
    }
    for (const e of entries) {
      const r = rel ? path.join(rel, e.name) : e.name;
      if (!rel && skipTop(e.name)) continue;
      if (e.isSymbolicLink()) continue;
      if (e.isDirectory()) {
        stack.push(r);
      } else if (e.isFile()) {
        let st;
        try {
          st = fs.statSync(path.join(root, r));
        } catch {
          continue;
        }
        const seen = into.get(r);
        if (!seen || st.mtimeMs > seen.mtimeMs) into.set(r, { file: path.join(root, r), mtimeMs: st.mtimeMs });
      }
    }
  }
}

// --- the state folder of Neovim ---
const sources = views(appName);
const dest = path.join(stateHome, appName);
const newest = new Map();
for (const s of sources) walk(s, newest);
let copied = 0;
let kept = 0;
let failed = 0;
const perTop = new Map();
for (const [rel, src] of newest) {
  const to = path.join(dest, rel);
  let destTime = -1;
  try {
    destTime = fs.statSync(to).mtimeMs;
  } catch {
    // not there yet
  }
  // whole milliseconds: utimes sets no finer time than that, a copy would look older than its source forever
  if (Math.floor(destTime) >= Math.floor(src.mtimeMs)) {
    kept += 1;
    continue;
  }
  const top = rel.split(path.sep)[0];
  perTop.set(top, (perTop.get(top) || 0) + 1);
  if (dryRun) {
    copied += 1;
    continue;
  }
  try {
    fs.mkdirSync(path.dirname(to), { recursive: true });
    fs.copyFileSync(src.file, to);
    const t = new Date(src.mtimeMs);
    fs.utimesSync(to, t, t);
    copied += 1;
  } catch (err) {
    failed += 1;
    console.error(`  could not copy ${rel}: ${err.code || err.message}`);
  }
}
console.log(`state: ${sources.length} view(s) of ${appName} -> ${dest}`);
for (const s of sources) console.log(`  from ${s}`);
console.log(
  `  ${dryRun ? 'would copy' : 'copied'} ${copied}, already current ${kept}${failed ? `, failed ${failed}` : ''}`,
);
for (const [top, n] of [...perTop].sort((a, b) => b[1] - a[1]).slice(0, 12)) console.log(`    ${top}: ${n}`);

// --- the metrics of testing.nvim ---
const metricSources = views(path.join('testing', 'metrics.jsonl'));
if (fs.existsSync(metricsTo)) metricSources.push(metricsTo);
const lines = new Map();
for (const f of metricSources) {
  for (const line of fs.readFileSync(f, 'utf8').split(/\r?\n/)) {
    if (!line.trim() || lines.has(line)) continue;
    let ts = '';
    try {
      ts = String(JSON.parse(line).ts || '');
    } catch {
      // a line that is not JSON keeps its place at the start
    }
    lines.set(line, ts);
  }
}
const joined = [...lines].sort((a, b) => (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0)).map(([l]) => l);
console.log(`metrics: ${metricSources.length} file(s) -> ${metricsTo}: ${joined.length} line(s)`);
if (!dryRun && joined.length) {
  fs.mkdirSync(path.dirname(metricsTo), { recursive: true });
  const tmp = `${metricsTo}.move-${process.pid}`;
  fs.writeFileSync(tmp, `${joined.join('\n')}\n`);
  fs.renameSync(tmp, metricsTo);
}
process.exit(failed ? 1 : 0);
