# Network & Security

This page details the network topology, VPN mesh design, firewall rules, and the security model that protects the DevOps Stack.

---

## Network Topology

```mermaid
graph TB
    subgraph "Public Internet"
        CF["Cloudflare DNS<br/>(DNS-01 challenges only)"]
    end

    subgraph "WireGuard VPN Mesh (WireGuard)"
        DEV["Developer Laptop<br/>10.0.0.x"]
        GHA["GitHub Runner<br/>(ephemeral peer)"]
        
        subgraph "DevOps Server — 10.0.0.x"
            FW["UFW Firewall"]
            FW --> TRF["Traefik :443"]
            TRF --> SERVICES["Internal Services"]
        end

        subgraph "Staging Server — 10.0.0.x"
            STG_FW["UFW Firewall"]
            STG_FW --> STG_SVC["App Services"]
        end
    end

    DEV -->|"WireGuard Tunnel"| FW
    GHA -->|"Ephemeral Tunnel"| FW
    DEV -->|"WireGuard Tunnel"| STG_FW
    CF -.->|"DNS records only<br/>(no traffic proxied)"| FW

    style CF fill:#f4a261,stroke:#333,color:#333
    style FW fill:#e63946,stroke:#fff,color:#fff
    style STG_FW fill:#e63946,stroke:#fff,color:#fff
```

### Key Points

- **No public ports** — Traefik binds to `80/443/8080` but firewall rules permit only VPN CIDR
- **Cloudflare is DNS-only** — No Cloudflare Tunnel, no proxied traffic. DNS records point to VPN IPs
- **All server-to-server traffic** traverses the VPN mesh — encrypted with WireGuard

---

## VPN Architecture — WireGuard

