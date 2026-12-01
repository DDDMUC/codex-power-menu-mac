#!/usr/bin/env node
import { spawnSync } from 'node:child_process'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const packageRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const action = process.argv[2] ?? 'help'

if (process.platform !== 'darwin') {
  console.error('Codex Power Menu for macOS can only be installed on macOS.')
  process.exit(1)
}

function runScript(script) {
  const result = spawnSync('/bin/sh', [path.join(packageRoot, script)], { stdio: 'inherit' })
  if (result.error) {
    console.error(result.error.message)
    process.exit(1)
  }
  if (result.status !== 0) process.exit(result.status ?? 1)
}

switch (action) {
  case 'install':
    runScript('install-local.sh')
    runScript('build-app.sh')
    break
  case 'plugin':
    runScript('install-local.sh')
    break
  case 'app':
    runScript('build-app.sh')
    break
  case 'help':
  case '--help':
  case '-h':
    console.log(`Codex Power Menu for macOS\n\nUsage:\n  codex-power-menu-mac install   Install the local Codex plugin and build the menu bar app\n  codex-power-menu-mac plugin    Install or update only the local Codex plugin\n  codex-power-menu-mac app       Build or update only the menu bar app\n`)
    break
  default:
    console.error(`Unknown command: ${action}`)
    console.error('Run codex-power-menu-mac --help for usage.')
    process.exit(2)
}
