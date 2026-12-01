# Codex Power Menu for macOS

A small macOS menu bar app and local Codex plugin for checking, quitting, or restarting the ChatGPT desktop app.

The plugin targets the current ChatGPT app bundle ID `com.openai.codex`. It does not shut down or restart macOS, and it does not modify the ChatGPT app bundle.

## Menu bar button

Build the menu bar app:

```sh
./build-app.sh
open "$HOME/Applications/ChatGPT Power Menu.app"
```

The power icon in the macOS menu bar opens **Restart ChatGPT** and **Quit ChatGPT** actions. The utility stays open after quitting ChatGPT so the app can be reopened from the same menu. It does not start automatically at login.

The menu bar app uses macOS `NSRunningApplication.terminate()` to request a normal app exit and LaunchServices to reopen ChatGPT. It never sends a force-kill signal.

The menu follows macOS's preferred app language. English, Simplified Chinese, and Traditional Chinese are included; other languages fall back to English. This standalone utility does not read ChatGPT's separate in-app language setting.

## Codex plugin tools

- `chatgpt_status` — report whether ChatGPT Desktop is installed and running.
- `restart_chatgpt` — ask ChatGPT to quit gracefully, wait for the app to exit, and reopen it through macOS LaunchServices.
- `quit_chatgpt` — ask ChatGPT to quit gracefully without reopening it.

Quit and restart are marked destructive. The MCP server waits five seconds before starting an action so its result can return first. The helper never force-kills the app. If macOS refuses the graceful quit, ChatGPT stays open and the helper records the error in `~/Library/Logs/ChatGPTPowerMenu/helper.log`.

## Install from npm

Requires macOS 13 or newer and Node.js 20 or newer. Install the package and run its setup command:

```sh
npm install --global codex-power-menu-mac
codex-power-menu-mac install
```

This builds the menu bar app in `~/Applications` and adds the Codex plugin to the Personal local plugins marketplace. Launch the menu bar app with:

```sh
open "$HOME/Applications/ChatGPT Power Menu.app"
```

Then restart ChatGPT Desktop once. Open **Plugins**, choose **Personal local plugins**, install **ChatGPT Power Menu**, and start a new Codex chat.

## Install from source

Run:

```sh
./install-local.sh
./build-app.sh
```

Then restart ChatGPT Desktop once. Open **Plugins**, choose **Personal local plugins**, install **ChatGPT Power Menu**, and start a new Codex chat. Ask it to check status, quit ChatGPT, or restart ChatGPT. The MCP tools are marked destructive, so Codex may ask for approval. The first local plugin use may also trigger a macOS Automation prompt; allow it if you want graceful quit/restart to work.

To update the local marketplace copy after editing the source, run `./install-local.sh` again, then restart the desktop app.

## Safety and scope

- Works on macOS with the current ChatGPT desktop app (`com.openai.codex`).
- The restart or quit action closes the entire ChatGPT app, so any active response, tool call, or local Codex task can stop.
- The Codex plugin provides explicit local MCP tool calls; the bundled skill tells Codex not to infer a restart from generic troubleshooting.
- No network calls, telemetry, shell command input, arbitrary app target, or computer shutdown action.
- MCP helper actions are delayed and detached from the ChatGPT MCP server, so closing the app does not terminate the in-progress relaunch helper.

## Local development

The MCP server uses Node.js 20+ and no npm dependencies. `server/launch.sh` finds Node from `PATH`, `~/.local/bin`, Volta, Homebrew, `/usr/local/bin`, or NVM. To remove the plugin, uninstall it from the Plugins directory and remove its entry and folder under `~/.agents/plugins/`.
