# SSL Certificates & DNS

Configure **trusted HTTPS** for VPN-only services using Let's Encrypt DNS-01 challenge and Cloudflare DNS. No public-facing ports required.

---

## How It Works

Traditional SSL certificates use HTTP-01 validation, which requires the server to be publicly accessible. Since all DevOps services live behind a VPN, we use **DNS-01 challenge** instead:

```mermaid
sequenceDiagram
    participant CB as Certbot<br/>(DevOps Server)
    participant LE as Let's Encrypt
    participant CF as Cloudflare DNS
    participant TR as Traefik

    CB->>LE: Request certificate for<br/>*.example.com
    LE-->>CB: "Add this TXT record<br/>to prove domain ownership"

    CB->>CF: Create DNS TXT record<br/>via Cloudflare API
    CF-->>CB: ✅ Record created

    Note over CB: Wait 60s for<br/>DNS propagation

    LE->>CF: Verify TXT record exists
    CF-->>LE: ✅ Record found

    LE-->>CB: ✅ Certificate issued<br/>(90-day validity)

    CB->>TR: Deploy cert to Traefik
    TR->>TR: Restart with new cert
```

### Why DNS-01?

| Method | Requires Public Access? | Wildcard Support | Use Case |
|--------|------------------------|------------------|----------|
| **HTTP-01** | Yes (port 80) | No | Public websites |
| **DNS-01** | No ✅ | Yes ✅ | VPN-only services |
| **TLS-ALPN-01** | Yes (port 443) | No | Specialized setups |

DNS-01 is the only method that works for services with **zero public surface area**.

---

## DNS Architecture

```mermaid
graph TB
    subgraph "Cloudflare DNS (Public)"
        DNS["A Records<br/>(Orange Cloud OFF)"]
    end

    subgraph "WireGuard VPN Mesh"
        NB["VPN IP: 100.x.x.x"]
    end

    subgraph "DevOps Server"
        TR["Traefik :443"]
        INF["Infisical"]
        SEM["Semaphore"]
        PORT["Portainer"]
        CA["Smallstep CA"]

        TR --> INF
        TR --> SEM
        TR --> PORT
        TR --> CA
    end

    DNS -->|"Resolves to<br/>VPN IP only"| NB
    NB --> TR

    style DNS fill:#f4a261,stroke:#333,color:#333
    style NB fill:#4a9eff,stroke:#fff,color:#fff
    style TR fill:#2d6a4f,stroke:#fff,color:#fff
```

### DNS Records

All records point to the server's **WireGuard VPN IP** with Cloudflare proxy **disabled**:

| Record | Type | Value | Proxied | Purpose |
|--------|------|-------|---------|---------|
| `devops-infisical.example.com` | A | `100.x.x.x` | No | Infisical UI |
| `devops-semaphore.example.com` | A | `100.x.x.x` | No | Semaphore UI |
| `devops-portainer.example.com` | A | `100.x.x.x` | No | Portainer UI |
| `step-ca.example.com` | A | `100.x.x.x` | No | Smallstep CA |

!!! warning "Cloudflare Proxy Must Be OFF"
    Setting `proxied: false` is critical. With proxy enabled, traffic routes through Cloudflare's public CDN — defeating the purpose of VPN-only access.

---

## Certificate Setup

### Prerequisites

| Requirement | Details |
|-------------|---------|
| **Cloudflare API Token** | DNS edit permissions for your zone |
| **Cloudflare Zone ID** | Found in domain overview dashboard |
| **Domain** | Managed in Cloudflare DNS |
| **VPN access** | WireGuard connected to DevOps server |

### Generate Certificates

=== "GitHub Actions (Recommended)"

    The `renew-ssl-certificates.yml` workflow handles this automatically:

    1. Workflow triggers on schedule or manually
    2. Connects to VPN
    3. Runs certbot with DNS-01 challenge
    4. Deploys certificates to Traefik
    5. Disconnects VPN

    Required GitHub Secrets:

    | Secret | Purpose |
    |--------|---------|
    | `CLOUDFLARE_API_TOKEN` | DNS record management |
    | `CLOUDFLARE_ZONE_ID` | Domain zone identifier |
    | `DEVOPS_SSH_KEY` | SSH access to server |
    | `DEVOPS_HOST` | Server IP address |

=== "Local Ansible"

    ```bash
    export CLOUDFLARE_API_TOKEN="your-token"
    export CLOUDFLARE_ZONE_ID="your-zone-id"

    ansible-playbook -i inventory/devops-servers.yml \
      playbooks/local/setup-letsencrypt-certificates.yml
    ```

    Force renewal before expiry:

    ```bash
    ansible-playbook -i inventory/devops-servers.yml \
      playbooks/local/setup-letsencrypt-certificates.yml \
      -e "force_renewal=true"
    ```

---

## Playbook Phases

The certificate playbook runs through 9 phases:

