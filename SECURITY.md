# Security & Hardening Checklist

This repository documents a **private** remote-development architecture. All credentials, Tailscale tailnet IDs, hostnames, and personal details have been sanitized.

If you reproduce this setup on your own Proxmox VE server, follow these hardening steps:

## 1. Network & Tailscale
- **Zero public ports**: Do not forward port `22` or Proxmox port `8006` on your home router. Access everything over Tailscale.
- **Tailscale ACLs**: Restrict which devices can reach `devserver1` and `openbot-server` (e.g., tag servers as `tag:dev` and `tag:agent`, allow only your personal devices and `tag:agent -> tag:dev:22`).
- **Host firewall (`ufw`)**: Once Tailscale SSH access is verified, restrict inbound SSH to `tailscale0` and your trusted LAN subnet:
  ```bash
  sudo ufw allow in on tailscale0 to any port 22 proto tcp
  sudo ufw allow in on tailscale0 to any port 60000:61000 proto udp # mosh
  sudo ufw default deny incoming
  sudo ufw enable
  ```

## 2. SSH Hardening
- **Use SSH keys (`ed25519`) exclusively** and disable password authentication once keys are verified:
  ```text
  # /etc/ssh/sshd_config.d/99-hardening.conf
  PasswordAuthentication no
  KbdInteractiveAuthentication no
  PermitRootLogin prohibit-password
  PubkeyAuthentication yes
  ```
- **Dedicated agent key**: Generate a separate `ed25519` keypair solely for `openbot-server -> devserver1` (`~/.ssh/devserver1_ed25519`) so it can be revoked independently of your personal laptop/phone keys.

## 3. Least-Privilege Agent Account
- Run remote agent commands on `devserver1` as a dedicated non-root user (`openbot`), not your primary admin user.
- Grant filesystem access only to the shared workspace (`~/dev`) via POSIX ACLs (`setfacl`), rather than giving the agent account `NOPASSWD: ALL` sudo access.
- Be aware that adding any user to the `docker` group grants root-equivalent capabilities on that VM; if you want stricter isolation, consider rootless Docker or restricting which containers agents can run.

## 4. Secrets Management
- Keep API keys and tokens in encrypted keyrings (`gnome-keyring-daemon` on `openbot-server`) or `.env` files excluded by `.gitignore`.
- Never commit `.claude.json`, `.ssh/` private keys, or Tailscale state files to version control.
