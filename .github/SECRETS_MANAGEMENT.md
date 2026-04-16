# 🔐 DevOps Secrets Management Guide

## 📋 Overview

This document outlines how environment variables and secrets are managed for the DevOps infrastructure, including GitHub Actions integration.

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                                                                 │
│  Bitwarden (bitbit.example.com)                             │
│  └─ Single source of truth for all secrets                    │
│                                                                 │
└────────────────────┬────────────────────────────────────────────┘
                     │
        ┌────────────┴────────────┐
        │                         │
        ▼                         ▼
┌───────────────┐         ┌──────────────────┐
│               │         │                  │
│ GitHub        │         │ DevOps Server    │
│ Secrets       │         │ .env file        │
│               │         │                  │
└───────┬───────┘         └────────┬─────────┘
        │                          │
        │  Deploy via              │  Loaded by
        │  GitHub Actions          │  Docker Compose
        │                          │
        ▼                          ▼
┌─────────────────────────────────────────┐
│                                         │
│   DevOps Services                       │
│   (Infisical, Semaphore, etc.)         │
│                                         │
└─────────────────────────────────────────┘
```

---

## 🔑 Required GitHub Secrets

### Deployment Secrets

| Secret Name | Purpose | Example | Required |
|-------------|---------|---------|----------|
| `DEVOPS_SERVER_IP` | DevOps server WireGuard IP | `10.0.0.1` | ✅ |
| `DEVOPS_SERVER_USER` | SSH user for DevOps server | `root` | ✅ |
| `DEVOPS_SERVER_SSH_KEY` | SSH private key for DevOps server | `-----BEGIN OPENSSH...` | ✅ |
| `VPN_SETUP_KEY` | WireGuard VPN setup key | `eyJhbGciOiJ...` | ✅ |
| `VPN_MANAGEMENT_URL` | WireGuard management URL | `https://vpn.example...` | ✅ |

### DevOps Application Secrets

| Secret Name | Purpose | Generate Command | Required |
|-------------|---------|------------------|----------|
| `DEVOPS_POSTGRES_PASSWORD` | Infisical PostgreSQL password | `openssl rand -base64 32` | ✅ |
| `DEVOPS_REDIS_PASSWORD` | Infisical Redis password | `openssl rand -base64 32` | ✅ |
| `DEVOPS_INFISICAL_ENCRYPTION_KEY` | Infisical master encryption key | `openssl rand -hex 16` | ✅ |
| `DEVOPS_SEMAPHORE_DB_PASSWORD` | Semaphore PostgreSQL password | `openssl rand -base64 32` | ✅ |
| `DEVOPS_SEMAPHORE_ADMIN_EMAIL` | Semaphore admin email | `admin@example.com` | ✅ |
| `DEVOPS_SEMAPHORE_ADMIN_PASSWORD` | Semaphore admin password | `openssl rand -base64 24` | ✅ |
| `DEVOPS_INFISICAL_CLIENT_ID` | Infisical Machine Identity ID | (from Infisical UI) | ⚠️* |
| `DEVOPS_INFISICAL_CLIENT_SECRET` | Infisical Machine Identity secret | (from Infisical UI) | ⚠️* |
| `DEVOPS_INFISICAL_ORG_ID` | Infisical Organization ID | (from Infisical UI) | ⚠️* |

**⚠️* = Required after initial Infisical setup**

### Optional Secrets (Email Features)

| Secret Name | Purpose | Required |
|-------------|---------|----------|
| `DEVOPS_SMTP_HOST` | SMTP server hostname | ❌ |
| `DEVOPS_SMTP_PORT` | SMTP server port | ❌ |
| `DEVOPS_SMTP_USERNAME` | SMTP username | ❌ |
| `DEVOPS_SMTP_PASSWORD` | SMTP password | ❌ |

### Notification Secrets

| Secret Name | Purpose | Required |
|-------------|---------|----------|
| `DISCORD_WEBHOOK_URL` | Discord notifications | ❌ |

---

## 🚀 Setup Process

### Step 1: Generate All Passwords

```bash
# Run this locally to generate all passwords
cd devops-stack

# Generate passwords
echo "POSTGRES_PASSWORD=$(openssl rand -base64 32 | tr -d '/+=')"
echo "REDIS_PASSWORD=$(openssl rand -base64 32 | tr -d '/+=')"
echo "INFISICAL_ENCRYPTION_KEY=$(openssl rand -hex 16)"
echo "SEMAPHORE_DB_PASSWORD=$(openssl rand -base64 32 | tr -d '/+=')"
echo "SEMAPHORE_ADMIN_PASSWORD=$(openssl rand -base64 24 | tr -d '/+=')"
```

