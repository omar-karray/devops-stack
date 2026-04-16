# Prerequisites

Everything you need before deploying the DevOps Stack.

---

## Server Requirements

| Requirement | Minimum | Recommended |
|-------------|---------|-------------|
| **OS** | Ubuntu 20.04 LTS | Ubuntu 22.04 LTS |
| **CPU** | 2 vCPUs | 4 vCPUs |
| **RAM** | 4 GB | 8 GB |
| **Disk** | 40 GB SSD | 80 GB SSD |
| **Network** | 100 Mbps | 1 Gbps |

The stack runs 8 Docker containers. Memory usage by service:

| Service | RAM Usage |
|---------|-----------|
| Traefik | ~50 MB |
| Infisical + PostgreSQL + Redis | ~500 MB |
| Semaphore + PostgreSQL | ~400 MB |
| Portainer | ~100 MB |
| Smallstep CA | ~50 MB |
| **Total** | **~1.1 GB** |

---

## Required Software

### On Your Local Machine

| Tool | Version | Purpose | Install |
|------|---------|---------|---------|
| **Ansible** | 2.15+ | Run provisioning playbooks | `brew install ansible` |
| **Git** | 2.x | Clone and manage repository | `brew install git` |
| **WireGuard VPN** | Latest | VPN access to DevOps server | [wireguard.com/install](https://www.wireguard.com/install/) |

### On the DevOps Server

These are installed automatically by the playbooks:

| Tool | Installed By | Purpose |
|------|-------------|---------|
| **Docker** | Manual / provisioning | Container runtime |
| **Docker Compose** | Manual / provisioning | Multi-container orchestration |
| **WireGuard** | Manual | VPN mesh networking |
| **Certbot** | `setup-letsencrypt-certificates.yml` | SSL certificate management |

---

## Required Accounts

| Service | Purpose | Free Tier? |
|---------|---------|------------|
| **GitHub** | Repository hosting, Actions CI/CD | Yes |
| **WireGuard** | VPN mesh networking | Yes (up to 5 peers) |
| **Cloudflare** | DNS management, API for cert validation | Yes |
| **Infisical** | Secrets management (self-hosted, no account needed) | Self-hosted |

### Optional Accounts

| Service | Purpose | When Needed |
|---------|---------|-------------|
| **Database** | Managed MySQL (staging databases) | If using Database for app DB |
| **Mailgun** | SMTP for Infisical email features | If enabling Infisical email |

---

## Required Secrets

Before deploying, you need to gather these credentials:

### GitHub Repository Secrets

| Secret | Where to Get It |
|--------|----------------|
| `DEVOPS_SSH_KEY` | Generate: `ssh-keygen -t ed25519 -f devops-key` |
| `DEVOPS_HOST` | Your server's WireGuard VPN IP |
| `VPN_SETUP_KEY` | VPN Dashboard → Setup Keys |
| `INFISICAL_TOKEN` | Infisical UI → Project Settings → Service Tokens |
| `CLOUDFLARE_API_TOKEN` | Cloudflare Dashboard → API Tokens (DNS Edit) |
| `CLOUDFLARE_ZONE_ID` | Cloudflare Dashboard → Domain Overview |

### Service Credentials (Auto-Generated)

The `initialize-devops-env.yml` playbook generates these automatically:

- PostgreSQL passwords (Infisical, Semaphore)
- Infisical encryption key and JWT secret
- Semaphore admin credentials
- Traefik dashboard password

---

## Network Requirements

```mermaid
graph TB
    subgraph "Your Network"
        LOCAL["Local Machine<br/>Ansible + VPN Client"]
    end

    subgraph "VPN Mesh (WireGuard)"
        MESH["WireGuard Tunnel<br/>100.x.x.x/16"]
    end

    subgraph "DevOps Server"
        DOCKER["Docker Compose Stack"]
    end

    LOCAL -->|"UDP 51820<br/>(WireGuard)"| MESH
    MESH --> DOCKER

    style MESH fill:#4a9eff,stroke:#fff,color:#fff
```

### Firewall Rules

The DevOps server should only expose:

| Port | Protocol | Purpose | Access |
|------|----------|---------|--------|
| 22 | TCP | SSH | VPN only |
| 51820 | UDP | WireGuard (WireGuard) | Public (required) |
| 80 | TCP | HTTP → HTTPS redirect | VPN only |
| 443 | TCP | HTTPS (Traefik) | VPN only |

!!! warning "No Public HTTP/HTTPS"
    Ports 80 and 443 should be bound to the VPN interface only, not `0.0.0.0`. The stack uses `iptables` rules to enforce this.

---

## DNS Setup

You need a domain managed in Cloudflare. Create these DNS records:

| Subdomain | Type | Value | Proxied |
|-----------|------|-------|---------|
| `devops-infisical` | A | `100.x.x.x` | No |
| `devops-semaphore` | A | `100.x.x.x` | No |
| `devops-portainer` | A | `100.x.x.x` | No |
| `step-ca` | A | `100.x.x.x` | No |

Or automate DNS setup with the migration playbook (see [Quick Start](quickstart.md#step-8-set-up-dns-records)).

---

## Directory Structure

The stack expects this layout on the server:

```
/opt/devops-stack/
├── .env                    # Service credentials (auto-generated)
├── docker-compose.prod.yml # Main compose file
├── traefik-tls.yml         # TLS configuration
├── certs/                  # SSL certificates
│   ├── devops.crt
│   └── devops.key
└── data/                   # Persistent service data
    ├── infisical-postgres/ # Infisical database
    ├── semaphore-postgres/ # Semaphore database
    ├── portainer/          # Portainer data
    └── step-ca/            # CA keys and config
```

---

## Verification Checklist

Before proceeding to the [Quick Start](quickstart.md), confirm:

- [ ] Server provisioned with Ubuntu 22.04+
- [ ] Docker and Docker Compose installed on server
- [ ] WireGuard VPN installed and connected (both local and server)
- [ ] Ansible installed locally (2.15+)
- [ ] Domain managed in Cloudflare
- [ ] Cloudflare API token created with DNS edit permissions
- [ ] GitHub repository created with required secrets
- [ ] SSH key pair generated for server access

---

## Next Steps

Ready? Head to the [Quick Start](quickstart.md) guide.
