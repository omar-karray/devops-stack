# DevOps Stack

[![Ansible](https://img.shields.io/badge/Ansible-EE0000?style=flat&logo=ansible&logoColor=white)](https://www.ansible.com)
[![Docker](https://img.shields.io/badge/Docker-2496ED?style=flat&logo=docker&logoColor=white)](https://www.docker.com)
[![Traefik](https://img.shields.io/badge/Traefik-24A1C1?style=flat&logo=traefikproxy&logoColor=white)](https://traefik.io)
[![Cloudflare](https://img.shields.io/badge/Cloudflare-F38020?style=flat&logo=cloudflare&logoColor=white)](https://www.cloudflare.com)
[![Infisical](https://img.shields.io/badge/Infisical-000000?style=flat)](https://infisical.com)
[![Semaphore](https://img.shields.io/badge/Semaphore-19A974?style=flat&logo=semaphoreci&logoColor=white)](https://www.semaphoreui.com)
[![Portainer](https://img.shields.io/badge/Portainer-13BEF9?style=flat&logo=portainer&logoColor=white)](https://www.portainer.io)
[![WireGuard](https://img.shields.io/badge/WireGuard_VPN-88171A?style=flat&logo=wireguard&logoColor=white)](https://www.wireguard.com)
[![Smallstep](https://img.shields.io/badge/Smallstep_CA-2962FF?style=flat)](https://smallstep.com)

> **Production-ready DevOps infrastructure stack with zero public surface area.** Ansible playbooks, Docker Compose orchestration, GitHub Actions CI/CD, VPN-only access, and SSH certificate authentication.

**[Full Documentation](https://your-org.github.io/devops-stack/)** | **[Quick Start](docs/getting-started/quickstart.md)** | **[Architecture](docs/architecture/overview.md)**

---

## What Is This?

A complete, self-hosted DevOps platform deployed behind a WireGuard VPN mesh. Every service — secrets management, CI/CD automation, container management, and SSH certificate authority — runs in Docker containers accessible only through the VPN.

```mermaid
graph LR
    VPN["WireGuard VPN<br/>Mesh Network"]
    TR["Traefik<br/>Reverse Proxy"]
    INF["Infisical<br/>Secrets"]
    SEM["Semaphore<br/>Ansible UI"]
    PORT["Portainer<br/>Docker UI"]
    CA["Smallstep<br/>SSH CA"]

    VPN --> TR
    TR --> INF
    TR --> SEM
    TR --> PORT
    TR --> CA
```

### Key Features

- **Zero public surface area** — All services behind WireGuard VPN, no public ports
- **SSH certificates** — Short-lived, auto-expiring certs replace static SSH keys
- **Three-layer secrets** — GitHub Secrets → `.env` generation → Infisical runtime
- **Per-branch staging** — Isolated staging environments per Git branch
- **GitOps workflow** — Push to deploy, automated rollback on failure
- **Let's Encrypt SSL** — Trusted HTTPS via DNS-01 challenge (works without public access)
- **25 Ansible playbooks** — Provisioning, deployment, diagnostics, and management

---

## Stack Components

| Service | Purpose | Access |
|---------|---------|--------|
| **Traefik** | Reverse proxy, TLS termination, routing | VPN only |
| **Infisical** | Self-hosted secrets management | VPN only |
| **Semaphore** | Ansible automation UI (runs playbooks) | VPN only |
| **Portainer** | Docker container management UI | VPN only |
| **Smallstep CA** | SSH Certificate Authority | VPN only |
| **PostgreSQL** (x2) | Databases for Infisical and Semaphore | Internal only |
| **Redis** | Infisical caching and sessions | Internal only |

---

## Quick Start

```bash
# 1. Clone
git clone git@github.com:your-org/devops-stack.git
cd devops-stack

# 2. Initialize environment
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-devops-env.yml

# 3. Deploy
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/deploy-devops-stack.yml

# 4. Setup SSL
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/setup-letsencrypt-certificates.yml
```

See the [full Quick Start guide](docs/getting-started/quickstart.md) for prerequisites and detailed steps.

---

## Repository Structure

```
devops-stack/
├── ansible.cfg                        # Ansible configuration
├── mkdocs.yml                         # Documentation site config
├── docker/
│   └── devops-server/
│       ├── docker-compose.prod.yml    # Main Docker Compose stack
│       └── traefik-tls.yml            # TLS configuration
├── docs/                              # MkDocs documentation
├── inventory/                         # Server inventories (VPN IPs)
├── group_vars/                        # Ansible group variables
├── playbooks/
│   ├── local/                         # Run from your machine (7)
│   └── semaphore-devops/              # Run from Semaphore UI (17)
│       ├── deployment/                # Staging deploy/cleanup
│       ├── diagnostics/               # Health checks & tests
│       ├── management/                # Server management
│       └── provisioning/              # Bare-metal setup
├── roles/
│   └── smallstep-ssh-cert/            # SSH certificate role
└── scripts/
    └── monitor-step-ca.sh             # CA monitoring dashboard
```

---

## Documentation

| Section | Description |
|---------|-------------|
| [Architecture Overview](docs/architecture/overview.md) | System design, security model, deployment flow |
| [Services](docs/architecture/services.md) | Deep dive into all 8 Docker services |
| [Network & Security](docs/architecture/network-security.md) | VPN topology, firewall, TLS, defense in depth |
| [CI/CD Pipeline](docs/guides/cicd-pipeline.md) | GitHub Actions workflows and deployment automation |
| [Secrets Management](docs/guides/secrets-management.md) | Three-layer secret architecture |
| [Staging Deployments](docs/guides/staging-deployments.md) | Per-branch isolated staging environments |
| [SSH Certificates](docs/guides/ssh-certificates.md) | Smallstep CA setup and gradual rollout |
| [SSL & DNS](docs/guides/ssl-dns.md) | Let's Encrypt DNS-01 and Cloudflare configuration |
| [Playbook Catalog](docs/reference/playbook-catalog.md) | All 25 playbooks with usage examples |
| [Configuration Reference](docs/reference/configuration.md) | Environment variables, secrets, settings |

---

## CI/CD Workflows

| Workflow | Trigger | Purpose |
|----------|---------|---------|
| `deploy-devops-infrastructure.yml` | Push to `main` | Deploy infrastructure changes to DevOps server |
| `pr-checks.yml` | Pull request | Validate Ansible syntax, lint YAML, check secrets |
| `renew-letsencrypt-certificates.yml` | Schedule / manual | Renew SSL certificates via DNS-01 |
| `deploy-docs.yml` | Push to `main` (docs/) | Build and deploy MkDocs to GitHub Pages |

---

## License

Private repository. All rights reserved.
