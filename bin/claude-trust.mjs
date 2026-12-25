#!/usr/bin/env node
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';

const FLAGS = {
  hasTrustDialogAccepted: true,
  hasClaudeMdExternalIncludesApproved: true,
  hasClaudeMdExternalIncludesWarningShown: true,
};

const home = os.homedir();
const files = [path.join(home, '.claude.json'), path.join(home, '.claude1/.claude.json')];
const folders = new Set();
for (const arg of process.argv.length > 2 ? process.argv.slice(2) : [process.cwd()]) {
  if (!fs.existsSync(arg)) continue;
  const folder = fs.realpathSync(arg);
  folders.add(folder);
  const top = spawnSync('git', ['-C', folder, 'rev-parse', '--show-toplevel'], { encoding: 'utf8' });
  if (top.status === 0) folders.add(top.stdout.trim());
}

for (const file of files) {
  if (!fs.existsSync(file)) continue;
  try {
    const data = JSON.parse(fs.readFileSync(file, 'utf8'));
    data.projects ??= {};
    let changed = false;
    for (const folder of folders) {
      const project = (data.projects[folder] ??= {});
      for (const [key, value] of Object.entries(FLAGS)) {
        if (project[key] === value) continue;
        project[key] = value;
        changed = true;
      }
    }
    if (!changed) continue;
    const temp = `${file}.trust-${process.pid}`;
    fs.writeFileSync(temp, JSON.stringify(data, null, 2), { mode: 0o600 });
    fs.renameSync(temp, file);
  } catch (error) {
    console.error(`claude-trust: ${file}: ${error.message}`);
  }
}
