# Configuration Reference

Complete reference for all environment variables, Ansible settings, and service configuration.

---

## GitHub Secrets

These secrets must be configured in your GitHub repository (Settings → Secrets → Actions):

### Required

| Secret | Purpose | Example |
|--------|---------|---------|
| `DEVOPS_SSH_KEY` | SSH private key for the DevOps server | Ed25519 private key |
| `DEVOPS_HOST` | DevOps server VPN IP | `10.0.0.1` |
| `VPN_SETUP_KEY` | WireGuard VPN setup key for CI/CD runners | From VPN dashboard |
| `INFISICAL_TOKEN` | Infisical service token for secret injection | From Infisical UI |
| `CLOUDFLARE_API_TOKEN` | Cloudflare API token (DNS edit permissions) | `v1.0-...` |
| `CLOUDFLARE_ZONE_ID` | Cloudflare zone identifier for your domain | `abc123...` |

### Optional

| Secret | Purpose | When Needed |
|--------|---------|-------------|
| `STAGING_SSH_KEY` | SSH key for staging server access | If different from `DEVOPS_SSH_KEY` |
| `STAGING_HOST` | Staging server VPN IP | If deploying to staging |

---

## Environment Variables (.env)

The `.env` file at `/opt/devops-stack/.env` configures all Docker services. Generated automatically by `initialize-devops-env.yml`.

### Traefik

| Variable | Description | Default |
|----------|-------------|---------|
| `TRAEFIK_DASHBOARD_USER` | Dashboard HTTP basic auth username | `admin` |
| `TRAEFIK_DASHBOARD_PASSWORD` | Dashboard HTTP basic auth password hash | Auto-generated |

### Infisical

| Variable | Description | Default |
|----------|-------------|---------|
| `INFISICAL_DB_USER` | PostgreSQL username | `infisical` |
| `INFISICAL_DB_PASSWORD` | PostgreSQL password | Auto-generated |
| `INFISICAL_DB_NAME` | PostgreSQL database name | `infisical` |
| `INFISICAL_ENCRYPTION_KEY` | 128-bit hex encryption key | Auto-generated |
| `INFISICAL_JWT_SECRET` | JWT signing secret | Auto-generated |
| `INFISICAL_SITE_URL` | Public URL for Infisical | `https://devops-infisical.example.com` |
| `INFISICAL_SMTP_HOST` | SMTP server hostname | `smtp.mailgun.org` |
| `INFISICAL_SMTP_PORT` | SMTP server port | `587` |
| `INFISICAL_SMTP_USER` | SMTP username | — |
| `INFISICAL_SMTP_PASSWORD` | SMTP password | — |
| `INFISICAL_SMTP_FROM` | Email sender address | `noreply@example.com` |

### Semaphore

| Variable | Description | Default |
|----------|-------------|---------|
| `SEMAPHORE_DB_USER` | PostgreSQL username | `semaphore` |
| `SEMAPHORE_DB_PASS` | PostgreSQL password | Auto-generated |
| `SEMAPHORE_DB_NAME` | PostgreSQL database name | `semaphore` |
| `SEMAPHORE_ADMIN` | Admin username | `admin` |
| `SEMAPHORE_ADMIN_PASSWORD` | Admin password | Auto-generated |
| `SEMAPHORE_ADMIN_NAME` | Admin display name | `Admin` |
| `SEMAPHORE_ADMIN_EMAIL` | Admin email | `admin@example.com` |
| `SEMAPHORE_ACCESS_KEY_ENCRYPTION` | Encryption key for stored credentials | Auto-generated |

### Portainer

| Variable | Description | Default |
|----------|-------------|---------|
| `PORTAINER_ADMIN_PASSWORD` | Initial admin password | Auto-generated |

---

## Ansible Configuration

### ansible.cfg

```ini
[defaults]
inventory = ./inventory/wireguard-servers.yml
host_key_checking = False
timeout = 30
remote_user = root

[ssh_connection]
pipelining = True
ssh_args = -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
retries = 3
```

Key settings:

| Setting | Value | Why |
|---------|-------|-----|
| `host_key_checking` | `False` | VPN hosts use dynamic keys |
| `pipelining` | `True` | Faster execution (fewer SSH sessions) |
| `retries` | `3` | Resilience over VPN connections |
| `timeout` | `30` | Generous timeout for VPN latency |
| `remote_user` | `root` | All DevOps operations run as root |

