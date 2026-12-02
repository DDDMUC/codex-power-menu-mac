#!/bin/sh
set -eu

app_path="$HOME/Applications/ChatGPT Power Menu.app"
monitor_path="$app_path/Contents/Helpers/CodexPowerMenuMonitor"
agent_dir="$HOME/Library/LaunchAgents"
agent_label="local.codex.power-menu-launch-monitor"
agent_path="$agent_dir/$agent_label.plist"
launch_domain="gui/$(id -u)"

if [ ! -x "$monitor_path" ]; then
  printf '%s\n' 'The app-bundled launch monitor is missing. Run ./build-app.sh first.' >&2
  exit 1
fi

mkdir -p "$agent_dir"
/bin/launchctl bootout "$launch_domain/$agent_label" >/dev/null 2>&1 || true

python3 - "$agent_path" "$monitor_path" "$agent_label" <<'PY'
import os
import plistlib
import sys
import tempfile

agent_path, monitor_path, agent_label = sys.argv[1:]
agent = {
    "Label": agent_label,
    "ProgramArguments": [monitor_path],
    "RunAtLoad": True,
    "KeepAlive": True,
    "ProcessType": "Background",
}
directory = os.path.dirname(agent_path)
fd, temporary_path = tempfile.mkstemp(prefix="codex-power-menu.", suffix=".plist", dir=directory)
try:
    with os.fdopen(fd, "wb") as stream:
        plistlib.dump(agent, stream, sort_keys=True)
    os.replace(temporary_path, agent_path)
except Exception:
    try:
        os.unlink(temporary_path)
    except OSError:
        pass
    raise
PY

/bin/launchctl bootstrap "$launch_domain" "$agent_path"
printf '%s\n' 'Enabled: the power menu will open when Codex starts.'
