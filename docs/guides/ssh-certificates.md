# SSH Certificates

Replace static SSH keys with **short-lived, auto-expiring certificates** using Smallstep CA. This page covers the architecture, setup, and gradual rollout approach.

---

## Why SSH Certificates?

```mermaid
graph LR
    subgraph "Traditional SSH Keys"
        K1["Generate key pair"] --> K2["Copy public key to<br/>every server"]
        K2 --> K3["Key lives forever<br/>⚠️ until manually revoked"]
        K3 --> K4["Compromised? Must update<br/>authorized_keys everywhere"]
    end

    subgraph "SSH Certificates"
        C1["CA signs certificate"] --> C2["Server trusts the CA<br/>(one-time setup)"]
        C2 --> C3["Certificate expires<br/>automatically ✅"]
        C3 --> C4["Compromised? It expires<br/>in minutes. Just wait."]
    end

    style K3 fill:#dc3545,stroke:#fff,color:#fff
    style K4 fill:#dc3545,stroke:#fff,color:#fff
    style C3 fill:#28a745,stroke:#fff,color:#fff
    style C4 fill:#28a745,stroke:#fff,color:#fff
```

| Aspect | Static SSH Keys | SSH Certificates |
|--------|----------------|------------------|
| **Lifetime** | Permanent | Configurable (default: 5 min) |
| **Server config** | `authorized_keys` per user per server | `TrustedUserCAKeys` (one CA key) |
| **Key rotation** | Manual, disruptive | Automatic, transparent |
| **Revocation** | Touch every server | Stop issuing certs |
| **Audit trail** | None | CA logs every issuance |
| **Blast radius** | Permanent access until revoked | Access expires automatically |

---

## Architecture

```mermaid
graph TB
    subgraph "DevOps Server"
        CA["Smallstep CA<br/>step-ca:9000"]
        CADB[("CA Data<br/>Keys & Config")]
        CA --> CADB
    end

    subgraph "Semaphore UI"
        SEM["Ansible Playbooks"]
        STEP["step CLI<br/>(bind-mounted)"]
        SEM --> STEP
    end

    subgraph "Staging Server"
        SSHD["sshd"]
        CAPUB["ca-ssh.pub<br/>(trusted CA key)"]
        SSHD --> CAPUB
    end

    STEP -->|"1. Request cert<br/>(provisioner token)"| CA
    CA -->|"2. Sign & return<br/>(5-min TTL)"| STEP
    SEM -->|"3. SSH with cert"| SSHD

    style CA fill:#2d6a4f,stroke:#fff,color:#fff
```

### Component Roles

| Component | Role | Location |
|-----------|------|----------|
| **Smallstep CA** | Signs SSH certificates | Docker container on DevOps server |
| **step CLI** | Requests certificates | Bind-mounted into Semaphore container |
| **CA public key** | Trusted by target servers | `/etc/ssh/ca-ssh.pub` on managed servers |
| **sshd** | Validates certificates | Managed servers |

---

## Certificate Lifecycle

```mermaid
sequenceDiagram
    participant SEM as Semaphore Playbook
    participant CLI as step CLI
    participant CA as Smallstep CA
    participant SRV as Staging Server sshd

    Note over SEM: Deployment triggered
    SEM->>CLI: Generate new Ed25519 key pair
    SEM->>CLI: Request SSH certificate

    CLI->>CA: POST /ssh/sign<br/>{public_key, provisioner_token}
    CA->>CA: Validate token
    CA->>CA: Sign certificate<br/>(TTL: 5 minutes)
    CA-->>CLI: Signed certificate

    SEM->>SRV: ssh -i cert root@staging
    SRV->>SRV: Check: Is cert signed by<br/>trusted CA? (ca-ssh.pub)
    SRV->>SRV: Check: Is cert expired?
    SRV-->>SEM: ✅ Access granted

    Note over SEM: Deployment runs...

    Note over SRV: 5 minutes later
    SRV->>SRV: Certificate expired.<br/>No cleanup needed.
```

---

## Setup Guide

### Step 1: Deploy the CA

The CA runs automatically as part of the Docker Compose stack.

Initialize it with:

```bash
ansible-playbook playbooks/local/initialize-smallstep-ca.yml
```

