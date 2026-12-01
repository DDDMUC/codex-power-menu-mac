import { execFileSync, spawnSync } from 'node:child_process'
import { homedir } from 'node:os'
import path from 'node:path'
import fs from 'node:fs'

const BUNDLE_ID = 'com.openai.codex'
const ACTION_DELAY_MS = 5000
const QUIT_TIMEOUT_MS = 30000
const START_TIMEOUT_MS = 30000
const LOG_PATH = path.join(homedir(), 'Library', 'Logs', 'ChatGPTPowerMenu', 'helper.log')

function log(message) {
  try {
    fs.mkdirSync(path.dirname(LOG_PATH), { recursive: true })
    fs.appendFileSync(LOG_PATH, `[${new Date().toISOString()}] ${message}\n`, 'utf8')
  } catch {
    // Logging must never prevent an app action.
  }
}

function run(file, args, timeout = 5000) {
  return spawnSync(file, args, {
    encoding: 'utf8',
    timeout,
    stdio: ['ignore', 'pipe', 'pipe'],
    env: {
      HOME: homedir(),
      PATH: '/usr/bin:/bin:/usr/sbin:/sbin',
      LANG: process.env.LANG || 'en_US.UTF-8'
    }
  })
}

function runningPid() {
  try {
    const found = run('/usr/bin/lsappinfo', ['find', `bundleid=${BUNDLE_ID}`], 2000)
    if (found.status !== 0) return null
    const asnLine = found.stdout.split('\n').map((line) => line.trim()).find((line) => line.startsWith('ASN:'))
    if (!asnLine) return null
    const asn = asnLine.replace(/:\s*$/u, '')
    const info = run('/usr/bin/lsappinfo', ['info', '-only', 'pid', asn], 2000)
    if (info.status !== 0) return null
    const pid = Number.parseInt((info.stdout.match(/"pid"=(\d+)/u) ?? [])[1] ?? '', 10)
    return Number.isInteger(pid) && pid > 1 ? pid : null
  } catch {
    return null
  }
}

function delay(milliseconds) {
  return new Promise((resolve) => setTimeout(resolve, milliseconds))
}

async function waitFor(predicate, timeoutMs, description) {
  const deadline = Date.now() + timeoutMs
  while (Date.now() < deadline) {
    if (predicate()) return true
    await delay(250)
  }
  throw new Error(`Timed out waiting for ${description}.`)
}

async function requestGracefulQuit() {
  if (runningPid() === null) return
  const result = run('/usr/bin/osascript', ['-e', `tell application id "${BUNDLE_ID}" to quit`], 15000)
  if (result.status !== 0 && runningPid() !== null) {
    const detail = (result.stderr || result.stdout || '').trim()
    throw new Error(detail || 'macOS did not accept the graceful quit request.')
  }
  await waitFor(() => runningPid() === null, QUIT_TIMEOUT_MS, 'ChatGPT Desktop to quit')
}

async function launchApp() {
  const result = run('/usr/bin/open', ['-b', BUNDLE_ID], 15000)
  if (result.status !== 0) {
    const detail = (result.stderr || result.stdout || '').trim()
    throw new Error(detail || `LaunchServices could not open ${BUNDLE_ID}.`)
  }
  await waitFor(() => runningPid() !== null, START_TIMEOUT_MS, 'ChatGPT Desktop to reopen')
}

async function main() {
  const action = process.argv[2]
  if (action !== 'quit' && action !== 'restart') {
    throw new Error('Expected action: quit or restart.')
  }

  log(`${action}: waiting ${ACTION_DELAY_MS}ms for the tool response`)
  await delay(ACTION_DELAY_MS)

  if (action === 'quit') {
    log('quit: requesting graceful termination')
    await requestGracefulQuit()
    log('quit: complete')
    return
  }

  log('restart: requesting graceful termination')
  await requestGracefulQuit()
  log('restart: launching through LaunchServices')
  await launchApp()
  log('restart: complete')
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error)
  log(`error: ${message}`)
  process.exitCode = 1
})
