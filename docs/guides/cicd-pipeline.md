# CI/CD Pipeline

The DevOps Stack uses **GitHub Actions** as its deployment control plane. This page documents every workflow, trigger, and step.

---

## Workflows Overview

```mermaid
graph LR
    subgraph "Workflows"
        W1["deploy-devops-infrastructure.yml<br/>Main deployment"]
        W2["pr-checks.yml<br/>PR validation"]
        W3["renew-letsencrypt-certificates.yml<br/>Monthly cert renewal"]
    end

    PR["Pull Request"] -->|"auto"| W2
    PUSH["Push to production"] -->|"auto"| W1
    CMD["/deploy comment"] -->|"auto"| W1
    CRON["Monthly cron"] -->|"auto"| W3
    MANUAL["Manual trigger"] -->|"button"| W1 & W3
```

---

## 1. Deployment Workflow

**File:** `.github/workflows/deploy-devops-infrastructure.yml`

### Triggers

| Trigger | When | Use Case |
|---------|------|----------|
| `push` to `production` | Merge a PR | Standard deployment |
| `/deploy` PR comment | During review | Deploy a branch for testing |
| `workflow_dispatch` | GitHub UI button | Manual re-deploy |

### Pipeline Stages

```mermaid
graph TD
    subgraph "Stage 1: Pre-Validation (Local)"
        V1["Validate Docker Compose<br/>syntax"]
        V2["Validate shell scripts<br/>(bash -n)"]
    end

    subgraph "Stage 2: VPN Connection"
        V3["Install WireGuard client"]
        V4["Authenticate with<br/>VPN_SETUP_KEY"]
        V5["Wait for route<br/>propagation (10 retries)"]
    end

    subgraph "Stage 3: Server Checks"
        V6["Verify Docker running"]
        V7["Verify .env exists"]
        V8["Verify data dirs exist"]
    end

    subgraph "Stage 4: Backup"
        V9["Backup current<br/>docker-compose.yml"]
        V10["Backup current<br/>scripts/"]
        V11["Keep last 10<br/>backups"]
    end

    subgraph "Stage 5: Deploy"
        V12["Generate .env<br/>from GitHub Secrets"]
        V13["Create deployment<br/>package (tar)"]
        V14["Transfer to server<br/>via SSH"]
        V15["docker compose up -d"]
    end

    subgraph "Stage 6: Verify"
        V16["Health check:<br/>Infisical /api/status"]
        V17["Health check:<br/>Semaphore /api/ping"]
    end

    subgraph "Stage 7: Rollback (on failure)"
        V18["Restore from<br/>latest backup"]
        V19["docker compose up -d"]
    end

    V1 & V2 --> V3 --> V4 --> V5
    V5 --> V6 --> V7 --> V8
    V8 --> V9 & V10 & V11
    V11 --> V12 --> V13 --> V14 --> V15
    V15 --> V16 & V17

    V16 & V17 -->|"❌ Fail"| V18 --> V19
    V16 & V17 -->|"✅ Pass"| DONE["Deployment Complete"]

    style V18 fill:#dc3545,stroke:#fff,color:#fff
    style V19 fill:#dc3545,stroke:#fff,color:#fff
    style DONE fill:#28a745,stroke:#fff,color:#fff
```

### What Gets Deployed

| File | Source (Repo) | Destination (Server) |
|------|---------------|---------------------|
| `docker-compose.prod.yml` | `docker/devops-server/` | `/opt/devops-stack/docker-compose.yml` |
| `traefik-tls.yml` | `docker/devops-server/` | `/opt/devops-stack/traefik-tls.yml` |
| `scripts/*` | `scripts/` | `/opt/devops-stack/scripts/` |
| `.env` | Generated from GitHub Secrets | `/opt/devops-stack/.env` |

### What Is NEVER Deployed

| Path | Why |
|------|-----|
| `data/` volumes | Contains live databases, certs, and state |
| `certs/` | Managed by the cert renewal workflow |
| Ansible playbooks | Synced separately to `/opt/infrastructure/` |

### .env Generation

The workflow generates the `.env` file by writing GitHub Secrets values:

```bash
# Simplified — actual workflow writes all variables
cat > /opt/devops-stack/.env << 'EOF'
POSTGRES_PASSWORD=${DEVOPS_POSTGRES_PASSWORD}
REDIS_PASSWORD=${DEVOPS_REDIS_PASSWORD}
INFISICAL_ENCRYPTION_KEY=${DEVOPS_INFISICAL_ENCRYPTION_KEY}
# ... all service credentials
EOF
chmod 600 /opt/devops-stack/.env
chown root:root /opt/devops-stack/.env
```

### Auto-Rollback

If any health check fails after deployment:

1. The latest backup is restored (`docker-compose.yml.backup-{timestamp}`)
2. `docker compose up -d` restarts services with the previous config
3. The workflow reports failure with rollback details

### VPN Lifecycle

```mermaid
sequenceDiagram
    participant GA as GitHub Runner
    participant NB as WireGuard Mesh

    GA->>NB: vpn connect (setup key auth)
    Note over GA,NB: Peer: github-runner-devops-deploy-{run_id}
    GA->>GA: Wait for route (10 retries, 5s each)
    GA->>GA: Execute deployment
    GA->>NB: wireguard down (auto-cleanup)
    Note over NB: Ephemeral peer removed
```