```mermaid
graph LR
    P1["1. Validate<br/>prerequisites"] --> P2["2. Install<br/>certbot"]
    P2 --> P3["3. Configure<br/>Cloudflare creds"]
    P3 --> P4["4. Check existing<br/>certificates"]
    P4 --> P5["5. Generate cert<br/>(DNS-01)"]
    P5 --> P6["6. Deploy to<br/>Traefik"]
    P6 --> P7["7. Verify<br/>certificate"]
    P7 --> P8["8. Restart<br/>Traefik"]
    P8 --> P9["9. Setup<br/>auto-renewal"]

    style P1 fill:#4a9eff,stroke:#fff,color:#fff
    style P5 fill:#2d6a4f,stroke:#fff,color:#fff
    style P9 fill:#f4a261,stroke:#333,color:#333
```

The playbook is **idempotent** — it checks certificate expiry and only renews when:

- No certificate exists
- Certificate expires within 30 days
- `force_renewal: true` is set

---

## Traefik TLS Configuration

Traefik serves HTTPS using the deployed certificates:

```yaml
# traefik-tls.yml
tls:
  certificates:
    - certFile: /etc/traefik/certs/devops.crt
      keyFile: /etc/traefik/certs/devops.key

  options:
    default:
      minVersion: VersionTLS12
      cipherSuites:
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305
      sniStrict: false
```

Key security settings:

- **TLS 1.2 minimum** — No SSLv3, TLS 1.0, or 1.1
- **Strong cipher suites** — Only ECDHE + AES-GCM or ChaCha20
- **Forward secrecy** — All ciphers use ephemeral keys (ECDHE)

---

## Auto-Renewal

Certificates auto-renew through two mechanisms:

### Cron Job (Server-Side)

The playbook installs a weekly cron job:

```
0 3 * * 1  /usr/local/bin/renew-devops-certs.sh
```

The renewal script:

1. Runs `certbot renew` with Cloudflare DNS validation
2. Copies renewed certificates to Traefik's cert directory
3. Restarts Traefik to load new certificates
4. Logs results to `/var/log/letsencrypt-renewal.log`

### GitHub Actions (Scheduled)

The SSL renewal workflow can also trigger on a schedule:

```yaml
on:
  schedule:
    - cron: '0 6 1,15 * *'  # 1st and 15th of each month
  workflow_dispatch:          # Manual trigger
```

```mermaid
graph LR
    CRON["⏰ Schedule<br/>1st & 15th"] --> WF["GitHub Actions<br/>Workflow"]
    MANUAL["👤 Manual<br/>Trigger"] --> WF
    WF --> VPN["Connect VPN"]
    VPN --> SSH["SSH to Server"]
    SSH --> RENEW["Run Certbot"]
    RENEW --> DEPLOY["Deploy to Traefik"]
    DEPLOY --> VERIFY["Verify HTTPS"]

    style CRON fill:#4a9eff,stroke:#fff,color:#fff
    style RENEW fill:#2d6a4f,stroke:#fff,color:#fff
```

---

## DNS Migration

To migrate from Cloudflare Tunnel (public) to VPN-only DNS:

```bash
export CLOUDFLARE_API_TOKEN="your-token"
export CLOUDFLARE_ZONE_ID="your-zone-id"
export DEVOPS_VPN_IP="100.x.x.x"

ansible-playbook playbooks/local/migrate-to-cloudflare-dns-vpn-only.yml
```

The migration playbook:

1. **Checks** existing DNS records (CNAME → Cloudflare Tunnel)
2. **Deletes** old CNAME records
3. **Creates** new A records pointing to VPN IP
4. **Verifies** DNS resolution

!!! info "Zero Downtime"
    Run this during maintenance. DNS propagation takes ~2 minutes (TTL: 120s). VPN users will continue to have access throughout.

---

## Verification

### Check Certificate Details

```bash
# View certificate info
openssl x509 -in /opt/devops-stack/certs/devops.crt \
  -noout -subject -issuer -dates -ext subjectAltName

# Check from browser (via VPN)
curl -vI https://devops-infisical.example.com 2>&1 | grep -A5 "Server certificate"
```

### Check Certificate Expiry

```bash
# Days until expiry
openssl x509 -in /opt/devops-stack/certs/devops.crt \
  -noout -enddate

# Certbot status
certbot certificates
```

### Verify DNS Records

```bash
dig devops-infisical.example.com +short
# Should return: 100.x.x.x (VPN IP)
```

---

## Troubleshooting

### DNS-01 challenge fails

```
Timeout during connect (likely firewall problem)
```

This usually means Cloudflare credentials are wrong or the API token lacks DNS edit permissions. Verify:

```bash
# Test Cloudflare API access
curl -s "https://api.cloudflare.com/client/v4/zones/$CLOUDFLARE_ZONE_ID" \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" | jq .success
```

### Certificate not trusted in browser

- Check you're using the `fullchain.pem` (includes intermediate CA), not just `cert.pem`
- Verify Traefik is loading the correct file: `docker logs traefik 2>&1 | grep -i cert`

### Rate limiting

Let's Encrypt has rate limits:

| Limit | Value |
|-------|-------|
| Certificates per domain | 50 / week |
| Duplicate certificates | 5 / week |
| Failed validations | 5 / hour |

Use `--staging` flag for testing to avoid hitting production rate limits.

---

## Next Steps

- [Network & Security](../architecture/network-security.md) — Full security architecture
- [CI/CD Pipeline](cicd-pipeline.md) — Automated certificate renewal workflow
- [Configuration Reference](../reference/configuration.md) — All environment variables
