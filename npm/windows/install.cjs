#!/usr/bin/env node
// Installs the Reins that is in this package, with the same installer as the one-line command.
const { spawnSync } = require('node:child_process');
const { join } = require('node:path');

if (process.platform !== 'win32') {
  console.error('This package is for Windows. The commands for Mac and Linux are at https://github.com/toakshh/reins#install');
  process.exit(1);
}
// Without the module folders of a newer PowerShell this may have been started from, which the older one cannot use.
const { PSModulePath, ...env } = process.env;
const run = spawnSync('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', join(__dirname, 'install.ps1')], {
  stdio: 'inherit', env: { ...env, REINS_PACKAGE: join(__dirname, 'reins-windows-x64.zip') },
});
if (run.error) console.error(`PowerShell did not start: ${run.error.message}`);
process.exit(run.status ?? 1);