[WireGuard](https://wireguard.io) provides a WireGuard-based mesh network connecting all infrastructure:

```mermaid
graph TB
    subgraph "WireGuard Management"
        MGMT["Management Server<br/>vpn.example.com:33073"]
    end

    subgraph "Persistent Peers"
        DS["DevOps Server<br/>dedicated-devops.wireguard.selfhosted"]
        SS["Staging Server<br/>dedicated-staging.wireguard.selfhosted"]
        DL["Developer Laptops"]
    end

    subgraph "Ephemeral Peers"
        GH1["github-runner-deploy-12345"]
        GH2["github-runner-deploy-12346"]
    end

    MGMT -->|"Peer Discovery"| DS & SS & DL
    MGMT -->|"Setup Key Auth"| GH1 & GH2
    DS <-->|"Direct WireGuard"| SS
    DL <-->|"Direct WireGuard"| DS & SS
    GH1 -->|"Deploy"| DS
    GH2 -->|"Deploy"| DS

    style GH1 fill:#6c757d,stroke:#fff,color:#fff
    style GH2 fill:#6c757d,stroke:#fff,color:#fff
```

### Peer Types

| Type | Lifetime | Authentication | Example |
|------|----------|---------------|---------|
| **Persistent** | Always on | Pre-configured | DevOps server, staging servers, dev laptops |
| **Ephemeral** | Minutes | Setup key (one-time) | GitHub Actions runners |

### GitHub Actions VPN Integration

During deployments, GitHub Actions runners:

1. Install the WireGuard client
2. Authenticate with `VPN_SETUP_KEY` (from GitHub Secrets)
3. Join the mesh as `github-runner-devops-deploy-{run_id}`
4. Wait for route propagation (up to 10 retries)
5. Execute deployment over the VPN tunnel
6. Automatically leave the mesh when the job completes

---

## Firewall Rules

The DevOps server uses UFW (Uncomplicated Firewall) configured to:

| Rule | From | To | Purpose |
|------|------|----|---------|
| **Allow** | VPN CIDR (`10.0.0.0/24`) | `:22` | SSH access |
| **Allow** | VPN CIDR | `:80, :443` | Traefik HTTP/HTTPS |
| **Allow** | VPN CIDR | `:8080` | Traefik dashboard |
| **Deny** | `0.0.0.0/0` | All ports | Block everything else |

!!! warning "Important"
    Adjust the VPN CIDR range to match your WireGuard configuration. The `10.0.0.0/24` range shown above is an example.

---

## TLS Architecture

The stack uses a **dual TLS strategy** — file-based certificates loaded by Traefik, renewed automatically via Let's Encrypt:

```mermaid
sequenceDiagram
    participant GHA as GitHub Actions<br/>(Monthly Cron)
    participant VPN as WireGuard VPN
    participant SRV as DevOps Server
    participant ANS as Ansible Playbook
    participant CF as Cloudflare API
    participant LE as Let's Encrypt

    Note over GHA: 1st of each month, 00:00 UTC
    GHA->>VPN: Connect to mesh
    GHA->>SRV: SSH into server
    GHA->>ANS: Run setup-letsencrypt-certificates.yml

    ANS->>CF: Create DNS TXT record<br/>(_acme-challenge.example.com)
    ANS->>LE: Request certificate<br/>(DNS-01 challenge)
    LE->>CF: Verify TXT record
    LE-->>ANS: Issue certificate
    ANS->>SRV: Install cert to /opt/devops-stack/certs/
    ANS->>SRV: Reload Traefik

    GHA-->>GHA: Send Discord notification
```

### Why DNS-01 Instead of HTTP Challenge?

| | HTTP-01 Challenge | DNS-01 Challenge |
|-|-------------------|-------------------|
| **Requires public port 80** | Yes | No |
| **Works behind VPN** | No | **Yes** |
| **Wildcard certs** | No | **Yes** |
| **Dependencies** | Public web server | DNS API access |

Since all services are behind a VPN, HTTP-01 challenges are impossible. DNS-01 via Cloudflare API is the only viable approach.

### TLS Configuration

```yaml
# traefik-tls.yml
tls:
  options:
    default:
      minVersion: VersionTLS12
      cipherSuites:
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256
  certificates:
    - certFile: /certs/devops.crt
      keyFile: /certs/devops.key
```

---

## SSH Certificate Security

Traditional SSH key authentication is replaced by short-lived certificates from Smallstep CA:

```mermaid
graph LR
    subgraph "Traditional (Problematic)"
        KEY["Static SSH Key<br/>⚠️ Never expires"] -->|"authorized_keys"| SRV1["Server"]
    end

    subgraph "This Stack (Secure)"
        CA["Smallstep CA"] -->|"5-min certificate"| CERT["SSH Certificate<br/>✅ Auto-expires"]
        CERT -->|"TrustedUserCAKeys"| SRV2["Server"]
    end

    style KEY fill:#dc3545,stroke:#fff,color:#fff
    style CERT fill:#28a745,stroke:#fff,color:#fff
```

### Trust Model

1. **CA public key** is installed on managed servers (`/etc/ssh/ca-ssh.pub`)
2. **Servers trust any certificate** signed by the CA — no per-key `authorized_keys` management
3. **Certificates expire** after a configurable TTL (default: 5 minutes)
4. **CA logs** every certificate issuance for audit

### Gradual Rollout

The stack supports a **non-destructive rollout** of SSH certificates:

```mermaid
graph LR
    A["Phase 1<br/>Deploy CA"] --> B["Phase 2<br/>Add cert auth<br/>(keep static keys)"]
    B --> C["Phase 3<br/>Test & validate"]
    C --> D["Phase 4<br/>Remove static keys<br/>(optional)"]

    style A fill:#4a9eff,stroke:#fff,color:#fff
    style B fill:#4a9eff,stroke:#fff,color:#fff
    style C fill:#f4a261,stroke:#333,color:#333
    style D fill:#2d6a4f,stroke:#fff,color:#fff
```

Static SSH keys are kept during transition (`keep_static_keys: true` in the role defaults). Cert-based auth is added alongside, so there's zero risk during rollout.

---

## Secret Security

### Three-Layer Architecture

```mermaid
graph TB
    subgraph "Layer 1: GitHub Secrets"
        GHS["Infrastructure Credentials<br/>(server access, VPN keys, DB passwords)"]
    end

    subgraph "Layer 2: Server .env"
        ENV[".env file<br/>(chmod 600 root:root)<br/>Docker Compose env vars"]
    end

    subgraph "Layer 3: Infisical"
        INF["Application Secrets<br/>(per-project, per-environment)<br/>API keys, tokens, app configs"]
    end

    GHS -->|"GitHub Actions<br/>generates .env"| ENV
    ENV -->|"Docker Compose<br/>reads at startup"| SERVICES["DevOps Services"]
    INF -->|"CLI / API<br/>at deploy time"| APPS["Staging Apps"]

    style GHS fill:#24292e,stroke:#fff,color:#fff
    style ENV fill:#495057,stroke:#fff,color:#fff
    style INF fill:#2d6a4f,stroke:#fff,color:#fff
```

| Layer | Contains | Access | Rotation |
|-------|----------|--------|----------|
| **GitHub Secrets** | VPN keys, SSH keys, DB passwords, API tokens | GitHub UI only | Manual |
| **Server `.env`** | Same as GitHub Secrets, deployed as file | `root` only (600 perms) | On every deployment |
| **Infisical** | App-level secrets (API keys, OAuth creds, etc.) | Machine Identity / Web UI | Per-deployment or manual |

---

## Security Checklist

| Control | Status | Details |
|---------|--------|---------|
| No public-facing ports | ✅ | All services behind VPN |
| TLS 1.2+ enforced | ✅ | Traefik TLS config |
| Auto-renewed certificates | ✅ | Monthly Let's Encrypt via DNS-01 |
| Short-lived SSH certs | ✅ | Smallstep CA with configurable TTL |
| Secrets encrypted at rest | ✅ | Infisical encryption key |
| `.env` file protected | ✅ | `chmod 600 root:root` |
| Auto-rollback on failure | ✅ | GitHub Actions restores backup |
| Audit trail | ✅ | Git history + CA logs |
| Database isolation | ✅ | Internal Docker network for Infisical DB |
| Deployment pre-validation | ✅ | YAML + Docker Compose syntax checks |

---

## Next Steps

- [CI/CD Pipeline](../guides/cicd-pipeline.md) — How deployments are automated
- [Secrets Management](../guides/secrets-management.md) — Deep dive into the three-layer model
- [SSH Certificates](../guides/ssh-certificates.md) — Implementing Smallstep CA
