# Infrastructure Services

The DevOps Stack runs **8 Docker containers** on a single host, orchestrated by Docker Compose and routed through Traefik.

---

## Service Map

```mermaid
graph TB
    subgraph "Reverse Proxy"
        TRF["Traefik<br/>:80 / :443 / :8080"]
    end

    subgraph "Secret Management"
        INF["Infisical<br/>:8080"]
        PG1[("PostgreSQL 15<br/>(Infisical)")]
        RD[("Redis 7<br/>(Infisical)")]
        INF --> PG1 & RD
    end

    subgraph "CI/CD Automation"
        SEM["Semaphore UI<br/>:3000"]
        PG2[("PostgreSQL 15<br/>(Semaphore)")]
        SEM --> PG2
    end

    subgraph "Container Management"
        PORT["Portainer CE<br/>:9000"]
    end

    subgraph "Certificate Authority"
        STEP["Smallstep CA<br/>:9000"]
    end

    TRF -->|"devops-infisical.*"| INF
    TRF -->|"devops-semaphore.*"| SEM
    TRF -->|"devops-portainer.*"| PORT
    TRF -->|"step-ca.*"| STEP
```

---

## Traefik — Reverse Proxy & TLS

| Property | Value |
|----------|-------|
| **Image** | `traefik:latest` |
| **Ports** | `80` (HTTP), `443` (HTTPS), `8080` (dashboard) |
| **Role** | Route HTTPS traffic to internal services by hostname |

Traefik uses **Docker label-based auto-discovery** — services register themselves via labels in `docker-compose.prod.yml`. No separate Traefik config file needed per service.

### TLS Configuration

Managed via `traefik-tls.yml`:

- **Minimum version**: TLS 1.2
- **Cipher suites**: ECDHE+AES-GCM, ECDHE+ChaCha20 (modern, strong)
- **Certificates**: File-based (loaded from `/opt/devops-stack/certs/`)
- **Renewal**: Automated via GitHub Actions + Let's Encrypt DNS-01

```yaml
# Routing example (from docker-compose labels)
traefik.http.routers.infisical-secure.rule: "Host(`devops-infisical.example.com`)"
traefik.http.routers.infisical-secure.tls: "true"
traefik.http.services.infisical.loadbalancer.server.port: "8080"
```

---

## Infisical — Secret Management

| Property | Value |
|----------|-------|
| **Image** | `infisical/infisical:latest` |
| **Internal Port** | `8080` |
| **Database** | PostgreSQL 15 (`infisical-postgres`) |
| **Cache** | Redis 7 (`infisical-redis`) |
| **Network** | `traefik-public` + `infisical-backend` |

Infisical is the **single source of truth for application secrets**. It provides:

- Web UI for managing secrets per project/environment
- REST API for programmatic access
- Machine Identity authentication for CI/CD
- CLI for secret injection into deployments

### How It Fits In

```mermaid
graph LR
    SEM["Semaphore<br/>(CI/CD)"] -->|"Machine Identity<br/>Auth"| INF["Infisical API"]
    INF -->|"Export secrets"| ENV[".env files"]
    ENV -->|"Deploy to"| STG["Staging Servers"]
    DEV["Developer"] -->|"Web UI"| INF
```

The Infisical backend network is **internal** — its PostgreSQL and Redis instances are not reachable from any other container or external network.

### Key Environment Variables

| Variable | Purpose |
|----------|---------|
| `ENCRYPTION_KEY` | Encrypts secrets at rest |
| `AUTH_SECRET` | JWT signing key |
| `SMTP_*` | Email notifications |
| `SITE_URL` | Public URL for the web UI |

---

## Semaphore UI — Ansible Automation

| Property | Value |
|----------|-------|
| **Image** | `semaphoreui/semaphore:latest` |
| **Internal Port** | `3000` |
| **Database** | PostgreSQL 15 (`semaphore-postgres`) |

Semaphore provides a **web interface for running Ansible playbooks**. It replaces Ansible Tower / AWX with a lightweight, self-hosted alternative.

### Capabilities

- Run playbooks from a Git repository
- Manage inventories and credentials
- View execution history and logs
- Trigger playbooks manually or via webhook

