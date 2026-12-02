#!/bin/sh
set -eu

agent_label="local.codex.power-menu-launch-monitor"
agent_path="$HOME/Library/LaunchAgents/$agent_label.plist"
launch_domain="gui/$(id -u)"

/bin/launchctl bootout "$launch_domain/$agent_label" >/dev/null 2>&1 || true
rm -f "$agent_path"
printf '%s\n' 'Disabled automatic power menu launch when Codex starts.'
