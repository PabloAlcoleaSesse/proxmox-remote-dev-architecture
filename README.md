# Proxmox Remote Dev & AI Agent Architecture

A self-hosted, Tailscale-connected remote development and autonomous AI agent architecture running on **Proxmox VE**, designed for seamless software engineering from both a **laptop** and a **phone** anywhere in the world.

---

## Core Idea: Control Plane vs. Execution Plane

Instead of cramming everything into one monolithic server—or draining a laptop's battery with Docker, PostgreSQL, Rust builds, and parallel AI agents—this setup splits responsibilities across two isolated Proxmox workloads connected over a private **Tailscale** mesh:

| Node | Proxmox Type | OS | Role | Key Services |
| :--- | :--- | :--- | :--- | :--- |
| **`openbot-server`** | **LXC Container** | Ubuntu 22.04 LTS | **AI Agent Control Plane** | OpenBot Hosted Server, headless desktop (`Xvfb` + `openbox` + `cua-driver`), multi-agent workspaces, userspace Tailscale (`SOCKS5`), mobile app bridge |
| **`devserver1`** | **KVM / QEMU VM** | Ubuntu 24.04 LTS | **Heavy Execution & Dev Plane** | Docker + Compose, PostgreSQL 16, Rust/Go/Node/Python toolchains, Rex persistent terminal server, Zed Remote Server, Claude Code / Codex / Gemini CLIs |

---

## High-Level Architecture

```mermaid
flowchart TB
    subgraph Clients["Client Devices (Anywhere via Tailscale)"]
        Phone["iPhone / Mobile\n• OpenBot Mobile App\n• SSH / Mosh / Rex"]
        Laptop["MacBook Air\n• Zed Remote IDE\n• Terminal (SSH / Rex)\n• Browser"]
    end

    subgraph Tailnet["Private Tailscale Mesh (WireGuard)"]
        TS["MagicDNS (*.your-tailnet.ts.net)\nZero exposed public ports"]
    end

    subgraph Proxmox["Proxmox VE Host (Intel i7-10700 8C/16T • NVMe + HDD)"]
        subgraph LXC["LXC Container: openbot-server (6 GB RAM • 32 GB Disk)"]
            OB["OpenBot Hosted Server\n(systemd + auto-update timer)"]
            Agents["AI Agent Orchestrator\n(Claude / Codex / Gemini runtimes)"]
            CUA["Headless Desktop & CUA\n(Xvfb + openbox + cua-driver)"]
            TSUser["Userspace tailscaled\n(--tun=userspace-networking\nSOCKS5 :1055)"]
            OB --> Agents
            OB --> CUA
            Agents -->|"SSH via nc -X 5 localhost:1055"| TSUser
        end

        subgraph VM["KVM VM: devserver1 (4 vCPU • 16 GB RAM • 100 GB LVM)"]
            TSKern["Native tailscaled (tailscale0)"]
            SSH["OpenSSH + Mosh"]
            Rex["Rex Personal Server\n(systemd user + cgroup v2 isolation)"]
            Zed["Zed Remote Server\n(~/.zed_server)"]
            Workspace["Shared Codebase (~/dev)\nPOSIX ACLs: dev + openbot"]
            Stack["Docker • PostgreSQL 16\nRust • Go • Node 22 • Python (uv)"]
            SSH --> Rex
            SSH --> Zed
            SSH --> Workspace
            Workspace --> Stack
        end
    end

    Phone --> TS
    Laptop --> TS
    TS -->|"Mobile App / SSH"| LXC
    TS -->|"Zed Remote / SSH / Rex"| VM
    TSUser <-->|"Direct LAN WireGuard"| TSKern
```

---

## Why This Architecture Works So Well

1. **Zero Public Attack Surface**: Neither Proxmox nor the guests expose ports to the public internet. Everything is reachable exclusively over Tailscale WireGuard (`MagicDNS`), with automatic direct LAN routing when at home.
2. **Right Virtualization for Each Workload**:
   - **`openbot-server` runs as a lightweight LXC container** because it primarily orchestrates AI agents, headless browser/desktop sessions, and mobile communication. Using `tailscaled --tun=userspace-networking` avoids needing `/dev/net/tun` passthrough in an unprivileged container.
   - **`devserver1` runs as a full KVM VM** because real development needs native Docker/containerd, PostgreSQL, kernel networking, systemd cgroup v2 delegation (for per-terminal OOM isolation in Rex), and zero container-in-container friction.
3. **Clean Human + Agent Collaboration**:
   - Agents on `openbot-server` SSH into `devserver1` as a dedicated `openbot` Linux user using an `ed25519` key routed through Tailscale's local SOCKS5 proxy.
   - A shared `~/dev` directory uses **POSIX default ACLs** (`setfacl`) so both the human developer and the `openbot` agent user can read, write, compile, and run test suites seamlessly without sharing root privileges.
4. **Work From Anywhere (Phone or Laptop)**:
   - **From Phone**: Kick off coding, QA, or research tasks via the OpenBot mobile app, or attach to persistent terminal sessions without losing state on cellular handoffs.
   - **From Laptop**: Open projects directly in **Zed Remote** with local-feeling editor latency while all compilation, Docker containers, and databases run on Proxmox.

---

## Documentation Map

- [**Proxmox VE Setup**](docs/proxmox-setup.md) — Host hardware profile, LXC vs. KVM sizing, networking, and POSIX ACL setup.
- [**Architecture Deep Dive**](docs/architecture-deep-dive.md) — Systemd units, userspace Tailscale SOCKS5 tunneling, Rex cgroup v2 isolation, headless CUA, and the full dev toolchain.
- [**Remote Work Guide (Phone & Laptop)**](docs/remote-workflow.md) — Day-to-day workflows from iPhone and MacBook Air.
- [**Security & Hardening**](SECURITY.md) — Practical hardening checklist for running this setup safely.
- [**Scripts & Config Templates**](scripts/) — Sanitized provisioning scripts and SSH/shell configs to reproduce the environment.

---

## License

MIT — see [LICENSE](LICENSE).