### Bind Mounts

Semaphore integrates with the host via bind mounts:

```yaml
volumes:
  # Workspace (this repo, synced to server)
  - /opt/infrastructure:/workspace:ro
  # CLI tools installed on the host
  - /usr/bin/infisical:/usr/bin/infisical:ro
  - /usr/local/bin/step:/usr/local/bin/step:ro
  # Smallstep CA data (for SSH cert operations)
  - /opt/devops-stack/data/step-ca:/home/semaphore/.step:ro
```

This means Semaphore can:

- Run Infisical CLI commands to fetch/set secrets
- Issue SSH certificates via Smallstep CA

---

## Portainer — Container Management

| Property | Value |
|----------|-------|
| **Image** | `portainer/portainer-ce:latest` |
| **Internal Port** | `9000` |
| **Docker Socket** | `/var/run/docker.sock` (read-write) |

Portainer provides a **visual Docker management dashboard** for operators who prefer a GUI over CLI.

!!! note "Optional Service"
    Portainer is included for convenience. It can be removed from the stack without affecting any other service.

---

## Smallstep CA — SSH Certificate Authority

| Property | Value |
|----------|-------|
| **Image** | `smallstep/step-ca:0.27.4` |
| **Internal Port** | `9000` |
| **Data** | `/opt/devops-stack/data/step-ca` |
| **Features** | SSH certificates, remote management |

Smallstep CA replaces static SSH keys with **short-lived, auto-expiring certificates**:

```mermaid
sequenceDiagram
    participant SEM as Semaphore
    participant CA as Smallstep CA
    participant STG as Staging Server

    SEM->>CA: Request SSH certificate<br/>(provisioner token)
    CA-->>SEM: Signed certificate<br/>(5-minute TTL)
    SEM->>STG: SSH with certificate
    STG->>STG: Verify cert against<br/>trusted CA public key
    Note over SEM,STG: Certificate expires automatically.<br/>No keys to rotate or revoke.
```

### Why Certificates Over Keys?

| Aspect | Static SSH Keys | SSH Certificates |
|--------|----------------|------------------|
| **Lifetime** | Permanent (until manually revoked) | Auto-expires (configurable TTL) |
| **Rotation** | Manual, error-prone | Automatic, every deployment |
| **Revocation** | Must update `authorized_keys` on every server | Simply stop issuing new certs |
| **Audit** | No built-in tracking | CA logs every issuance |
| **Blast radius** | Compromised key = permanent access | Compromised cert = access expires in minutes |

---

## Database Architecture

The stack runs **two isolated PostgreSQL instances** — one per application:

| Database | Serves | Network | Data Path |
|----------|--------|---------|-----------|
| `infisical-postgres` | Infisical | `infisical-backend` (internal) | `data/postgres/` |
| `semaphore-postgres` | Semaphore | `traefik-public` | `data/semaphore-postgres/` |

Both use PostgreSQL 15 Alpine with health checks (`pg_isready`) and restart policies (`unless-stopped`).

!!! info "Why Two Databases?"
    Isolation by design. If Semaphore's database has issues, Infisical (your secrets) remains unaffected, and vice versa.

---

## Service Dependencies

```mermaid
graph TD
    INF["Infisical"] -->|"depends_on: healthy"| PG1["infisical-postgres"]
    INF -->|"depends_on: healthy"| RD["infisical-redis"]
    SEM["Semaphore"] -->|"depends_on: healthy"| PG2["semaphore-postgres"]
    PORT["Portainer"] -.->|"no dependencies"| NONE1[" "]
    STEP["Smallstep CA"] -.->|"no dependencies"| NONE2[" "]
    TRF["Traefik"] -.->|"no dependencies"| NONE3[" "]

    style NONE1 fill:none,stroke:none
    style NONE2 fill:none,stroke:none
    style NONE3 fill:none,stroke:none
```

Docker Compose health checks ensure services only start when their databases are ready. All services use `restart: unless-stopped` for automatic recovery.

---

## Next Steps

- [Network & Security](network-security.md) — VPN mesh topology and access model
- [CI/CD Pipeline](../guides/cicd-pipeline.md) — How GitHub Actions deploys this stack