---

## 2. PR Checks Workflow

**File:** `.github/workflows/pr-checks.yml`  
**Trigger:** Pull request to `production` branch

### Parallel Validation Jobs

```mermaid
graph LR
    PR["Pull Request"] --> J1 & J2 & J3 & J4

    J1["Validate YAML<br/>• actionlint (workflows)<br/>• docker compose config<br/>• ansible-inventory --list"]
    J2["Validate Ansible<br/>• --syntax-check (all playbooks)<br/>• ansible-lint (warnings)"]
    J3["Validate Scripts<br/>• bash -n (syntax)<br/>• ShellCheck (warnings)"]
    J4["Check Docs<br/>• README.md exists<br/>• docs/README.md exists<br/>• SECRETS_SETUP.md exists"]

    J1 & J2 & J3 & J4 --> SUM["Summary Job<br/>Posts change counts to PR"]
```

All four jobs run **in parallel** for fast feedback. The summary job waits for all results and posts a comment on the PR.

### Validation Details

=== "YAML"

    ```bash
    # GitHub Actions workflow validation
    actionlint .github/workflows/*.yml

    # Docker Compose syntax
    docker compose -f docker/devops-server/docker-compose.prod.yml config --quiet

    # Ansible inventory
    ansible-inventory -i inventory/devops-servers.yml --list
    ```

=== "Ansible"

    ```bash
    # Syntax check every playbook
    find playbooks/ -name "*.yml" -exec \
      ansible-playbook --syntax-check {} \;

    # Lint (warnings only, non-blocking)
    ansible-lint playbooks/ || true
    ```

=== "Shell"

    ```bash
    # Syntax validation
    find scripts/ -name "*.sh" -exec bash -n {} \;

    # ShellCheck (warnings only, non-blocking)
    shellcheck scripts/*.sh || true
    ```

=== "Docs"

    ```bash
    # Required files must exist
    test -f README.md
    test -f docs/README.md
    test -f .github/SECRETS_SETUP.md
    ```

---

## 3. Certificate Renewal Workflow

**File:** `.github/workflows/renew-letsencrypt-certificates.yml`  
**Trigger:** Monthly cron (1st of month, 00:00 UTC) or manual

```mermaid
sequenceDiagram
    participant CRON as Cron Trigger
    participant GA as GitHub Actions
    participant VPN as WireGuard VPN
    participant SRV as DevOps Server
    participant CF as Cloudflare
    participant LE as Let's Encrypt
    participant DC as Discord

    CRON->>GA: Monthly trigger
    GA->>VPN: Connect to mesh

    GA->>SRV: Run Ansible playbook
    SRV->>CF: Create TXT records
    SRV->>LE: Request certificates
    LE->>CF: Verify DNS challenge
    LE-->>SRV: Issue certificates
    SRV->>SRV: Install certs + reload Traefik

    alt Success
        GA->>DC: ✅ Certificates renewed
    else Failure
        GA->>DC: ❌ Renewal failed
    end

    GA->>VPN: Disconnect
```

### Manual Override

The workflow accepts a `force_renewal` parameter to force renewal even if certificates haven't expired:

```yaml
workflow_dispatch:
  inputs:
    force_renewal:
      description: 'Force certificate renewal'
      type: boolean
      default: false
```

---

## Required GitHub Secrets

| Secret | Used By | Purpose |
|--------|---------|---------|
| `DEVOPS_SERVER_IP` | Deploy, Certs | Server VPN IP address |
| `DEVOPS_SERVER_SSH_KEY` | Deploy, Certs | SSH private key for server access |
| `VPN_SETUP_KEY` | Deploy, Certs | WireGuard VPN authentication |
| `VPN_MANAGEMENT_URL` | Deploy, Certs | WireGuard VPN management server URL |
| `DEVOPS_POSTGRES_PASSWORD` | Deploy | Infisical PostgreSQL password |
| `DEVOPS_REDIS_PASSWORD` | Deploy | Infisical Redis password |
| `DEVOPS_INFISICAL_ENCRYPTION_KEY` | Deploy | Infisical data encryption key |
| `DEVOPS_SEMAPHORE_DB_PASSWORD` | Deploy | Semaphore PostgreSQL password |
| `DEVOPS_SEMAPHORE_ADMIN_EMAIL` | Deploy | Semaphore admin account |
| `DEVOPS_SEMAPHORE_ADMIN_PASSWORD` | Deploy | Semaphore admin password |
| `DEVOPS_INFISICAL_CLIENT_ID` | Deploy | Infisical Machine Identity |
| `DEVOPS_INFISICAL_CLIENT_SECRET` | Deploy | Infisical Machine Identity |
| `DEVOPS_SMTP_*` | Deploy | Email sending configuration |
| `CLOUDFLARE_API_TOKEN` | Certs | DNS-01 challenge |
| `CLOUDFLARE_ZONE_ID` | Certs | DNS zone identifier |
| `DISCORD_WEBHOOK_URL` | Certs | Notification endpoint |

See [Configuration Reference](../reference/configuration.md) for the complete list with descriptions.

---

## Next Steps

- [Secrets Management](secrets-management.md) — How secrets flow from GitHub to the server
- [Configuration Reference](../reference/configuration.md) — Complete secret and variable reference
