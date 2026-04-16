# Playbook Catalog

Complete reference of all **25 Ansible playbooks** organized by category.

---

## Categories

```mermaid
graph LR
    subgraph "Local Playbooks"
        L["7 playbooks<br/>Run from your machine"]
    end

    subgraph "Semaphore Playbooks"
        D["Deployment (2)"]
        DG["Diagnostics (7)"]
        M["Management (5)"]
        P["Provisioning (2)"]
        E["Examples (1)"]
    end

    L --> D
    L --> DG
    L --> M
    L --> P

    style L fill:#4a9eff,stroke:#fff,color:#fff
    style D fill:#2d6a4f,stroke:#fff,color:#fff
    style DG fill:#f4a261,stroke:#333,color:#333
```

---

## Local Playbooks

Run from your local machine with `ansible-playbook`. These manage the DevOps server itself.

### Core Stack

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `deploy-devops-stack.yml` | Deploy the full Docker Compose stack (all 8 services) | `devops-servers.yml` |
| `initialize-devops-env.yml` | Generate `/opt/devops-stack/.env` with all service credentials | `devops-servers.yml` |

#### Deploy the Stack

```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/deploy-devops-stack.yml
```

#### Initialize Environment

```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-devops-env.yml
```

### SSL

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `setup-letsencrypt-certificates.yml` | Generate Let's Encrypt certs via DNS-01/Cloudflare | `devops-servers.yml` |

#### Generate SSL Certificates

```bash
export CLOUDFLARE_API_TOKEN="your-token"
export CLOUDFLARE_ZONE_ID="your-zone-id"

ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/setup-letsencrypt-certificates.yml
```

### SSH & Keys

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `setup-devops-ssh-keys.yml` | Generate Ed25519 key pair, deploy to staging servers | `devops-servers.yml` |
| `initialize-smallstep-ca.yml` | Bootstrap Smallstep CA for SSH certificate-based auth | `devops-servers.yml` |
| `install-step-cli.yml` | Install Smallstep CLI on DevOps host | `devops-servers.yml` |
| `fix-step-ca-permissions.yml` | Fix step-ca data directory ownership (1001:1001) | `devops-servers.yml` |

#### Initialize Smallstep CA

```bash
ansible-playbook playbooks/local/initialize-smallstep-ca.yml
```

### CLI Tools

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `setup-infisical-cli.yml` | Install Infisical CLI on DevOps host | `devops-servers.yml` |

---

## Semaphore Deployment Playbooks

Run from Semaphore UI. These manage staging environments.

### Deployment

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `deploy-staging.yml` | Full staging deployment (7 phases) | `staging-servers.yml` |
| `cleanup-staging.yml` | Complete teardown of a staging environment | `staging-servers.yml` |

```mermaid
graph LR
    DEPLOY["deploy-staging.yml"] --> P1["1. Prepare"]
    P1 --> P2["2. Database"]
    P2 --> P3["3. Secrets"]
    P3 --> P4["4. Backend"]
    P4 --> P5["5. Frontend"]
    P5 --> P6["6. SSL"]
    P6 --> P7["7. Health Check"]

    CLEAN["cleanup-staging.yml"] --> C1["Remove app files"]
    C1 --> C2["Drop database"]
    C2 --> C3["Remove Nginx config"]
    C3 --> C4["Remove SSL certs"]

    style DEPLOY fill:#2d6a4f,stroke:#fff,color:#fff
    style CLEAN fill:#dc3545,stroke:#fff,color:#fff
```

### Examples

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `deploy-with-certificates-example.yml` | SSH cert-based deployment via Smallstep CA | `staging-servers.yml` |

---

## Semaphore Diagnostic Playbooks

Read-only playbooks for troubleshooting and verification.

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `test-devops-connectivity.yml` | Verify Semaphore → staging SSH via VPN | `staging-servers.yml` |
| `test-semaphore-staging-connectivity.yml` | Verify Semaphore → staging via step-ca certs | `staging-servers.yml` |
| `diagnose-staging-server.yml` | Comprehensive read-only health check | `staging-servers.yml` |
| `diagnose-staging.yml` | Diagnose specific deployment health | `staging-servers.yml` |
| `test-infisical-api.yml` | Test Infisical API (auth, CRUD, secrets) | `devops-servers.yml` |
| `test-infisical-cli.yml` | Test Infisical CLI (install, auth, export) | `devops-servers.yml` |
| `test-deploy-phases-1-3.yml` | Test deployment phases 1–7 end-to-end | `staging-servers.yml` |

### Run a Diagnostic

From Semaphore UI, create a task with the diagnostic playbook. Or run locally:

```bash
ansible-playbook -i inventory/staging-servers.yml \
  playbooks/semaphore-devops/diagnostics/diagnose-staging-server.yml
```

---

## Semaphore Management Playbooks

Server management and maintenance tasks.

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `install-staging-cli-tools.yml` | Install Infisical CLI on staging | `staging-servers.yml` |
| `install-cockpit.yml` | Install Cockpit web management UI | `staging-servers.yml` |
| `audit-staging-runtimes.yml` | Audit all PHP/Node versions, FPM pools, PM2 | `staging-servers.yml` |
| `install-runtime-version.yml` | Install a new PHP or Node.js version on demand | `staging-servers.yml` |
| `update-php-settings.yml` | Update PHP-FPM settings (memory, upload, opcache) | `staging-servers.yml` |

---

## Semaphore Provisioning Playbooks

One-time server setup playbooks.

| Playbook | Purpose | Inventory |
|----------|---------|-----------|
| `provision-staging-server.yml` | Full bare-metal provisioning (Nginx, Redis, PHP, Node, PM2) | `staging-servers.yml` |
| `configure-staging-ssh-ca-trust.yml` | Configure sshd to trust Smallstep CA certificates | `staging-servers.yml` |

---

## Ansible Role

### `smallstep-ssh-cert`

Reusable role for SSH certificate-based authentication.

| Variable | Default | Description |
|----------|---------|-------------|
| `step_ca_url` | `http://step-ca:9000` | Smallstep CA URL |
| `cert_ttl` | `30m` | Certificate time-to-live |
| `cert_principal` | `root` | SSH principal (username) |
| `cert_type` | `host` | Certificate type (`host` or `user`) |

Usage in a playbook:

```yaml
- hosts: staging
  roles:
    - role: smallstep-ssh-cert
      vars:
        step_ca_url: "http://step-ca:9000"
        cert_ttl: "5m"
```

See [SSH Certificates](../guides/ssh-certificates.md) for the full guide.

---

## Inventory Files

| File | Groups | Hosts |
|------|--------|-------|
| `devops-servers.yml` | `devops` | DevOps server (VPN IP) |
| `staging-servers.yml` | `staging` | Staging server (VPN IP) |

---

## Next Steps

- [Quick Start](../getting-started/quickstart.md) — Deploy the stack step by step
- [Configuration Reference](configuration.md) — All environment variables and settings
