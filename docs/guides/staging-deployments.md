# Staging Deployments

The DevOps Stack supports **per-branch isolated staging environments** — each Git branch gets its own domain, database, secrets, and application instances on a shared staging server.

---

## How It Works

```mermaid
graph TB
    subgraph "Developer"
        BR["Create branch:<br/>feature/login-redesign"]
    end

    subgraph "Semaphore UI"
        SEM["Run deploy-staging.yml<br/>dns_prefix=login-redesign<br/>branch_name=feature/login-redesign"]
    end

    subgraph "Staging Server"
        subgraph "login-redesign"
            API1["login-redesign-api.staging.example.com<br/>/var/www/login-redesign/api"]
            APP1["login-redesign-app.staging.example.com<br/>/var/www/login-redesign/app"]
        end
        subgraph "payment-flow"
            API2["payment-flow-api.staging.example.com"]
            APP2["payment-flow-app.staging.example.com"]
        end
        NGINX["Nginx<br/>(routing)"]
        NGINX --> API1 & APP1 & API2 & APP2
    end

    subgraph "Shared Services"
        PS["Database<br/>(per-branch DB password)"]
        INF["Infisical<br/>(per-branch secrets project)"]
        CF["Cloudflare<br/>(per-branch DNS records)"]
    end

    BR --> SEM
    SEM -->|"1. Create DNS"| CF
    SEM -->|"2. Create secrets"| INF
    SEM -->|"3. Create DB password"| PS
    SEM -->|"4. Deploy code"| API1 & APP1
```

---

## Deployment Architecture

Each staging deployment creates a fully isolated environment:

| Component | Isolation Strategy |
|-----------|-------------------|
| **DNS** | `{prefix}-api.staging.example.com` / `{prefix}-app.staging.example.com` |
| **Files** | `/var/www/{prefix}/api/` and `/var/www/{prefix}/app/` |
| **Database** | Shared Database DB, unique credentials per branch |
| **Secrets** | Dedicated Infisical project: `{prefix}-staging` |
| **Redis** | Shared instance, prefixed keys: `{prefix}_cache_*`, `{prefix}_horizon_*` |
| **SSL** | Per-domain Let's Encrypt certificate (DNS-01) |
| **PM2** | Named process: `{prefix}-app` on unique port |

### Directory Structure

```
/var/www/
├── login-redesign/
│   ├── api/              # Laravel backend
│   │   ├── .env          # From Infisical /backend
│   │   └── ...
│   └── app/              # Next.js frontend
│       ├── .env          # From Infisical /frontend
│       └── ...
├── payment-flow/
│   ├── api/
│   └── app/
└── ...
```

---

## Deployment Phases

The `deploy-staging.yml` playbook runs through **8 phases**:

```mermaid
graph TD
    P1["Phase 1: Preparation<br/>Validate inputs, check branches exist"]
    P2["Phase 2: DNS<br/>Create Cloudflare A records → VPN IP"]
    P3["Phase 3: Secrets<br/>Create Infisical project,<br/>copy template, create DB password"]
    P4["Phase 4: Backend<br/>Clone repo, composer install,<br/>write .env, run migrations"]
    P5["Phase 5: Frontend<br/>Clone repo, npm install,<br/>write .env, npm build, PM2 start"]
    P6["Phase 6: Web Server<br/>Generate Nginx configs,<br/>PHP-FPM pool, SSL certificates"]
    P7["Phase 7: Services<br/>Restart Nginx, PHP-FPM, PM2"]
    P8["Phase 8: Verification<br/>Health checks, summary"]

    P1 --> P2 --> P3 --> P4 --> P5 --> P6 --> P7 --> P8

    style P1 fill:#4a9eff,stroke:#fff,color:#fff
    style P2 fill:#4a9eff,stroke:#fff,color:#fff
    style P3 fill:#4a9eff,stroke:#fff,color:#fff
    style P4 fill:#2d6a4f,stroke:#fff,color:#fff
    style P5 fill:#2d6a4f,stroke:#fff,color:#fff
    style P6 fill:#f4a261,stroke:#333,color:#333
    style P7 fill:#f4a261,stroke:#333,color:#333
    style P8 fill:#28a745,stroke:#fff,color:#fff
```

### Phase Details

=== "Phase 1: Preparation"

    - Validate `dns_prefix` and `branch_name` are provided
    - Check if the branch exists in both backend and frontend repos
    - Fall back to `staging` branch if the branch doesn't exist in one repo

