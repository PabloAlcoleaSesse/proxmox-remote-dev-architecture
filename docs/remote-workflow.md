# Remote Work Guide: Phone & Laptop Workflows

This guide describes how the architecture is used day-to-day from an **iPhone** and a **MacBook Air**, both at home and on the road.

---

## 1. Working from a Phone (iPhone / Mobile)

Working from a phone usually fails when you try to type code on a glass keyboard. This architecture flips the model: **the phone is a mission-control interface**, not a tiny text editor.

### A. Autonomous Task Delegation via OpenBot Mobile App
1. **One-time pairing**: On `openbot-server`, run `openbot mobile-connect` to display a single-use QR code (expires in 2 minutes) and scan it with the OpenBot mobile app.
2. **Everyday usage**:
   - Send high-level tasks from anywhere (commute, coffee shop, couch): *"Run the test suite on the backend repo, investigate the failing integration test, and open a draft fix."*
   - `openbot-server` dispatches the task to a specialized agent (Claude Code / Codex / Gemini).
   - The agent SSHes into `devserver1` over Tailscale, runs `cargo test` / `pnpm test` / Docker / PostgreSQL, inspects logs, and reports back concisely to your phone.
   - Because `openbot-server` and `devserver1` stay online 24/7 on Proxmox, long-running tasks continue even if you lock your phone or lose signal.

### B. Direct Terminal Access (When You Need Hands-On Control)
When you do want to inspect a running process, restart a container, or approve a PR from your phone:
- Turn on **Tailscale** on iOS.
- Connect to `devserver1.<your-tailnet>.ts.net` via an iOS SSH/Mosh client (or Rex client).
- Attach to an existing **Rex** or **tmux** session—your exact terminal state is waiting for you, and switching from Wi-Fi to 5G won't kill running commands.

---

## 2. Working from a Laptop (MacBook Air)

The MacBook Air stays **cool, quiet, and lightweight**—no local Docker Desktop eating 8 GB of RAM, no local Postgres services, and no heavy Rust/Node builds draining the battery.

### A. Native-Speed Remote Coding with Zed
1. Connect to Tailscale (always-on in the macOS menu bar).
2. Open **Zed** → `File` → `Open Remote...` → `ssh://<dev-user>@devserver1.<your-tailnet>.ts.net/home/<dev-user>/dev/<project>`.
3. Zed connects to `~/.zed_server` on `devserver1`.
   - File tree, git status (`lazygit`), search (`ripgrep`), and LSPs (`rust-analyzer`, `gopls`, TS) all run on Proxmox.
   - The MacBook only renders the GPU-accelerated editor UI.

### B. Persistent Terminals with Rex
- Launch interactive shells, dev servers, or AI CLIs (`claude`, `codex`, `gemini`) inside **Rex** sessions on `devserver1`.
- Close the laptop lid, commute, open the lid on a different Wi-Fi network → reconnect and resume immediately with zero lost scrollback or interrupted builds.

### C. Seamless Handoff Between Phone & Laptop
Because both devices talk to the exact same `~/dev` workspace on `devserver1` (and the same agent state on `openbot-server`):
1. Start a refactor or test run from your **phone** while away from your desk.
2. Sit down at your **laptop**, open the repo in **Zed Remote**, and immediately see the agent's edits, git diff, and test logs ready for final review and commit.

---

## Quick Connection Cheatsheet

```bash
# Interactive shell on devserver1 (over Tailscale)
ssh <dev-user>@devserver1.<your-tailnet>.ts.net

# Resilient mobile/spotty-Wi-Fi shell
mosh <dev-user>@devserver1.<your-tailnet>.ts.net

# List persistent Rex sessions on devserver1
rex ls

# Check OpenBot status or pair mobile app (on openbot-server)
openbot status
openbot mobile-connect
```
