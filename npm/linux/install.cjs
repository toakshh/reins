#!/usr/bin/env node
// Installs Reins with the same installer as the one-line command.
const { spawnSync } = require('node:child_process');
const { existsSync } = require('node:fs');
const { join } = require('node:path');

if (process.platform !== 'linux') {
  console.error('This package is for Linux. The commands for Windows and Mac are at https://github.com/toakshh/reins#install');
  process.exit(1);
}
// When the Reins for this processor is not in here, the installer downloads it.
const here = join(__dirname, `reins-linux-${process.arch}.tar.gz`);
const run = spawnSync('sh', [join(__dirname, 'install.sh')], { stdio: 'inherit', env: { ...process.env, ...(existsSync(here) && { REINS_PACKAGE: here }) } });
if (run.error) console.error(`The installer did not start: ${run.error.message}`);
process.exit(run.status ?? 1);
