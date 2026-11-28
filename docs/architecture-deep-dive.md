# Architecture Deep Dive

This document details the internal services, daemons, and tooling running on both `openbot-server` and `devserver1`.

---

## 1. `openbot-server` (AI Agent Control Plane — LXC)

### Systemd Architecture & Auto-Updates
`openbot-server` runs **OpenBot Hosted Server** under an unprivileged `openbot` system user with strict memory safeguards and staged updates:

- **`openbot.service`**:
  - Runs `/opt/OpenBot/hosted/openbot-hosted-server` as `User=openbot`.
  - Sets `MemoryMax=90%`, `OOMScoreAdjust=-500`, and `OOMPolicy=continue` so a runaway child process doesn't bring down the entire host service.
  - Starts `gnome-keyring-daemon --unlock --components=secrets` via `ExecStartPre` to manage encrypted credentials.
- **Staged Self-Update Pipeline**:
  - `openbot-update.timer` checks for new releases hourly (`OnUnitActiveSec=1h` with `RandomizedDelaySec=5min`).
  - `openbot-update.service` stages updates in the background with `Nice=19`, `IOSchedulingClass=idle`, `CPUWeight=idle`.
  - `openbot-update-apply.service` applies staged updates cleanly before `openbot.service` starts on boot.

### Headless Desktop & Computer Use Agent (CUA)
OpenBot maintains a headless X11 environment so agents can interact with browser/GUI workflows when needed:
- **Virtual Displays**: `Xvfb :99` and `Xvfb :100` (`1280x800x24`, `-nolisten tcp`).
- **Window Manager**: Lightweight `openbox`.
- **CUA Driver**: `cua-driver` serving over local Unix domain sockets (`/run/openbot/openbot-cua-*/driver.sock` and MCP `tap.sock`).

### Multi-Agent Workspaces
Agent state and shared knowledge live under `/var/lib/openbot/OpenBot/`:
- `Agents/agent-<uuid>/` — Isolated per-agent workspaces with dedicated memory, MCP configs, and provider runtimes (Claude Code, Codex, Gemini).
- `Shared/` — Cross-agent folders (e.g., `Developer/`, `Data/`, `Cyber/`, `Transfers/`) for handing off specs, reports, and artifacts between specialized agents.

### Userspace Tailscale + SSH Bridge to `devserver1`
Because `openbot-server` runs inside an unprivileged LXC container, `tailscaled` runs in **userspace networking mode** and exposes a local SOCKS5 proxy on port `1055`:

```bash
tailscaled \
  --tun=userspace-networking \
  --socks5-server=localhost:1055 \
  --state=/var/lib/openbot/.local/share/tailscale/tailscaled.state \
  --socket=/var/lib/openbot/.local/share/tailscale/tailscaled.sock
```

To allow agents on `openbot-server` to seamlessly run `ssh devserver1 <command>`, `/var/lib/openbot/.ssh/config` routes SSH through that local SOCKS5 proxy:

```sshconfig
Host devserver1 devserver1.<your-tailnet>.ts.net
  HostName devserver1.<your-tailnet>.ts.net
  User openbot
  ProxyCommand nc -X 5 -x localhost:1055 %h %p
  IdentityFile ~/.ssh/devserver1_ed25519
```

```mermaid
sequenceDiagram
    participant User as User (Phone / Laptop)
    participant OB as openbot-server (LXC)
    participant Agent as Claude / Codex Agent
    participant Proxy as Userspace tailscaled (:1055)
    participant Dev as devserver1 (KVM VM)

    User->>OB: Assign task ("Run backend test suite & fix failures")
    OB->>Agent: Spawn / resume agent session
    Agent->>Proxy: ssh devserver1 "cd ~/dev/project && cargo test"
    Proxy->>Dev: WireGuard tunnel (direct LAN)
    Dev-->>Agent: Stream build & test output
    Agent-->>OB: Summarize results & proposed diff
    OB-->>User: Push update to mobile/desktop app
```

---

## 2. `devserver1` (Execution & Dev Plane — KVM VM)

### Provisioning Pipeline
`devserver1` is provisioned using a modular 3-stage shell setup (sanitized templates in [`scripts/`](../scripts/)):

1. **Base System & Core Runtimes (`devsetup-base.sh`)**:
   - **Containers & DB**: Docker Engine + Compose v2, PostgreSQL 16.
   - **Languages**: Node.js 22 (`pnpm`, `bun`, `typescript`, `tsx`), Python (`uv`), Go, Rust (`rustup`, `clippy`, `rustfmt`, `rust-analyzer`).
   - **AI CLIs**: `@anthropic-ai/claude-code`, `@openai/codex`, `@google/gemini-cli`, `@github/copilot`.
2. **Modern CLI & Ergonomics (`devsetup-extras.sh`)**:
   - **Linuxbrew** utilities: `starship`, `atuin`, `zoxide`, `fzf`, `eza`, `bat`, `btop`, `lazygit`, `lazydocker`, `neovim`, `superfile`, `ripgrep`, `fd`, `trivy`, `watchman`.
   - **Remote Resilience**: `mosh` and `tmux` alongside **Rex**.
   - **Shell**: `bash` remains the default login shell for predictable non-interactive agent execution, while `zsh` (with autosuggestions, syntax highlighting, Starship, Atuin, Zoxide) is used for interactive human sessions.

### Rex Personal Server (Persistent Terminals + Cgroup v2 OOM Isolation)
`devserver1` runs `rex.service` as a lingering systemd user unit (`loginctl enable-linger <dev-user>`):

- **Survives disconnects**: Sessions stay alive when your laptop sleeps or your phone drops cellular signal.
- **Per-terminal cgroup v2 isolation** (`Delegate=yes`, `DelegateSubgroup=server`):
  ```text
  rex.service/
  ├── server/             # Rex server daemon
  ├── terminal-<id>/      # Dedicated cgroup per terminal session
  └── .control/
  ```
  If a runaway compile or test suite triggers `systemd-oomd`, **only that single terminal's cgroup is killed**—every other terminal session and the Rex server itself remain completely untouched.

### Zed Remote Server
`devserver1` hosts `zed-remote-server` (`~/.zed_server`), allowing the **Zed** editor on macOS to attach directly over Tailscale SSH. Language servers (`rust-analyzer`, `gopls`, TypeScript LSP) execute on `devserver1`'s 16 GB RAM / 4 vCPU VM while the UI renders natively at 120fps on the laptop.
