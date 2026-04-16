# 🔄 GitHub Secrets Deployment Flow - Visual Guide

## 📊 Complete Flow Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                                                                     │
│  YOU: Trigger Deployment                                           │
│  gh workflow run deploy-devops-infrastructure.yml                  │
│                                                                     │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  GITHUB: Workflow Starts                                            │
│  ├─ Reads: .github/workflows/deploy-devops-infrastructure.yml      │
│  └─ Spins up: Ubuntu Runner (temporary VM)                         │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  STEP 1-7: Prerequisites                                            │
│  ├─ Checkout code                                                   │
│  ├─ Connect to WireGuard VPN (gets access to server)                 │
│  ├─ Setup SSH keys                                                  │
│  ├─ Validate docker-compose.yml                                    │
│  ├─ Create deployment package                                      │
│  └─ Backup current server state                                    │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  STEP 8: Deploy Environment Variables (.env file) ⭐                │
│                                                                     │
│  A. LOAD SECRETS FROM GITHUB                                       │
│  ┌────────────────────────────────────────────────────┐            │
│  │ env:                                               │            │
│  │   DEVOPS_POSTGRES_PASSWORD: ${{ secrets.xxx }}    │            │
│  │   DEVOPS_REDIS_PASSWORD: ${{ secrets.xxx }}       │            │
│  │   DEVOPS_INFISICAL_ENCRYPTION_KEY: ${{ ... }}     │            │
│  │   ... (all 13 secrets)                            │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ GitHub injects secret values into runner environment      │
│        ▼                                                            │
│  B. CREATE .ENV FILE ON RUNNER                                     │
│  ┌────────────────────────────────────────────────────┐            │
│  │ cat > /tmp/.env.deploy << EOF                     │            │
│  │ # Headers and comments                            │            │
│  │ POSTGRES_PASSWORD=${DEVOPS_POSTGRES_PASSWORD}     │            │
│  │ REDIS_PASSWORD=${DEVOPS_REDIS_PASSWORD}           │            │
│  │ INFISICAL_ENCRYPTION_KEY=${DEVOPS_...KEY}         │            │
│  │ ... (all variables mapped)                        │            │
│  │ EOF                                                │            │
│  │                                                    │            │
│  │ chmod 600 /tmp/.env.deploy                        │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ File created on GitHub Actions runner                     │
│        ▼                                                            │
│  C. BACKUP EXISTING .ENV ON SERVER                                 │
│  ┌────────────────────────────────────────────────────┐            │
│  │ ssh root@10.0.0.1 (via VPN)                │            │
│  │   if [ -f /opt/devops-stack/.env ]; then          │            │
│  │     cp .env .env.backup.1737828000                │            │
│  │   fi                                               │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ Old .env safely backed up                                 │
│        ▼                                                            │
│  D. TRANSFER .ENV TO SERVER                                        │
│  ┌────────────────────────────────────────────────────┐            │
│  │ scp -i ~/.ssh/devops_key /tmp/.env.deploy \       │            │
│  │     root@10.0.0.1:/opt/devops-stack/.env   │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ File transferred over encrypted VPN + SSH                 │
│        ▼                                                            │
│  E. SET SECURE PERMISSIONS ON SERVER                               │
│  ┌────────────────────────────────────────────────────┐            │
│  │ ssh root@10.0.0.1                           │            │
│  │   chmod 600 /opt/devops-stack/.env                │            │
│  │   chown root:root /opt/devops-stack/.env          │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ Only root can read the .env file                          │
│        ▼                                                            │
│  F. CLEANUP RUNNER                                                 │
│  ┌────────────────────────────────────────────────────┐            │
│  │ rm -f /tmp/.env.deploy                            │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ No secrets left on runner                                 │
│        ▼                                                            │
│  ✅ Environment variables deployed!                                │
│                                                                     │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  STEP 9: Deploy docker-compose.yml                                 │
│  ├─ Transfer updated docker-compose.yml to server                  │
│  ├─ Compare with existing version                                  │
│  └─ If changed, mark for restart                                   │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  SERVER: Docker Compose Restart (if needed)                        │
│  ┌────────────────────────────────────────────────────┐            │
│  │ cd /opt/devops-stack                              │            │
│  │ docker compose up -d                              │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ Docker Compose reads /opt/devops-stack/.env               │
│        ▼                                                            │
│  ┌────────────────────────────────────────────────────┐            │
│  │ POSTGRES_PASSWORD=dXZT... ──→ infisical-postgres  │            │
│  │ REDIS_PASSWORD=qaS8... ──────→ infisical-redis    │            │
│  │ INFISICAL_ENCRYPTION_KEY... ─→ infisical          │            │
│  │ SEMAPHORE_DB_PASSWORD=... ───→ semaphore-postgres │            │
│  │ SEMAPHORE_ADMIN_EMAIL=... ───→ semaphore          │            │
│  │ SEMAPHORE_ADMIN_PASSWORD... ─→ semaphore          │            │
│  │ INFISICAL_CLIENT_ID=... ─────→ semaphore          │            │
│  │ SMTP_* ──────────────────────→ infisical          │            │
│  └────────────────────────────────────────────────────┘            │
│        │                                                            │
│        │ Each container gets its environment variables              │
│        ▼                                                            │
│  ✅ All services start with correct secrets!                       │
│                                                                     │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  STEP 10: Health Checks                                            │
│  ├─ Check: All containers running?                                 │
│  ├─ Check: Infisical API responding?                               │
│  ├─ Check: Semaphore API responding?                               │
│  └─ Check: step-ca healthy?                                        │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  ✅ DEPLOYMENT COMPLETE!                                            │
│  ├─ Services running with updated environment variables            │
│  ├─ Old .env backed up                                             │
│  └─ No secrets exposed in logs                                     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 🔑 Key Points

