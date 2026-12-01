---
name: chatgpt-power-menu
description: Check, quit, or restart the ChatGPT desktop app on this Mac when the user explicitly requests it.
---

Use this skill only for the ChatGPT desktop application on macOS.

- Use `chatgpt_status` to check whether the app is installed and running.
- Call `quit_chatgpt` only when the user explicitly asks to close or quit ChatGPT Desktop.
- Call `restart_chatgpt` only when the user explicitly asks to restart ChatGPT Desktop.
- These actions close the entire ChatGPT app and interrupt any active response, tool call, or local Codex work. The MCP tool is marked destructive so the desktop may request approval.
- Restart means quit ChatGPT, wait for it to exit, and reopen it. It does not restart or shut down macOS.
- Never infer that the user wants to quit or restart ChatGPT from a general troubleshooting request. Ask before acting if their intent is unclear.
- The helper requests a graceful macOS quit and will not force-kill ChatGPT. If macOS blocks the quit request, report that and leave the app running.
