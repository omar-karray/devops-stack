# 🔄 .env Workflow - Complete Explanation

## 📚 Table of Contents
1. [Overview](#overview)
2. [Before (Manual)](#before-manual)
3. [After (Automated)](#after-automated)
4. [Step-by-Step Flow](#step-by-step-flow)
5. [Security Model](#security-model)
6. [Troubleshooting](#troubleshooting)

---

## 🎯 Overview

### The Problem We're Solving

**Before:** Environment variables were manually managed on the server  
- ❌ No version control  
- ❌ Manual process  
- ❌ Easy to forget or lose  
- ❌ No audit trail  
- ❌ Deployment requires manual SSH  

**After:** Environment variables managed via GitHub Secrets  
- ✅ Version controlled (in GitHub)  
- ✅ Automated deployment  
- ✅ Backed up in Bitwarden  
- ✅ Full audit trail  
- ✅ One-click deployments  

---

## 🔴 BEFORE (Manual)

### Storage

```
┌─────────────────────────────────────────┐
│  Bitwarden (Manual Entry)               │
│  └─ DevOps Infrastructure Secrets      │
└─────────────────────────────────────────┘
                   │
                   │ (Manual Copy/Paste)
                   ▼
┌─────────────────────────────────────────┐
│  DevOps Server                          │
│  /opt/devops-stack/.env                 │
│  ├─ POSTGRES_PASSWORD=xxx               │
│  ├─ REDIS_PASSWORD=xxx                  │
│  └─ ...                                 │
└─────────────────────────────────────────┘
                   │
                   │ (docker compose reads)
                   ▼
┌─────────────────────────────────────────┐
│  Docker Containers                      │
│  ├─ infisical (uses POSTGRES_PASSWORD)  │
│  ├─ redis (uses REDIS_PASSWORD)         │
│  └─ semaphore (uses SEMAPHORE_*)        │
└─────────────────────────────────────────┘
```

### Deployment Process (Manual)

```bash
# 1. SSH into server
ssh root@10.0.0.1

# 2. Create/edit .env file manually
nano /opt/devops-stack/.env

# 3. Copy values from Bitwarden
# (prone to typos, copy-paste errors)

# 4. Save and set permissions
chmod 600 /opt/devops-stack/.env

# 5. Deploy
cd /opt/devops-stack
docker compose up -d
```

**Problems:**
- Manual process every time
- No audit trail of changes
- Secrets visible in terminal history
- Easy to make mistakes
- No way to recover if .env is lost

---

## 🟢 AFTER (Automated)

### Storage (Multi-Layer)

```
┌──────────────────────────────────────────────────────────────┐
│  LAYER 1: Bitwarden (passwords.example.com)                  │
│  🎯 SINGLE SOURCE OF TRUTH                                   │
│  ├─ DevOps Infrastructure Secrets                           │
│  │  ├─ POSTGRES_PASSWORD                                    │
│  │  ├─ REDIS_PASSWORD                                       │
│  │  └─ ... (all secrets)                                    │
│  └─ Backed up, encrypted, accessible by team                │
└──────────────────────────────────────────────────────────────┘
                           │
           ┌───────────────┴───────────────┐
           │                               │
           ▼                               ▼
┌────────────────────────┐   ┌────────────────────────┐
│ LAYER 2: GitHub        │   │ LAYER 2: Other KMS     │
│ Secrets                │   │ (Optional Backup)      │
│ ├─ DEVOPS_POSTGRES_*   │   │ ├─ AWS Secrets Manager │
│ ├─ DEVOPS_REDIS_*      │   │ ├─ Vault               │
│ └─ ... (all secrets)   │   │ └─ 1Password           │
└────────────────────────┘   └────────────────────────┘
           │
           │ (GitHub Actions)
           ▼
┌────────────────────────────────────────────┐
│  LAYER 3: Server                           │
│  /opt/devops-stack/.env                    │
│  (Generated automatically by GitHub        │
│   Actions, never manually edited)          │
└────────────────────────────────────────────┘
           │
           │ (docker compose reads)
           ▼
┌────────────────────────────────────────────┐
│  LAYER 4: Docker Containers                │
│  Services use environment variables        │
└────────────────────────────────────────────┘
```

### Deployment Process (Automated)

```bash
# 1. Trigger deployment (from anywhere!)
gh workflow run deploy-devops-infrastructure.yml --ref production

# OR: Just push to production branch
git push origin production

# GitHub Actions automatically:
# ├─ Reads secrets from GitHub
# ├─ Connects to server via WireGuard VPN
# ├─ Creates /opt/devops-stack/.env from secrets
# ├─ Sets permissions (600, root:root)
# ├─ Deploys docker-compose.yml
# ├─ Restarts services
# └─ Verifies health checks
```

**Benefits:**
- ✅ One command deployment
- ✅ Full audit trail in GitHub Actions logs
- ✅ No manual SSH required
- ✅ Secrets never exposed in terminal
- ✅ Reproducible deployments
- ✅ Can rollback easily

---

## 🔄 Step-by-Step Flow

### Phase 1: Initial Setup (One-Time)

```
1️⃣ Generate or extract existing secrets
   ├─ Run: ssh root@10.0.0.1 "cat /opt/devops-stack/.env"
   └─ Save values to SECRETS_CURRENT_VALUES.md

2️⃣ Add to Bitwarden
   ├─ Create entry: "DevOps Infrastructure Secrets"
   ├─ Add all secrets as custom fields
   └─ Save and backup

3️⃣ Add to GitHub Secrets
   ├─ Method A: Use script (recommended)
   │  └─ Run: ./scripts/setup-github-secrets.sh
   │
   └─ Method B: Manual via gh CLI
      └─ Run commands from SECRETS_CURRENT_VALUES.md

4️⃣ Clean up
   └─ Delete: .github/SECRETS_CURRENT_VALUES.md
```

### Phase 2: Automated Deployment

```
┌─────────────────────────────────────────────────────────────┐
│ STEP 1: Trigger Deployment                                  │
│ ├─ Developer: gh workflow run ... --ref production          │
│ └─ Or: git push origin production                           │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 2: GitHub Actions Starts                               │
│ ├─ Checks out code                                          │
│ ├─ Reads secrets from GitHub Secrets                        │
│ └─ Validates docker-compose.yml                             │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 3: Connect to WireGuard VPN                              │
│ ├─ Establishes VPN tunnel                                   │
│ ├─ Gets access to DevOps server private IP                  │
│ └─ Sets up SSH keys                                         │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 4: Backup Existing .env                                │
│ ├─ SSH into server: root@10.0.0.1                    │
│ ├─ Backup: .env → .env.backup.<timestamp>                   │
│ └─ Safety: Can rollback if needed                           │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 5: Generate New .env from GitHub Secrets               │
│ ├─ Create temp file locally with all env vars               │
│ ├─ Map: DEVOPS_POSTGRES_PASSWORD → POSTGRES_PASSWORD        │
│ ├─ Add headers and comments                                 │
│ └─ Set permissions: chmod 600                               │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 6: Deploy .env to Server                               │
│ ├─ SCP: /tmp/.env.deploy → /opt/devops-stack/.env           │
│ ├─ Set ownership: root:root                                 │
│ ├─ Set permissions: 600                                     │
│ └─ Verify: File exists and is secure                        │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 7: Deploy docker-compose.yml                           │
│ ├─ Copy new docker-compose.yml to server                    │
│ ├─ Compare with existing (detect changes)                   │
│ └─ Backup old version                                       │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 8: Restart Services (if needed)                        │
│ ├─ Run: docker compose up -d                                │
│ ├─ Docker reads .env file                                   │
│ ├─ Services get environment variables                       │
│ └─ Services restart with new config                         │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 9: Health Checks                                       │
│ ├─ Wait 20s for services to stabilize                       │
│ ├─ Check: All containers running?                           │
│ ├─ Check: Infisical API responding?                         │
│ ├─ Check: Semaphore API responding?                         │
│ └─ Check: step-ca healthy?                                  │
└─────────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 10: Cleanup & Notification                             │
│ ├─ Delete temp files                                        │
│ ├─ Send Discord notification                                │
│ └─ Log success in GitHub Actions                            │
└─────────────────────────────────────────────────────────────┘
```

---

## 🔒 Security Model

### Secrets at Rest

| Location | Encryption | Access Control | Audit |
|----------|-----------|----------------|-------|
| **Bitwarden** | ✅ AES-256 | ✅ Team access only | ✅ Full history |
| **GitHub Secrets** | ✅ Encrypted at rest | ✅ Org admins only | ✅ Actions logs |
| **Server .env** | ❌ Plaintext | ✅ root:root, 600 | ✅ File backups |
| **Docker Containers** | ❌ Memory only | ✅ Container isolation | ✅ Docker logs |

### Secrets in Transit

```
GitHub Secrets → GitHub Actions Runner
   ↓ (HTTPS, encrypted)
GitHub Actions → WireGuard VPN
   ↓ (WireGuard encrypted tunnel)
WireGuard VPN → DevOps Server
   ↓ (SSH encrypted, key-based auth)
DevOps Server → .env file
   ↓ (local filesystem, permissions 600)
Docker Compose → Containers
   ↓ (process memory)
Services use variables
```

**Security Layers:**
1. ✅ HTTPS (GitHub → Runner)
2. ✅ WireGuard VPN (Runner → Server)
3. ✅ SSH encryption (Commands → Server)
4. ✅ File permissions (Server storage)
5. ✅ Container isolation (Runtime)

### Access Control

**Who can access secrets?**

| Person/System | Bitwarden | GitHub Secrets | Server .env | Actions Logs |
|--------------|-----------|----------------|-------------|--------------|
| **DevOps Team** | ✅ Read/Write | ✅ Via eRuben | ✅ Via VPN+SSH | ✅ Read |
| **Developers** | ❌ No | ❌ No | ❌ No | ✅ Read (masked) |
| **GitHub Actions** | ❌ No | ✅ Read only | ✅ Write | ✅ Write |
| **Services** | ❌ No | ❌ No | ✅ Read | ❌ No |

---

## 🔧 Updating Secrets

### Scenario 1: Rotate a Password

```bash
# 1. Generate new password
NEW_PASSWORD=$(openssl rand -base64 32 | tr -d '/+=')

# 2. Update in Bitwarden
# (Manual: passwords.example.com)

# 3. Update in GitHub
gh secret set DEVOPS_POSTGRES_PASSWORD --body "$NEW_PASSWORD"

# 4. Deploy
gh workflow run deploy-devops-infrastructure.yml --ref production

# 5. Verify
# Services restart automatically with new password
```

### Scenario 2: Add New Secret

```bash
# 1. Add to Bitwarden first (source of truth)

# 2. Add to GitHub Secrets
gh secret set DEVOPS_NEW_SECRET --body "value"

# 3. Update docker-compose.prod.yml
# Add environment variable to service

# 4. Update .github/workflows/deploy-devops-infrastructure.yml
# Add to env section in "Deploy environment variables" step

# 5. Deploy
gh workflow run deploy-devops-infrastructure.yml --ref production
```

---

## 🆘 Troubleshooting

### Problem: Services won't start after deployment

**Check .env file exists:**
```bash
ssh root@10.0.0.1 "ls -la /opt/devops-stack/.env"
```

**Check .env file content (last 5 lines):**
```bash
ssh root@10.0.0.1 "tail -5 /opt/devops-stack/.env"
```

**Check Docker logs:**
```bash
ssh root@10.0.0.1 "cd /opt/devops-stack && docker compose logs infisical"
```

### Problem: GitHub Actions deployment fails

**Check secrets are set:**
```bash
gh secret list | grep DEVOPS_
```

**View deployment logs:**
```bash
gh run list --workflow=deploy-devops-infrastructure.yml --limit=1
gh run view <RUN_ID> --log
```

### Problem: Values don't match between GitHub and server

**Compare:**
```bash
# GitHub value (will be masked)
gh secret list | grep DEVOPS_POSTGRES_PASSWORD

# Server value
ssh root@10.0.0.1 "grep POSTGRES_PASSWORD /opt/devops-stack/.env"
```

**Fix:**
```bash
# Re-deploy to sync
gh workflow run deploy-devops-infrastructure.yml --ref production
```

---

## 📊 Comparison Matrix

| Feature | Manual (Before) | Automated (After) |
|---------|----------------|-------------------|
| **Deployment Speed** | 10-15 minutes | 3-5 minutes |
| **Error Prone** | ⚠️ High | ✅ Low |
| **Audit Trail** | ❌ None | ✅ Full |
| **Rollback** | ⚠️ Manual | ✅ Automatic |
| **Version Control** | ❌ No | ✅ Yes |
| **Team Access** | ⚠️ SSH required | ✅ GitHub only |
| **Security** | ⚠️ Manual SSH | ✅ VPN + SSH |
| **Secrets Exposed** | ⚠️ Terminal history | ✅ Never |
| **Backup** | ⚠️ Manual | ✅ Automatic |

---

## 🎯 Best Practices

### DO ✅

1. **Always update Bitwarden first** (source of truth)
2. **Then update GitHub Secrets** (for automation)
3. **Test deployments on a branch** before production
4. **Monitor GitHub Actions logs** for failures
5. **Keep .env.backup files** on server (automatic)
6. **Rotate passwords every 90 days** (except encryption key)
7. **Use strong random passwords** (openssl rand)
8. **Document all changes** in Notion
9. **Verify health checks** after deployment
10. **Keep multiple backups** (Bitwarden + other KMS)

### DON'T ❌

1. **Never commit .env files** to git
2. **Never rotate INFISICAL_ENCRYPTION_KEY** after setup
3. **Never manually edit .env** on server (use GitHub Actions)
4. **Never share secrets** via email/Slack/Discord
5. **Never log secrets** in code or scripts
6. **Never store secrets** in docker-compose.yml
7. **Never use weak passwords** (must be random, 32+ chars)
8. **Never skip health checks** after deployment
9. **Never deploy without VPN** access
10. **Never delete Bitwarden entry** (source of truth)

---

## 📚 Related Documentation

- [Secrets Management Guide](.github/SECRETS_MANAGEMENT.md)
- [Current Values (DELETE AFTER USE)](.github/SECRETS_CURRENT_VALUES.md)
- [Deployment Workflow](.github/DEPLOYMENT.md)
- [Setup Script](../scripts/setup-github-secrets.sh)