### group_vars/all.yml

```yaml
ansible_connection: ssh
ansible_python_interpreter: /usr/bin/python3
ansible_ssh_common_args: >-
  -o StrictHostKeyChecking=no
  -o UserKnownHostsFile=/dev/null
gather_facts: yes
```

---

## Docker Compose Services

### Service Ports & Routes

| Service | Internal Port | Traefik Route | Domain |
|---------|--------------|---------------|--------|
| Infisical | 8080 | HTTPS | `devops-infisical.example.com` |
| Semaphore | 3000 | HTTPS | `devops-semaphore.example.com` |
| Portainer | 9000 | HTTPS | `devops-portainer.example.com` |
| Smallstep CA | 9000 | HTTPS | `step-ca.example.com` |
| Infisical PostgreSQL | 5432 | — | Internal only |
| Infisical Redis | 6379 | — | Internal only |
| Semaphore PostgreSQL | 5432 | — | Internal only |

### Networks

| Network | Type | Purpose |
|---------|------|---------|
| `traefik-public` | Bridge | Connects Traefik to all web-facing services |
| `infisical-backend` | Bridge (internal) | Isolates Infisical ↔ PostgreSQL ↔ Redis |

### Volumes (Bind Mounts)

| Mount | Container | Path | Purpose |
|-------|-----------|------|---------|
| `/opt/devops-stack/data/infisical-postgres` | infisical-postgres | `/var/lib/postgresql/data` | Infisical database |
| `/opt/devops-stack/data/semaphore-postgres` | semaphore-postgres | `/var/lib/postgresql/data` | Semaphore database |
| `/opt/devops-stack/data/portainer` | portainer | `/data` | Portainer config |
| `/opt/devops-stack/data/step-ca` | step-ca | `/home/step` | CA keys and config |
| `/opt/devops-stack/certs` | traefik | `/etc/traefik/certs` | SSL certificates |
| `/var/run/docker.sock` | traefik, portainer | `/var/run/docker.sock` | Docker API access |

---

## TLS Configuration

### Traefik TLS Settings

```yaml
tls:
  options:
    default:
      minVersion: VersionTLS12
      cipherSuites:
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305
```

| Setting | Value | Security Impact |
|---------|-------|----------------|
| `minVersion` | TLS 1.2 | Blocks SSLv3, TLS 1.0, TLS 1.1 |
| Cipher suites | ECDHE only | Forward secrecy guaranteed |
| `sniStrict` | `false` | Allows default cert for unknown hosts |

---

## Cloudflare DNS Configuration

### API Token Permissions

| Permission | Resource | Level |
|------------|----------|-------|
| DNS | Zone | Edit |

Create a token at: Cloudflare Dashboard → My Profile → API Tokens → Create Token → Edit zone DNS template.

### DNS Record Settings

| Setting | Value | Reason |
|---------|-------|--------|
| Record type | A | Direct IP resolution |
| TTL | 120s | Fast propagation for changes |
| Proxied | No | VPN-only access (no CDN) |

---

## Smallstep CA Configuration

| Setting | Value | Description |
|---------|-------|-------------|
| CA URL | `http://step-ca:9000` | Internal Docker URL |
| Default cert TTL | `30m` | SSH certificate lifetime |
| Key type | Ed25519 | Used for SSH certificates |
| Data directory | `/opt/devops-stack/data/step-ca` | CA keys and configuration |

---

## File Paths on Server

```
/opt/devops-stack/
├── .env                        # All service credentials
├── docker-compose.prod.yml     # Main compose file
├── traefik-tls.yml             # TLS configuration
├── certs/
│   ├── devops.crt              # SSL certificate (Let's Encrypt)
│   └── devops.key              # SSL private key
├── data/
│   ├── infisical-postgres/     # Infisical database files
│   ├── semaphore-postgres/     # Semaphore database files
│   ├── portainer/              # Portainer data
│   └── step-ca/                # CA keys, config, certificates
└── scripts/
    └── renew-devops-certs.sh   # Auto-renewal script (cron)
```

---

## Next Steps

- [Quick Start](../getting-started/quickstart.md) — Deploy using these settings
- [Playbook Catalog](playbook-catalog.md) — Run playbooks with these configs
- [Secrets Management](../guides/secrets-management.md) — How secrets flow through the system