=== "Phase 2: DNS"

    - Create Cloudflare A records pointing to the staging server's VPN IP
    - `{prefix}-api.staging.example.com` → staging server IP
    - `{prefix}-app.staging.example.com` → staging server IP

=== "Phase 3: Secrets"

    - Authenticate to Infisical with Machine Identity
    - Create project `{prefix}-staging` (if new)
    - Create `/backend` and `/frontend` secret folders
    - Copy secrets from template project
    - Override deployment-specific values (URLs, DB credentials, Redis prefixes)
    - Create Database database password for the branch

=== "Phase 4: Backend"

    - Clone/update Git repository
    - Install Composer dependencies (with private package registry)
    - Export `.env` from Infisical `/backend` path
    - Run Laravel migrations

=== "Phase 5: Frontend"

    - Clone/update Git repository
    - Install npm dependencies
    - Export `.env` from Infisical `/frontend` path
    - Build Next.js application
    - Start/restart PM2 process

=== "Phase 6: Web Server"

    - Generate Nginx server blocks from templates
    - Create PHP-FPM pool configuration
    - Obtain SSL certificates via Certbot (DNS-01 challenge)

=== "Phase 7: Services"

    - Reload Nginx configuration
    - Restart PHP-FPM pool
    - Ensure PM2 process is running

=== "Phase 8: Verification"

    - Health check backend API
    - Health check frontend app
    - Print deployment summary with URLs

---

## Cleanup

The `cleanup-staging.yml` playbook tears down a staging environment:

```mermaid
graph TD
    C1["Stop PM2 process"]
    C2["Remove Nginx config"]
    C3["Remove PHP-FPM pool"]
    C4["Delete SSL certificates"]
    C5["Remove DNS records"]
    C6["Delete Database password"]
    C7["Delete Infisical project"]
    C8["Remove files from /var/www/{prefix}/"]

    C1 --> C2 --> C3 --> C4 --> C5 --> C6 --> C7 --> C8
```

Usage via Semaphore:

```bash
# Extra variables in Semaphore task:
dns_prefix: "login-redesign"
```

---

## Shared Services

Multiple staging deployments share these resources:

```mermaid
graph TB
    subgraph "Per-Deployment (Isolated)"
        D1["Deployment A<br/>Files, Nginx, PM2, SSL, Secrets"]
        D2["Deployment B"]
        D3["Deployment C"]
    end

    subgraph "Shared (Prefixed)"
        REDIS["Redis<br/>Key prefix: {prefix}_*"]
        DB["Database<br/>Same DB, unique credentials"]
    end

    subgraph "Shared (Global)"
        NGINX["Nginx<br/>(routing)"]
        PHP["PHP-FPM<br/>(per-pool)"]
    end

    D1 & D2 & D3 --> REDIS & DB
    D1 & D2 & D3 --> NGINX & PHP
```

### Redis Isolation

Each deployment uses unique Redis prefixes to prevent key collisions:

| Prefix Type | Pattern | Example |
|-------------|---------|---------|
| Cache | `{prefix}_cache_*` | `loginredesign_cache_users` |
| Horizon | `{prefix}_horizon_*` | `loginredesign_horizon_queue` |
| Session | `{prefix}_` | `loginredesign_session_abc123` |

---

## Running a Deployment

### From Semaphore UI

1. Navigate to **Semaphore UI** → **Task Templates**
2. Select **deploy-staging**
3. Set extra variables:

```json
{
  "dns_prefix": "login-redesign",
  "branch_name": "feature/login-redesign"
}
```

4. Run the task

### Required Environment Variables

These must be configured in Semaphore's environment:

| Variable | Source |
|----------|--------|
| `INFISICAL_API_URL` | Infisical instance URL |
| `INFISICAL_CLIENT_ID` | Machine Identity |
| `INFISICAL_CLIENT_SECRET` | Machine Identity |
| `DATABASE_SERVICE_TOKEN` | Database API |
| `DATABASE_SERVICE_TOKEN_ID` | Database API |
| `CLOUDFLARE_API_TOKEN` | DNS management |
| `CLOUDFLARE_ZONE_ID` | DNS zone ID |
| `REPMAN_TOKEN` | Private Composer packages |

---

## Next Steps

- [Secrets Management](secrets-management.md) — How secrets flow to staging
- [SSH Certificates](ssh-certificates.md) — Secure server access
- [Playbook Catalog](../reference/playbook-catalog.md) — All available playbooks
