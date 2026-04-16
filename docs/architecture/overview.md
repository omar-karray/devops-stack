# Architecture Overview

This page explains the high-level design of the DevOps Stack — how every component connects, and the principles behind the architecture.

---

## System Architecture

The entire DevOps platform runs on a **single server** behind a **WireGuard VPN mesh**, with **GitHub Actions** as the deployment control plane.

```mermaid
graph TB
    subgraph "Control Plane — GitHub"
        direction TB
        REPO["fa:fa-code-branch Repository<br/>(Infrastructure as Code)"]
        GHA["fa:fa-cogs GitHub Actions<br/>CI/CD Pipeline"]
        GHS["fa:fa-lock GitHub Secrets<br/>Credentials Store"]
        REPO --> GHA
        GHS --> GHA
    end

    subgraph "Network Layer"
        NB["fa:fa-shield-alt WireGuard VPN<br/>Mesh Network"]
    end

    subgraph "DevOps Server"
        direction TB
        TRF["fa:fa-network-wired Traefik<br/>Reverse Proxy + TLS"]
        
        subgraph "Core Services"
            INF["fa:fa-key Infisical<br/>Secret Management"]
            SEM["fa:fa-play Semaphore UI<br/>Ansible Automation"]
            PORT["fa:fa-docker Portainer<br/>Container Management"]
            STEP["fa:fa-certificate Smallstep CA<br/>SSH Certificates"]
        end

        subgraph "Data Layer"
            PG1[("Infisical<br/>PostgreSQL")]
            PG2[("Semaphore<br/>PostgreSQL")]
            RD[("Redis<br/>Cache")]
        end

        TRF --> INF & SEM & PORT & STEP
        INF --> PG1 & RD
        SEM --> PG2
    end

    subgraph "Managed Infrastructure"
        STG1["Staging Server 1"]
        STG2["Staging Server N"]
    end

    GHA -->|"1. Connect VPN"| NB
    NB -->|"2. SSH Deploy"| TRF
    SEM -->|"Ansible Playbooks<br/>via SSH Certs"| STG1 & STG2
    NB -.->|"Encrypted Mesh"| STG1 & STG2

    DEV["fa:fa-user Developer"] -->|"VPN Access"| NB

    classDef github fill:#24292e,stroke:#fff,color:#fff
    classDef vpn fill:#4a9eff,stroke:#fff,color:#fff
    classDef service fill:#2d6a4f,stroke:#fff,color:#fff
    classDef data fill:#6c757d,stroke:#fff,color:#fff
    classDef server fill:#495057,stroke:#fff,color:#fff

    class REPO,GHA,GHS github
    class NB vpn
    class INF,SEM,PORT,STEP service
    class PG1,PG2,RD data
    class STG1,STG2 server
```

---

## Design Principles

### 1. Zero Public Attack Surface

Every DevOps service is accessible **only** through the WireGuard VPN mesh. No ports are exposed to the public internet. Even Let's Encrypt certificates are obtained via DNS-01 challenges (no HTTP listener required).

```mermaid
graph LR
    subgraph "Public Internet"
        ATK["fa:fa-skull Attacker"]
    end

    subgraph "WireGuard VPN Mesh"
        DEV["fa:fa-user Developer"]
        GHA["fa:fa-cogs GitHub Runner"]
    end

    subgraph "DevOps Server"
        FW["fa:fa-ban Firewall"]
        SVC["Services"]
    end

    ATK -->|"❌ Blocked"| FW
    DEV -->|"✅ VPN Tunnel"| SVC
    GHA -->|"✅ Ephemeral Peer"| SVC

    style ATK fill:#dc3545,stroke:#fff,color:#fff
    style FW fill:#dc3545,stroke:#fff,color:#fff
    style DEV fill:#28a745,stroke:#fff,color:#fff
    style GHA fill:#28a745,stroke:#fff,color:#fff
```

### 2. GitOps — Everything as Code

The server has **no manual configuration**. Every change flows through Git:

| Component | Defined In | Deployed By |
|-----------|-----------|-------------|
| Docker services | `docker-compose.prod.yml` | GitHub Actions |
| TLS config | `traefik-tls.yml` | GitHub Actions |
| Server secrets | GitHub Secrets | GitHub Actions (→ `.env`) |
| Monitoring scripts | `scripts/` | GitHub Actions |
| Staging environments | Ansible playbooks | Semaphore UI |
| SSH certificates | Smallstep CA role | Semaphore UI |

### 3. Defense in Depth

Security is layered, not dependent on any single control:

```mermaid
graph TB
    subgraph "Layer 1: Network"
        VPN["VPN-Only Access<br/>(WireGuard mesh)"]
    end
    subgraph "Layer 2: Transport"
        TLS["TLS 1.2+ Encryption<br/>(Let's Encrypt certs)"]
    end
    subgraph "Layer 3: Authentication"
        SSH["SSH Certificates<br/>(Smallstep CA, auto-expiring)"]
    end
    subgraph "Layer 4: Secrets"
        SEC["Encrypted Secret Storage<br/>(Infisical, self-hosted)"]
    end
    subgraph "Layer 5: Deployment"
        GIT["GitOps Pipeline<br/>(audit trail, auto-rollback)"]
    end

    VPN --> TLS --> SSH --> SEC --> GIT
```

### 4. Self-Hosted Everything

No SaaS dependencies for critical infrastructure. Every service runs on your own hardware:

| Capability | SaaS Alternative | This Stack Uses |
|------------|-----------------|-----------------|
| Secrets | HashiCorp Cloud, AWS Secrets Manager | **Infisical** (self-hosted) |
| CI/CD | Ansible Tower, SemaphoreCI.com | **Semaphore UI** (self-hosted) |
| SSH Auth | Teleport Cloud | **Smallstep CA** (self-hosted) |
| VPN | Tailscale | **WireGuard** (self-hosted compatible) |
| Containers | Portainer Cloud | **Portainer CE** (self-hosted) |

---

## Deployment Flow

Every infrastructure change follows this pipeline:

```mermaid
sequenceDiagram
    actor Dev as Developer
    participant GH as GitHub
    participant GA as GitHub Actions
    participant VPN as WireGuard VPN
    participant SRV as DevOps Server

    Dev->>GH: Push to production branch<br/>or comment /deploy
    GH->>GA: Trigger workflow
    
    Note over GA: Pre-validation Phase
    GA->>GA: Validate YAML syntax
    GA->>GA: Validate Docker Compose
    GA->>GA: Check shell scripts
    
    Note over GA,VPN: Connection Phase
    GA->>VPN: Join mesh network<br/>(ephemeral peer)
    VPN-->>GA: Route established
    
    Note over GA,SRV: Deployment Phase
    GA->>SRV: Check server state
    GA->>SRV: Backup current config
    GA->>SRV: Transfer new files
    GA->>SRV: Deploy .env from Secrets
    GA->>SRV: docker compose up -d
    
    Note over GA,SRV: Verification Phase
    GA->>SRV: Health check: Infisical
    GA->>SRV: Health check: Semaphore
    
    alt All checks pass
        GA-->>GH: ✅ Deployment successful
    else Any check fails
        GA->>SRV: 🔄 Auto-rollback from backup
        GA-->>GH: ❌ Deployment failed (rolled back)
    end
    
    GA->>VPN: Leave mesh network
```

---

## Data Architecture

### Persistent Volumes

All service data is stored outside containers in host-mounted volumes:

```
/opt/devops-stack/
├── .env                          # Service credentials (600 root:root)
├── certs/                        # TLS certificates for Traefik
│   ├── devops.crt
│   └── devops.key
├── docker-compose.yml            # Active service definitions
├── traefik-tls.yml               # Active TLS config
├── scripts/                      # Monitoring & maintenance
└── data/
    ├── postgres/                 # Infisical database
    ├── redis/                    # Infisical cache
    ├── semaphore-postgres/       # Semaphore database
    ├── semaphore/                # Semaphore app data
    ├── portainer/                # Portainer data
    └── step-ca/                  # CA keys & certificates
```

!!! warning "Data Protection"
    The `data/` directory is **never touched** by deployments. The GitHub Actions pipeline only updates configuration files (`docker-compose.yml`, `traefik-tls.yml`, `.env`, `scripts/`). Data volumes are preserved across all deployments.

### Docker Networks

```mermaid
graph LR
    subgraph "traefik-public (bridge)"
        TRF[Traefik]
        INF[Infisical]
        SEM[Semaphore]
        PORT[Portainer]
        STEP[Step-CA]
        PG2[Semaphore PG]
    end

    subgraph "infisical-backend (internal)"
        PG1[Infisical PG]
        RD[Redis]
        INF2[Infisical]
    end

    TRF -->|":443"| INF & SEM & PORT & STEP
    INF2 --> PG1 & RD

    style PG1 fill:#6c757d,stroke:#fff,color:#fff
    style RD fill:#6c757d,stroke:#fff,color:#fff
```

The `infisical-backend` network is **internal only** — Infisical's database and cache are completely isolated from all other services.

---

## Next Steps

- [Infrastructure Services](services.md) — Deep dive into each Docker service
- [Network & Security](network-security.md) — VPN topology and security model
- [CI/CD Pipeline](../guides/cicd-pipeline.md) — GitHub Actions workflow explained