### Step 2: Store in Bitwarden

**Create entry:** "DevOps Infrastructure Secrets"

**Fields to add:**
- All generated passwords from Step 1
- Deployment credentials (SSH key, WireGuard keys)
- Admin email

### Step 3: Add to GitHub Secrets

**Via GitHub CLI:**
```bash
# Deployment secrets (already set)
gh secret set DEVOPS_SERVER_IP --body "10.0.0.1"
gh secret set DEVOPS_SERVER_USER --body "root"
gh secret set DEVOPS_SERVER_SSH_KEY < ~/.ssh/devops_key
gh secret set VPN_SETUP_KEY --body "eyJ..."
gh secret set VPN_MANAGEMENT_URL --body "https://vpn.example.com:33073"

# Application secrets (NEW - need to add these)
gh secret set DEVOPS_POSTGRES_PASSWORD --body "$(openssl rand -base64 32 | tr -d '/+=')"
gh secret set DEVOPS_REDIS_PASSWORD --body "$(openssl rand -base64 32 | tr -d '/+=')"
gh secret set DEVOPS_INFISICAL_ENCRYPTION_KEY --body "$(openssl rand -hex 16)"
gh secret set DEVOPS_SEMAPHORE_DB_PASSWORD --body "$(openssl rand -base64 32 | tr -d '/+=')"
gh secret set DEVOPS_SEMAPHORE_ADMIN_EMAIL --body "admin@example.com"
gh secret set DEVOPS_SEMAPHORE_ADMIN_PASSWORD --body "$(openssl rand -base64 24 | tr -d '/+=')"

# Machine Identity (add after Infisical setup)
gh secret set DEVOPS_INFISICAL_CLIENT_ID --body "..."
gh secret set DEVOPS_INFISICAL_CLIENT_SECRET --body "..."
gh secret set DEVOPS_INFISICAL_ORG_ID --body "..."
```

**Via GitHub Web UI:**
1. Go to: `https://github.com/your-org/devops-stack/settings/secrets/actions`
2. Click "New repository secret"
3. Add each secret with the name and value from Bitwarden

### Step 4: Deploy via GitHub Actions

The deployment workflow will automatically:
1. Connect to DevOps server via WireGuard VPN
2. Create `/opt/devops-stack/.env` with all secrets
3. Deploy Docker Compose stack
4. Validate services are healthy

---

## 🔄 Workflow Integration

### How It Works

1. **GitHub Actions starts** → Reads secrets from GitHub
2. **Connects via VPN** → Uses WireGuard to access DevOps server
3. **Creates .env file** → Deploys secrets securely via SSH
4. **Deploys stack** → `docker compose up -d`
5. **Validates** → Checks all services are healthy

### Security Features

✅ **Secrets never logged** → `no_log: true` on all sensitive tasks  
✅ **Encrypted in transit** → SSH/VPN encrypted connections  
✅ **Secure file permissions** → `.env` is `600 root:root`  
✅ **Never committed to git** → `.env` is gitignored  
✅ **Audit trail** → All deployments logged in GitHub Actions  

---

## 🔄 Updating Secrets

### Rotating Passwords

**⚠️ WARNING: Never rotate `INFISICAL_ENCRYPTION_KEY` after initial setup!**

To rotate other passwords:

```bash
# 1. Generate new password
NEW_PASSWORD=$(openssl rand -base64 32 | tr -d '/+=')

# 2. Update in Bitwarden
# (Manual step)

# 3. Update in GitHub Secrets
gh secret set DEVOPS_POSTGRES_PASSWORD --body "$NEW_PASSWORD"

# 4. Trigger deployment
gh workflow run deploy-devops-infrastructure.yml --ref production

# 5. Verify services restart successfully
```

### Adding Machine Identity (After Initial Setup)

After deploying Infisical for the first time:

1. **Login to Infisical**: `https://devops-infisical.example.com`
2. **Create Organization** → Complete setup wizard
3. **Create Machine Identity**:
   - Go to: Organization Settings → Machine Identities
   - Click "Create Machine Identity"
   - Name: `semaphore-ci`
   - Copy: Client ID, Client Secret, Organization ID
