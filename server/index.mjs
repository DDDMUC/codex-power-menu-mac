import { spawn } from 'node:child_process'
import { homedir } from 'node:os'
import { fileURLToPath } from 'node:url'
import path from 'node:path'
import fs from 'node:fs'

const BUNDLE_ID = 'com.openai.codex'
const DISPLAY_NAME = 'ChatGPT'
const ACTION_DELAY_MS = 5000
const HELPER_PATH = fileURLToPath(new URL('./helper.mjs', import.meta.url))

const instructions = [
  'These tools control only the local ChatGPT desktop app with bundle ID com.openai.codex.',
  'Use chatgpt_status for read-only status. Call quit_chatgpt or restart_chatgpt only when the user explicitly asks.',
  'Quitting or restarting closes the entire app and interrupts active work. The action is delayed briefly so the tool result can return.',
  'The helper requests a graceful macOS quit and never force-kills the app. It does not shut down macOS.'
].join(' ')

const noArgs = {
  type: 'object',
  properties: {},
  additionalProperties: false
}

const tools = [
  {
    name: 'chatgpt_status',
    title: 'Check ChatGPT Desktop status',
    description: 'Report whether the ChatGPT desktop app is installed and running on this Mac. This does not launch or change the app.',
    inputSchema: noArgs,
    annotations: {
      title: 'Check ChatGPT Desktop status',
      readOnlyHint: true,
      destructiveHint: false,
      idempotentHint: true,
      openWorldHint: false
    }
  },
  {
    name: 'quit_chatgpt',
    title: 'Quit ChatGPT Desktop',
    description: 'Gracefully quit the entire ChatGPT desktop app on this Mac. Use only after the user explicitly asks to close or quit ChatGPT. This interrupts active work and does not shut down macOS.',
    inputSchema: noArgs,
    annotations: {
      title: 'Quit ChatGPT Desktop',
      readOnlyHint: false,
      destructiveHint: true,
      idempotentHint: false,
      openWorldHint: false
    }
  },
  {
    name: 'restart_chatgpt',
    title: 'Restart ChatGPT Desktop',
    description: 'Gracefully quit and reopen the entire ChatGPT desktop app on this Mac. Use only after the user explicitly asks to restart ChatGPT. This interrupts active work and does not restart macOS.',
    inputSchema: noArgs,
    annotations: {
      title: 'Restart ChatGPT Desktop',
      readOnlyHint: false,
      destructiveHint: true,
      idempotentHint: false,
      openWorldHint: false
    }
  }
]

