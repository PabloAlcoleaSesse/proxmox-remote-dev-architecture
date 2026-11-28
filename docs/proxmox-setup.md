# Proxmox VE Host & Guest Setup

This document explains how the hypervisor and both guests are structured on **Proxmox VE**.

---

## 1. Host Hardware Profile

The Proxmox VE host runs on a compact desktop-class server with plenty of threads and tiered storage:

- **CPU**: Intel Core i7-10700 @ 2.90 GHz (8 physical cores / 16 threads)
- **Storage**:
  - `1.8 TB NVMe` — Primary fast storage for Proxmox OS, VM disks, and LXC rootfs (`pve` LVM-thin)
  - `1.4 TB` & `931 GB` drives — Secondary / bulk storage and backups
- **Network**: Local gigabit LAN (`192.168.11.0/24` example subnet) bridged to guests via `vmbr0`

---

## 2. Workload Split: Why One LXC + One KVM VM?

| Attribute | `openbot-server` (LXC) | `devserver1` (KVM VM) |
| :--- | :--- | :--- |
| **Virtualization** | Proxmox LXC Container (shares host PVE kernel) | Full QEMU/KVM VM (dedicated Ubuntu 6.8 kernel) |
| **OS** | Ubuntu 22.04 LTS | Ubuntu 24.04 LTS (Noble Numbat) |
| **Compute** | Shared host CPU threads | 4 dedicated vCPUs |
| **Memory** | 6 GiB RAM + 512 MiB swap | 16 GiB RAM + 4 GiB swap |
| **Storage** | 32 GiB LVM-thin rootfs | 100 GiB virtual disk (LVM) |
| **Tailscale Mode** | Userspace networking (`--tun=userspace-networking`, SOCKS5 on `127.0.0.1:1055`) | Native kernel `tailscale0` TUN interface |
| **Primary Job** | Always-on AI agent orchestration & mobile bridge | Heavy compilation, Docker, PostgreSQL, Zed & Rex dev sessions |

### Why not run Docker & builds inside the LXC?
Running Docker, PostgreSQL, Rust toolchains, and systemd user cgroup v2 delegation inside an unprivileged LXC container often introduces friction (overlayfs quirks, AppArmor/nesting flags, cgroup limits). Putting the development environment in a dedicated **KVM VM** gives a rock-solid, standard Ubuntu server where Docker, `tailscaled`, and `rex.service` work out of the box.

### Why keep `openbot-server` in an LXC?
The OpenBot hosted server is lightweight, boots in seconds, and shares the host's memory efficiently. Running `tailscaled` in **userspace networking mode** means the LXC stays unprivileged without needing custom `/dev/net/tun` cgroup device passthrough.

---

## 3. Networking & Inter-Node Traffic

Both guests sit on the same Proxmox bridge (`vmbr0`) on the home LAN **and** join the same Tailscale tailnet:

1. **When communicating with each other** (`openbot-server` → `devserver1`):
   - `openbot-server` targets `devserver1.<your-tailnet>.ts.net` through its local userspace Tailscale SOCKS5 proxy (`127.0.0.1:1055`).
   - Tailscale automatically discovers both nodes are on the same LAN and establishes a **direct peer-to-peer WireGuard tunnel** over the local bridge—giving full gigabit LAN latency with end-to-end WireGuard encryption.
2. **When connecting from outside the home** (iPhone on 5G, MacBook on hotel/cafe Wi-Fi):
   - Client devices connect via Tailscale MagicDNS (`devserver1.<your-tailnet>.ts.net` or `openbot-server.<your-tailnet>.ts.net`).
   - No router port forwarding, no dynamic DNS, and no public SSH exposure are required.

---

## 4. Human + Agent Collaboration via POSIX ACLs

On `devserver1`, two separate Linux accounts collaborate on the same codebase:

- **`<dev-user>`** (e.g., `dev`): The human developer's account (used for Zed Remote, Rex, interactive CLI).
- **`openbot`**: Dedicated non-root service account used by agents SSHing in from `openbot-server` (member of `users` and `docker`).

To avoid file-permission conflicts when an agent creates a file or runs `cargo test` inside the developer's workspace, `~/dev` is configured with **POSIX default ACLs**:

```bash
# Grant the openbot user rwx on existing files AND all future files created inside ~/dev
sudo setfacl -R -m u:openbot:rwx /home/<dev-user>/dev
sudo setfacl -R -d -m u:openbot:rwx /home/<dev-user>/dev
sudo setfacl -R -d -m u:<dev-user>:rwx /home/<dev-user>/dev
```

See [scripts/setup-agent-acl.sh](../scripts/setup-agent-acl.sh) for the complete automated setup script.

---

## 5. Recommended Proxmox Best Practices

- **Snapshots before major upgrades**: Take a quick Proxmox snapshot of `devserver1` before upgrading OS packages or toolchains.
- **Automated backups**: Schedule weekly `vzdump` backups to secondary HDD storage for both the LXC and VM.
- **Disk monitoring**: Keep an eye on `devserver1`'s root volume (`df -h`)—Docker images, Rust `target/` directories, and `node_modules` can fill a 100 GB disk quickly. Expand the virtual disk in Proxmox and grow the LVM logical volume (`lvextend -r -l +100%FREE`) whenever needed.
