# Provider System — Architecture Roadmap

!!! info "Status: Planning"
    This document captures the architecture vision for the pluggable provider system and Next.js dashboard. Not yet implemented.

## Vision

The DevOps Stack is designed as a **vendor-agnostic boilerplate**. Instead of hardcoding specific services (e.g., one database provider, one VPN vendor), the stack will support **pluggable providers** — adapters that implement a standard interface for each infrastructure concern.

A **Next.js dashboard** will serve as the control plane, letting teams configure which providers are active, trigger deployments, and monitor infrastructure health.

---

## Architecture Overview

```mermaid
graph TB
    subgraph Dashboard["Next.js Dashboard (Control Plane)"]
        UI[Web UI]
        API[API Routes]
        Config[Provider Config]
    end

    subgraph Providers["Provider Adapters"]
        subgraph DB["Database Providers"]
            PS[PlanetScale]
            NE[Neon]
            SU[Supabase]
            PG[Self-hosted Postgres]
        end
        subgraph VPN["VPN Providers"]
            WG[WireGuard]
            TS[Tailscale]
            NB[Netbird]
        end
        subgraph DNS["DNS Providers"]
            CF[Cloudflare]
            R53[AWS Route53]
            DO[DigitalOcean DNS]
        end
    end

    subgraph Stack["DevOps Stack (Execution Layer)"]
        SEM[Semaphore]
        ANS[Ansible Playbooks]
        GHA[GitHub Actions]
    end

    UI --> API
    API --> Config
    Config --> Providers
    API -->|Trigger| SEM
    SEM --> ANS
    GHA -->|Deploy| Stack
```

---

## Provider Interface

Each provider category implements a standard interface. The playbooks and dashboard call the same operations regardless of which vendor is selected.

### Database Provider

| Operation | Description | Example (PlanetScale) | Example (Neon) |
|-----------|-------------|----------------------|----------------|
| `create_branch` | Create isolated DB branch | `pscale branch create` | Neon API: create branch |
| `delete_branch` | Remove DB branch | `pscale branch delete` | Neon API: delete branch |
| `create_credentials` | Generate connection credentials | `pscale password create` | Neon connection string |
| `run_migrations` | Execute schema migrations | `php artisan pscale:migrate` | `php artisan migrate` |
| `get_connection_url` | Return DSN/connection string | PlanetScale DSN | Neon pooler URL |

### VPN Provider

| Operation | Description |
|-----------|-------------|
| `connect` | Establish VPN connection |
| `disconnect` | Tear down VPN connection |
| `get_peer_ip` | Return peer's VPN IP |
| `health_check` | Verify VPN connectivity |

### DNS Provider

| Operation | Description |
|-----------|-------------|
| `create_record` | Create A/CNAME record |
| `delete_record` | Remove DNS record |
| `list_records` | List records for domain |
| `get_zone_id` | Return zone identifier |

---

## File Structure (Planned)

```
devops-stack/
├── dashboard/                          # Next.js control plane
│   ├── app/
│   │   ├── dashboard/                  # Main dashboard UI
│   │   ├── providers/                  # Provider configuration pages
│   │   ├── deployments/                # Deployment management
│   │   └── api/
│   │       ├── providers/              # Provider CRUD API
│   │       ├── deployments/            # Trigger Semaphore jobs
│   │       └── health/                 # Infrastructure health checks
│   ├── lib/
│   │   └── providers/
│   │       ├── interface.ts            # Base provider interfaces
│   │       ├── database/
│   │       │   ├── planetscale.ts      # PlanetScale adapter
│   │       │   ├── neon.ts             # Neon adapter
│   │       │   └── supabase.ts         # Supabase adapter
│   │       ├── vpn/
│   │       │   ├── wireguard.ts        # WireGuard adapter
│   │       │   └── tailscale.ts        # Tailscale adapter
│   │       └── dns/
│   │           ├── cloudflare.ts       # Cloudflare adapter
│   │           └── route53.ts          # AWS Route53 adapter
│   └── provider-config.json            # Active provider selection
│
├── playbooks/
│   └── providers/                      # Ansible modules per provider
│       ├── database/
│       │   ├── planetscale.yml
│       │   └── neon.yml
│       ├── vpn/
│       │   └── wireguard.yml
│       └── dns/
│           └── cloudflare.yml
│
└── docs/
    └── architecture/
        └── provider-system-roadmap.md  # ← You are here
```

---

## Dashboard Features (Planned)

### Phase 1 — Core
- [ ] Provider selection UI (pick DB, VPN, DNS vendor)
- [ ] Provider credential storage (via Infisical API)
- [ ] Deployment trigger (call Semaphore API)
- [ ] Deployment status view

### Phase 2 — Monitoring
- [ ] Infrastructure health dashboard
- [ ] Certificate expiry alerts (Smallstep + Let's Encrypt)
- [ ] Secret rotation reminders
- [ ] VPN peer status

### Phase 3 — Advanced
- [ ] Multi-environment management (staging, production)
- [ ] Deployment history and rollback
- [ ] Cost tracking per provider
- [ ] Team access controls

---

## Current Stack (Foundation)

The boilerplate currently supports **Laravel + Node.js** deployments with:

| Layer | Current | Pluggable in Future |
|-------|---------|-------------------|
| **Reverse Proxy** | Traefik | — |
| **Secrets** | Infisical | Vault, Doppler |
| **CI/CD** | Semaphore + GitHub Actions | — |
| **SSH Certs** | Smallstep CA | — |
| **VPN** | WireGuard (generic) | Tailscale, Netbird |
| **Database** | Generic (bring your own) | PlanetScale, Neon, Supabase |
| **DNS** | Cloudflare | Route53, DO DNS |
| **Monitoring** | Portainer | Grafana stack |

---

## Implementation Notes

- **Provider config** lives in a single JSON/YAML file, not scattered across playbooks
- **Ansible playbooks** use `include_tasks` to load the right provider module based on config
- **Dashboard API** reads provider config and calls the correct adapter
- **Credentials** stored in Infisical, never in provider config files
- **Each provider** is a standalone module — adding a new one doesn't touch existing code