### 1. **Secret Name Mapping**

GitHub Secrets use `DEVOPS_` prefix, server .env uses original names:

| GitHub Secret | → | Server .env Variable |
|--------------|---|---------------------|
| `DEVOPS_POSTGRES_PASSWORD` | → | `POSTGRES_PASSWORD` |
| `DEVOPS_REDIS_PASSWORD` | → | `REDIS_PASSWORD` |
| `DEVOPS_INFISICAL_ENCRYPTION_KEY` | → | `INFISICAL_ENCRYPTION_KEY` |
| `DEVOPS_SEMAPHORE_DB_PASSWORD` | → | `SEMAPHORE_DB_PASSWORD` |
| ... | → | ... |

**Why the prefix?**
- Distinguishes DevOps secrets from staging/production app secrets
- Makes it clear which secrets are for infrastructure
- Prevents naming conflicts

### 2. **Security Layers**

```
GitHub Secrets (encrypted at rest)
    ↓ HTTPS
GitHub Actions Runner (temporary VM)
    ↓ WireGuard VPN (encrypted tunnel)
WireGuard VPN Gateway
    ↓ SSH (encrypted)
DevOps Server .env (600 permissions, root only)
    ↓ Process memory
Docker Containers (isolated)
```

### 3. **What Gets Logged?**

**✅ Visible in GitHub Actions logs:**
- Deployment steps
- File transfers (not content)
- Health check results
- Success/failure status

**❌ NEVER visible in logs:**
- Secret values (automatically masked by GitHub)
- .env file content
- Environment variable values

**Example log output:**
```
🔐 Deploying environment variables...
📥 Backing up existing .env (if exists)...
✅ Existing .env backed up
📤 Deploying .env to server...
✅ .env file deployed with secure permissions (600, root:root)
🧹 Local temp file cleaned up
✅ Environment variables deployed successfully
```

### 4. **Automatic Backup**

Every deployment automatically backs up the old .env:

```bash
# Server has:
/opt/devops-stack/
  ├── .env                    # Current (just deployed)
  ├── .env.backup.1737828000  # Previous deployment
  ├── .env.backup.1737825000  # 2 deployments ago
  └── .env.backup.1737820000  # 3 deployments ago
```

**To rollback:**
```bash
ssh root@10.0.0.1
cd /opt/devops-stack
cp .env.backup.1737828000 .env
docker compose up -d
```

---

## 🔄 Example: Complete Deployment

### Trigger:
```bash
gh workflow run deploy-devops-infrastructure.yml --ref PROJ-2810-step-ca
```

### GitHub Actions executes:

**Step 8 (Environment Variables):**
```yaml
- name: 🔐 Deploy environment variables to server
  env:
    DEVOPS_POSTGRES_PASSWORD: ${{ secrets.DEVOPS_POSTGRES_PASSWORD }}
    # ... all secrets loaded
  run: |
    # Create .env from secrets
    cat > /tmp/.env.deploy << EOF
    POSTGRES_PASSWORD=${DEVOPS_POSTGRES_PASSWORD}
    REDIS_PASSWORD=${DEVOPS_REDIS_PASSWORD}
    # ... etc
    EOF
    
    # Secure it
    chmod 600 /tmp/.env.deploy
    
    # Backup old .env on server
    ssh root@10.0.0.1 "cp .env .env.backup.$(date +%s)"
    
    # Deploy new .env
    scp /tmp/.env.deploy root@10.0.0.1:/opt/devops-stack/.env
    
    # Set permissions on server
    ssh root@10.0.0.1 "chmod 600 /opt/devops-stack/.env"
    
    # Cleanup
    rm /tmp/.env.deploy
```

**What happens on server:**
```bash
# Before deployment:
$ ls -la /opt/devops-stack/.env
-rw------- 1 root root 1024 Jan 14 10:00 .env

# During deployment:
# 1. Old .env backed up
$ ls -la /opt/devops-stack/.env*
-rw------- 1 root root 1024 Jan 14 10:00 .env
-rw------- 1 root root 1024 Jan 14 10:00 .env.backup.1737828000

# 2. New .env deployed
$ ls -la /opt/devops-stack/.env
-rw------- 1 root root 1024 Jan 15 18:00 .env  # NEW!

# 3. Docker reads new .env
$ docker compose up -d
# Services restart with new environment variables
```

---

## 🆘 Troubleshooting

### Services won't start after deployment

**Check .env exists:**
```bash
ssh root@10.0.0.1 "ls -la /opt/devops-stack/.env"
```

**Check .env has values:**
```bash
ssh root@10.0.0.1 "wc -l /opt/devops-stack/.env"
# Should show ~60 lines
```

**Check Docker can read .env:**
```bash
ssh root@10.0.0.1 "cd /opt/devops-stack && docker compose config"
# Should show resolved environment variables
```

### Deployment fails at Step 8

**Check GitHub Secrets are set:**
```bash
gh secret list | grep DEVOPS_
# Should show all 13 secrets
```

**Check VPN connection:**
```bash
# In GitHub Actions logs, look for:
✅ DevOps server reachable via WireGuard
```

**Check SSH access:**
```bash
# In GitHub Actions logs, look for:
✅ SSH configured for DevOps server (via WireGuard mesh)
```

---

## 📝 Summary

**Current Flow (Simple):**
1. You store secrets in GitHub Secrets (one time)
2. You trigger deployment
3. GitHub Actions reads secrets
4. Creates .env file from secrets
5. Deploys .env to server via VPN
6. Docker Compose reads .env
7. Services start with secrets

**Key Benefits:**
- ✅ No manual SSH required
- ✅ Secrets never exposed in logs
- ✅ Automatic backup before changes
- ✅ Full audit trail
- ✅ One command deployment
- ✅ Reproducible and automated

**Later (Optional):**
- Add secrets to Bitwarden for long-term backup
- Bitwarden becomes secondary backup only
- GitHub Secrets remains the automation source