4. **Update GitHub Secrets**:
   ```bash
   gh secret set DEVOPS_INFISICAL_CLIENT_ID --body "..."
   gh secret set DEVOPS_INFISICAL_CLIENT_SECRET --body "..."
   gh secret set DEVOPS_INFISICAL_ORG_ID --body "..."
   ```
5. **Redeploy**:
   ```bash
   gh workflow run deploy-devops-infrastructure.yml --ref production
   ```

---

## 🧪 Testing & Validation

### Validate Secrets Before Deployment

```bash
# Check which secrets are set in GitHub
gh secret list

# Validate .env file on server (after deployment)
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/validate-devops-env.yml
```

### Manual .env Deployment (Emergency)

If GitHub Actions is unavailable:

```bash
# 1. Create .env file locally from Bitwarden
nano /tmp/devops.env
# (paste values from Bitwarden)

# 2. Deploy via Ansible
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-devops-env.yml

# Or deploy manually via SSH
scp -i ~/.ssh/devops_key /tmp/devops.env root@10.0.0.1:/opt/devops-stack/.env
ssh root@10.0.0.1 "chmod 600 /opt/devops-stack/.env"

# 3. Restart services
ssh root@10.0.0.1 "cd /opt/devops-stack && docker compose up -d"

# 4. Delete local copy
rm /tmp/devops.env
```

---

## 🔒 Security Best Practices

### DO ✅

- Store all secrets in Bitwarden as single source of truth
- Use GitHub Secrets for automated deployments
- Generate strong random passwords (`openssl rand -base64 32`)
- Set `.env` file permissions to `600`
- Rotate passwords every 90 days (except INFISICAL_ENCRYPTION_KEY)
- Use WireGuard VPN for all server access
- Audit all deployments via GitHub Actions logs

### DON'T ❌

- Never commit `.env` files to git
- Never send secrets via email or Slack
- Never rotate `INFISICAL_ENCRYPTION_KEY` after initial setup
- Never store secrets in code or docker-compose.yml
- Never expose secrets in logs or error messages
- Never access server without VPN
- Never store secrets in CI logs or artifacts

---

## 📊 Secret Usage Matrix

| Secret | GitHub Actions | Server .env | Bitwarden | Infisical UI |
|--------|---------------|-------------|-----------|--------------|
| POSTGRES_PASSWORD | ✅ | ✅ | ✅ | ❌ |
| REDIS_PASSWORD | ✅ | ✅ | ✅ | ❌ |
| INFISICAL_ENCRYPTION_KEY | ✅ | ✅ | ✅ | ❌ |
| SEMAPHORE_DB_PASSWORD | ✅ | ✅ | ✅ | ❌ |
| SEMAPHORE_ADMIN_EMAIL | ✅ | ✅ | ✅ | ❌ |
| SEMAPHORE_ADMIN_PASSWORD | ✅ | ✅ | ✅ | ❌ |
| INFISICAL_CLIENT_ID | ✅ | ✅ | ✅ | ✅ (generated) |
| INFISICAL_CLIENT_SECRET | ✅ | ✅ | ✅ | ✅ (generated) |
| INFISICAL_ORG_ID | ✅ | ✅ | ✅ | ✅ (from UI) |

---

## 🆘 Troubleshooting

### Services Won't Start

**Check .env file exists:**
```bash
ssh root@10.0.0.1 "ls -la /opt/devops-stack/.env"
```

**Validate environment variables:**
```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/validate-devops-env.yml
```

### GitHub Actions Deployment Fails

**Check secrets are set:**
```bash
gh secret list | grep DEVOPS_
```

**View deployment logs:**
```bash
gh run list --workflow=deploy-devops-infrastructure.yml --limit=1
gh run view <RUN_ID> --log
```

### Machine Identity Not Working

1. Verify secrets are set in GitHub
2. Check Infisical UI for active machine identities
3. Restart Semaphore container:
   ```bash
   ssh root@10.0.0.1 "cd /opt/devops-stack && docker compose restart semaphore"
   ```

---

## 📚 Related Documentation

- [Deployment Workflow](.github/DEPLOYMENT.md)
- [VPN-Only Access Migration](./docs/architecture/SECURITY-ANALYSIS-VPN-ACCESS.md)
- [Docker Compose Configuration](./docker/devops-server/docker-compose.prod.yml)
- [Environment Variables Example](./docker/devops-server/.env.example)