This creates:
- Root and intermediate CA keys in `data/step-ca/`
- SSH host and user provisioners
- Admin credentials

### Step 2: Add DNS Record

Point your CA domain to the DevOps server:

```bash
ansible-playbook playbooks/local/add-step-ca-dns.yml
```

### Step 3: Trust the CA on Target Servers

Install the CA public key on servers that should accept certificate-based SSH:

```bash
ansible-playbook -i inventory/staging-servers.yml \
  playbooks/semaphore-devops/provisioning/configure-staging-ssh-ca-trust.yml
```

This adds one line to `/etc/ssh/sshd_config`:

```
TrustedUserCAKeys /etc/ssh/ca-ssh.pub
```

And copies the CA public key to `/etc/ssh/ca-ssh.pub`.

### Step 4: Test

Use the SSH certificate role in any playbook:

```yaml
- hosts: staging
  roles:
    - role: smallstep-ssh-cert
      vars:
        step_ca_url: "http://step-ca:9000"
        cert_ttl: "5m"
        keep_static_keys: true
```

---

## Gradual Rollout

The stack is designed for a **zero-risk, non-destructive rollout**:

```mermaid
graph LR
    P1["Phase 1<br/>Deploy CA<br/>(no server changes)"]
    P2["Phase 2<br/>Add cert auth<br/>alongside static keys"]
    P3["Phase 3<br/>Test & validate<br/>(both methods work)"]
    P4["Phase 4<br/>Remove static keys<br/>(optional)"]

    P1 -->|"Zero risk"| P2
    P2 -->|"Additive only"| P3
    P3 -->|"When confident"| P4

    style P1 fill:#4a9eff,stroke:#fff,color:#fff
    style P2 fill:#4a9eff,stroke:#fff,color:#fff
    style P3 fill:#f4a261,stroke:#333,color:#333
    style P4 fill:#2d6a4f,stroke:#fff,color:#fff
```

### Key Safety Features

- **`keep_static_keys: true`** (default) — Static SSH keys are preserved during transition
- **Additive changes only** — Certificate auth is added alongside existing `authorized_keys`
- **Instant rollback** — Remove `TrustedUserCAKeys` from sshd_config to disable cert auth
- **No key removal** — Static keys are only removed in Phase 4, which is optional

---

## Monitoring

The `monitor-step-ca.sh` script provides a real-time dashboard:

```bash
./scripts/monitor-step-ca.sh
```

It checks:

| Metric | What It Shows |
|--------|---------------|
| **Health** | CA API endpoint status |
| **Container** | Docker container state and uptime |
| **Resources** | CPU and memory usage |
| **Certificates** | Total issued, recent issuances |
| **Errors** | Error rate and recent failures |
| **Response time** | API latency |

---

## Ansible Role Reference

The `smallstep-ssh-cert` role automates certificate-based SSH access:

### Role Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `step_ca_url` | `http://step-ca:9000` | Smallstep CA URL |
| `cert_ttl` | `5m` | Certificate time-to-live |
| `cert_key_path` | `/tmp/ssh-cert-key` | Path for generated key pair |
| `keep_static_keys` | `true` | Preserve existing SSH keys |
| `ssh_user` | `root` | User to authenticate as |

### Role Tasks

1. Check for existing SSH key pair
2. Generate Ed25519 key pair (if needed)
3. Bootstrap CA trust (if first run)
4. Request signed SSH certificate
5. Configure SSH client to use certificate
6. Test connection

---

## Troubleshooting

### Certificate rejected by server

```bash
# Check if the CA key is installed
grep TrustedUserCAKeys /etc/ssh/sshd_config
cat /etc/ssh/ca-ssh.pub

# Verify sshd loaded the config
systemctl status sshd
```

### CA health check fails

```bash
# Check CA container
docker logs step-ca

# Test CA endpoint
curl http://step-ca:9000/health
```

### Certificate expired too quickly

Increase the TTL in the role variables:

```yaml
- role: smallstep-ssh-cert
  vars:
    cert_ttl: "15m"  # Increase from default 5m
```

---

## Next Steps

- [Network & Security](../architecture/network-security.md) — Full security model
- [Staging Deployments](staging-deployments.md) — How certs are used in deployments
- [Playbook Catalog](../reference/playbook-catalog.md) — All playbooks including SSH cert setup