function send(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`)
}

function response(id, result) {
  send({ jsonrpc: '2.0', id, result })
}

function rpcError(id, code, message) {
  send({ jsonrpc: '2.0', id, error: { code, message } })
}

function textResult(text, structuredContent = undefined, isError = false) {
  const result = { content: [{ type: 'text', text }] }
  if (structuredContent !== undefined) result.structuredContent = structuredContent
  if (isError) result.isError = true
  return result
}

function readBundleIdentifier(appPath) {
  const plist = path.join(appPath, 'Contents', 'Info.plist')
  if (!fs.existsSync(plist)) return null
  try {
    const result = spawnSync('/usr/libexec/PlistBuddy', ['-c', 'Print :CFBundleIdentifier', plist], {
      encoding: 'utf8',
      timeout: 2000,
      stdio: ['ignore', 'pipe', 'ignore']
    })
    return result.status === 0 ? result.stdout.trim() : null
  } catch {
    return null
  }
}

function findAppPath() {
  const candidates = [
    '/Applications/ChatGPT.app',
    path.join(homedir(), 'Applications', 'ChatGPT.app')
  ]

  for (const candidate of candidates) {
    if (readBundleIdentifier(candidate) === BUNDLE_ID) return candidate
  }

  try {
    const result = spawnSync('/usr/bin/mdfind', [`kMDItemCFBundleIdentifier == '${BUNDLE_ID}'`], {
      encoding: 'utf8',
      timeout: 5000,
      stdio: ['ignore', 'pipe', 'ignore']
    })
    if (result.status === 0) {
      for (const candidate of result.stdout.split('\n').map((entry) => entry.trim()).filter(Boolean)) {
        if (readBundleIdentifier(candidate) === BUNDLE_ID) return candidate
      }
    }
  } catch {
    // Spotlight may not index the app; the bundle ID can still be resolved by LaunchServices.
  }
  return null
}

function runningPid() {
  try {
    const found = spawnSync('/usr/bin/lsappinfo', ['find', `bundleid=${BUNDLE_ID}`], {
      encoding: 'utf8',
      timeout: 2000,
      stdio: ['ignore', 'pipe', 'ignore']
    })
    if (found.status !== 0) return null
    const asnLine = found.stdout.split('\n').map((line) => line.trim()).find((line) => line.startsWith('ASN:'))
    if (!asnLine) return null

    const asn = asnLine.replace(/:\s*$/u, '')
    const info = spawnSync('/usr/bin/lsappinfo', ['info', '-only', 'pid', asn], {
      encoding: 'utf8',
      timeout: 2000,
      stdio: ['ignore', 'pipe', 'ignore']
    })
    if (info.status !== 0) return null
    const pid = Number.parseInt((info.stdout.match(/"pid"=(\d+)/u) ?? [])[1] ?? '', 10)
    return Number.isInteger(pid) && pid > 1 ? pid : null
  } catch {
    return null
  }
}

function getStatus() {
  const appPath = findAppPath()
  const pid = runningPid()
  return {
    app: DISPLAY_NAME,
    bundleIdentifier: BUNDLE_ID,
    installed: appPath !== null,
    appPath,
    running: pid !== null,
    pid
  }
}

function launchHelper(action) {
  if (!fs.existsSync(HELPER_PATH)) throw new Error('The local helper is missing from the plugin installation.')

  const env = {
    HOME: homedir(),
    PATH: process.env.PATH || '/usr/bin:/bin:/usr/sbin:/sbin',
    LANG: process.env.LANG || 'en_US.UTF-8'
  }
  const child = spawn(process.execPath, [HELPER_PATH, action], {
    cwd: homedir(),
    detached: true,
    stdio: 'ignore',
    env
  })

  return new Promise((resolve, reject) => {
    child.once('error', reject)
    child.once('spawn', () => {
      child.unref()
      resolve(child.pid)
    })
  })
}

async function callTool(name) {
  if (name === 'chatgpt_status') {
    const state = getStatus()
    return textResult(JSON.stringify(state, null, 2), state)
  }

  if (name !== 'quit_chatgpt' && name !== 'restart_chatgpt') {
    return textResult(`Unknown tool: ${String(name)}`, undefined, true)
  }

  const state = getStatus()
  if (!state.installed && !state.running) {
    return textResult(`Could not find ${DISPLAY_NAME} Desktop (${BUNDLE_ID}) on this Mac.`, undefined, true)
  }

  const action = name === 'restart_chatgpt' ? 'restart' : 'quit'
  const helperPid = await launchHelper(action)
  const verb = action === 'restart' ? 'restart' : 'quit'
  const message = `${DISPLAY_NAME} Desktop ${verb} is scheduled. The app will be asked to close in about ${ACTION_DELAY_MS / 1000} seconds${action === 'restart' ? ', then reopen after it exits' : ''}. Active work in the app will be interrupted.`
  return textResult(message, { accepted: true, action, delaySeconds: ACTION_DELAY_MS / 1000, helperPid })
}

async function handle(message) {
  if (message === null || typeof message !== 'object' || Array.isArray(message)) return
  if (typeof message.method !== 'string') return

  const hasId = Object.hasOwn(message, 'id')
  const id = hasId ? message.id : null
  const params = message.params && typeof message.params === 'object' ? message.params : {}

  if (message.method === 'notifications/initialized' || message.method.startsWith('notifications/')) return
  if (!hasId) return

  if (message.method === 'initialize') {
    response(id, {
      protocolVersion: '2025-06-18',
      capabilities: { tools: { listChanged: false } },
      serverInfo: { name: 'chatgpt-power-menu', version: '0.1.0' },
      instructions
    })
    return
  }
  if (message.method === 'ping') {
    response(id, {})
    return
  }
  if (message.method === 'tools/list') {
    response(id, { tools })
    return
  }
  if (message.method === 'tools/call') {
    try {
      response(id, await callTool(params.name))
    } catch (error) {
      response(id, textResult(`Could not schedule the action: ${error instanceof Error ? error.message : String(error)}`, undefined, true))
    }
    return
  }

  rpcError(id, -32601, `Method not found: ${message.method}`)
}

let inputBuffer = ''
process.stdin.setEncoding('utf8')
process.stdin.on('data', (chunk) => {
  inputBuffer += chunk
  while (true) {
    const newline = inputBuffer.indexOf('\n')
    if (newline < 0) break
    const line = inputBuffer.slice(0, newline).trim()
    inputBuffer = inputBuffer.slice(newline + 1)
    if (line === '') continue
    let message
    try {
      message = JSON.parse(line)
    } catch {
      rpcError(null, -32700, 'Parse error')
      continue
    }
    void handle(message).catch((error) => {
      if (message && Object.hasOwn(message, 'id')) {
        rpcError(message.id, -32603, error instanceof Error ? error.message : String(error))
      }
    })
  }
})

process.stdin.on('end', () => {
  if (inputBuffer.trim() !== '') {
    try {
      void handle(JSON.parse(inputBuffer.trim()))
    } catch {
      rpcError(null, -32700, 'Parse error')
    }
  }
})
