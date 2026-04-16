# Quick Start

Go from **zero to a fully deployed DevOps stack** in under an hour.

---

## Overview

```mermaid
graph LR
    S1["1. Prepare<br/>Server"] --> S2["2. Configure<br/>Secrets"]
    S2 --> S3["3. Deploy<br/>Stack"]
    S3 --> S4["4. Setup<br/>SSL"]
    S4 --> S5["5. Configure<br/>CI/CD"]

    style S1 fill:#4a9eff,stroke:#fff,color:#fff
    style S3 fill:#2d6a4f,stroke:#fff,color:#fff
    style S5 fill:#f4a261,stroke:#333,color:#333
```

---

## Step 1: Clone the Repository

```bash
git clone git@github.com:your-org/devops-stack.git
cd devops-stack
```

---

## Step 2: Set Up the Server

Provision a server (Ubuntu 22.04+ recommended) and install WireGuard VPN:

```bash
# On the server
# Install WireGuard VPN client on your server
# (adapt to your specific VPN solution)
wg-quick up wg0
```

Note the server's WireGuard VPN IP (e.g., `100.x.x.x`). All services will be accessible only through this VPN IP.

---

## Step 3: Configure GitHub Secrets

Add these secrets to your GitHub repository (Settings → Secrets → Actions):

| Secret | Description | Example |
|--------|-------------|---------|
| `DEVOPS_SSH_KEY` | SSH private key for the DevOps server | Ed25519 private key |
| `DEVOPS_HOST` | DevOps server VPN IP | `10.0.0.1` |
| `VPN_SETUP_KEY` | WireGuard VPN setup key | From VPN dashboard |
| `INFISICAL_TOKEN` | Infisical service token | From Infisical dashboard |
| `CLOUDFLARE_API_TOKEN` | Cloudflare DNS API token | DNS edit permissions |
| `CLOUDFLARE_ZONE_ID` | Cloudflare zone identifier | From domain overview |

See [Configuration Reference](../reference/configuration.md) for the complete list.

---

## Step 4: Initialize the Environment

Generate the `.env` file with all required service credentials:

```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-devops-env.yml
```

This creates `/opt/devops-stack/.env` with secrets for:
- Traefik dashboard
- Infisical (database, encryption, JWT, SMTP)
- Semaphore (database, admin user)
- Portainer

---

## Step 5: Deploy the Stack

```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/deploy-devops-stack.yml
```

This deploys all 8 Docker containers:

```mermaid
graph TB
    subgraph "Docker Compose Stack"
        TR["Traefik<br/>Reverse Proxy"]
        INF["Infisical<br/>Secrets Manager"]
        SEM["Semaphore<br/>Ansible UI"]
        PORT["Portainer<br/>Docker UI"]
        CA["Smallstep CA<br/>SSH Certificates"]
        IPG["Infisical<br/>PostgreSQL"]
        IR["Infisical<br/>Redis"]
        SPG["Semaphore<br/>PostgreSQL"]
    end

    TR --> INF
    TR --> SEM
    TR --> PORT
    TR --> CA
    INF --> IPG
    INF --> IR
    SEM --> SPG
```

---

## Step 6: Set Up SSL Certificates

Generate trusted Let's Encrypt certificates using DNS-01 challenge:

```bash
export CLOUDFLARE_API_TOKEN="your-token"
export CLOUDFLARE_ZONE_ID="your-zone-id"

ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/setup-letsencrypt-certificates.yml
```

---

## Step 7: Initialize Smallstep CA

Set up the SSH Certificate Authority:

```bash
ansible-playbook playbooks/local/initialize-smallstep-ca.yml
```

---

## Step 8: Set Up DNS Records

Point your domains to the server's VPN IP:

```bash
export CLOUDFLARE_API_TOKEN="your-token"
export CLOUDFLARE_ZONE_ID="your-zone-id"
export DEVOPS_VPN_IP="100.x.x.x"

ansible-playbook playbooks/local/migrate-to-cloudflare-dns-vpn-only.yml
```

---

## Step 9: Verify

Access the services through your VPN:

| Service | URL | Default Port |
|---------|-----|-------------|
| **Infisical** | `https://devops-infisical.example.com` | 443 |
| **Semaphore** | `https://devops-semaphore.example.com` | 443 |
| **Portainer** | `https://devops-portainer.example.com` | 443 |
| **Smallstep CA** | `https://step-ca.example.com` | 443 |

Run diagnostics to confirm everything works:

```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/semaphore-devops/diagnostics/test-devops-connectivity.yml
```

---

## Step 10: Set Up CI/CD

Push a branch to trigger automated staging deployments:

```bash
git checkout -b feature/my-feature
git push origin feature/my-feature
```

The GitHub Actions workflow will automatically:

1. Connect to VPN
2. Generate SSH certificate via Smallstep CA
3. Deploy to an isolated staging environment
4. Run health checks
5. Report status back to the PR

---

## What's Next?

| Topic | Link |
|-------|------|
| System architecture | [Architecture Overview](../architecture/overview.md) |
| Service deep dive | [Services](../architecture/services.md) |
| CI/CD pipeline details | [CI/CD Pipeline](../guides/cicd-pipeline.md) |
| Secrets management | [Secrets Management](../guides/secrets-management.md) |
| Full playbook list | [Playbook Catalog](../reference/playbook-catalog.md) |
| All configuration options | [Configuration Reference](../reference/configuration.md) |
