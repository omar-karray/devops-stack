# DevOps Stack

> **Production-ready DevOps infrastructure as code** — deploy a complete, secure DevOps platform with one `git push`.

[![Deploy](https://img.shields.io/badge/deploy-GitHub%20Actions-2088FF?logo=github-actions&logoColor=white)](../../actions/workflows/deploy-devops-infrastructure.yml)
[![Docs](https://img.shields.io/badge/docs-MkDocs-526CFE?logo=materialformkdocs&logoColor=white)](https://your-org.github.io/devops-stack/)

---

## What Is This?

A fully automated, VPN-secured DevOps stack that runs on a single server and gives your team:

- **Secret Management** — Self-hosted [Infisical](https://infisical.com) instance
- **CI/CD Automation** — [Semaphore UI](https://semaphoreui.com) for Ansible playbook orchestration
- **Container Management** — [Portainer](https://www.portainer.io) for Docker visibility
- **SSH Certificate Authority** — [Smallstep CA](https://smallstep.com) for zero-trust SSH access
- **Reverse Proxy & TLS** — [Traefik](https://traefik.io) with automated Let's Encrypt certificates
- **VPN Mesh Network** — [WireGuard](https://wireguard.io) for secure, private-only access
- **GitOps Deployments** — GitHub Actions pipeline with pre-validation, backups, and auto-rollback

Everything is defined in code. No manual server configuration required.

---

## Architecture at a Glance

```mermaid
graph TB
    subgraph "GitHub"
        GH[GitHub Actions] -->|"VPN + SSH"| DS
    end

    subgraph "DevOps Server (VPN-Only)"
        DS[Traefik :443]
        DS --> INF[Infisical<br/>Secrets]
        DS --> SEM[Semaphore<br/>CI/CD]
        DS --> PORT[Portainer<br/>Docker Mgmt]
        DS --> STEP[Smallstep CA<br/>SSH Certs]
        INF --> PG1[(PostgreSQL)]
        INF --> RD[(Redis)]
        SEM --> PG2[(PostgreSQL)]
    end

    subgraph "Staging Servers"
        SEM -->|"SSH Certs"| STG[Staging Environments]
    end

    NB[WireGuard VPN] -.->|"Mesh Network"| DS
    NB -.-> STG
    DEV[Developer] -->|"VPN"| NB
```

---

## Quick Start

```bash
# 1. Clone
git clone https://github.com/your-org/devops-stack.git
cd devops-stack

# 2. Configure GitHub Secrets (see docs)
#    → Server IP, SSH key, VPN credentials, service passwords

# 3. Deploy
#    Trigger the workflow via GitHub Actions UI
#    or comment /deploy on a PR
```

See the [full quickstart guide](https://your-org.github.io/devops-stack/getting-started/quickstart/) for detailed instructions.

---

## Repository Structure

```
devops-stack/
├── .github/
│   └── workflows/
│       ├── deploy-devops-infrastructure.yml   # Main deployment pipeline
│       ├── pr-checks.yml                      # PR validation (YAML, Ansible, Shell)
│       └── renew-letsencrypt-certificates.yml  # Monthly cert renewal
├── docker/
│   └── devops-server/
│       ├── docker-compose.prod.yml            # All 8 services defined here
│       └── traefik-tls.yml                    # TLS configuration
├── inventory/                                 # Ansible host inventories
├── playbooks/
│   ├── local/                                 # Run from your machine
│   └── semaphore-devops/                      # Run via Semaphore UI
│       ├── deployment/                        # Staging deploy/cleanup
│       ├── diagnostics/                       # Health checks & tests
│       ├── management/                        # Server maintenance
│       └── provisioning/                      # New server setup
├── roles/                                     # Ansible roles (SSH certs)
├── scripts/                                   # Monitoring & utilities
├── docs/                                      # MkDocs documentation source
└── mkdocs.yml                                 # Documentation config
```

---

## Documentation

Full documentation is available at **[your-org.github.io/devops-stack](https://your-org.github.io/devops-stack/)** and covers:

| Section | What You'll Learn |
|---------|-------------------|
| [Architecture Overview](https://your-org.github.io/devops-stack/architecture/overview/) | System design, network topology, data flow |
| [Infrastructure Services](https://your-org.github.io/devops-stack/architecture/services/) | Each Docker service explained |
| [CI/CD Pipeline](https://your-org.github.io/devops-stack/guides/cicd-pipeline/) | GitHub Actions deployment workflow |
| [Secrets Management](https://your-org.github.io/devops-stack/guides/secrets-management/) | Three-layer secret architecture |
| [Staging Deployments](https://your-org.github.io/devops-stack/guides/staging-deployments/) | Per-branch isolated environments |
| [SSH Certificates](https://your-org.github.io/devops-stack/guides/ssh-certificates/) | Zero-trust SSH with Smallstep CA |

---

## Key Design Decisions

| Decision | Choice | Why |
|----------|--------|-----|
| **Access Model** | VPN-only (WireGuard) | Zero public attack surface for DevOps services |
| **Secrets** | Self-hosted Infisical | Full control, no SaaS dependency for secrets |
| **SSH Auth** | Short-lived certificates | No static keys to rotate, auto-expiring access |
| **Deployment** | GitOps via GitHub Actions | Auditable, reproducible, with auto-rollback |
| **TLS** | Let's Encrypt + DNS-01 | Automated renewal, works behind VPN (no HTTP challenge needed) |
| **IaC** | Ansible + Semaphore | Agentless, human-readable, with web UI for operators |

---

## Requirements

- **One Linux server** (Ubuntu 22.04+ recommended) with Docker installed
- **WireGuard VPN** account and setup key
- **Cloudflare** DNS zone (for Let's Encrypt DNS-01 challenges)
- **GitHub** repository with Actions enabled
- **Domain** with DNS managed by Cloudflare

---

## License

MIT
