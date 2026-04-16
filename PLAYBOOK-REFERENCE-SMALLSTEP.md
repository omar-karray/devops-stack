# 📋 Smallstep CA - Playbook Reference Guide

> **Quick reference: What each playbook does, which inventory to use, and exact command to run.**

---

## 📚 Table of Contents

- [Phase 1: Deploy & Initialize CA](#phase-1-deploy--initialize-ca)
- [Phase 2: Configure Staging Servers](#phase-2-configure-staging-servers)
- [Phase 3: Testing & Validation](#phase-3-testing--validation)
- [Phase 4: Monitoring & Operations](#phase-4-monitoring--operations)
- [Complete Command Reference](#complete-command-reference)

---

## Phase 1: Deploy & Initialize CA

### 1. `initialize-smallstep-ca.yml`

**What it does:**
- ✅ Creates CA data directory on DevOps server
- ✅ Pulls Smallstep CA Docker image
- ✅ Starts step-ca container
- ✅ Waits for CA initialization
- ✅ Verifies CA is healthy

**Target:** DevOps server (where Docker runs)

**Inventory:** `inventory/devops-servers.yml`

**Command:**
```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-smallstep-ca.yml
```

**When to run:** First time setup, or after CA removal

**Expected time:** 5-10 minutes

**Output:**
```
✅ CA data directory created: /opt/devops-stack/data/step-ca
✅ Smallstep CA container started
✅ CA is healthy and responding
✅ CA initialized successfully
🎉 Access: https://step-ca.example.com
```

---

## Phase 2: Configure Staging Servers

### 2. `configure-ssh-ca-trust.yml`

**What it does:**
- ✅ Retrieves SSH CA public key from Smallstep CA (on DevOps server)
- ✅ Installs CA public key on staging server(s)
- ✅ Configures SSHD to trust certificates from CA
- ✅ Validates SSHD configuration
- ✅ **Does NOT remove static SSH keys** (safe!)

**Target:** Staging servers (that will use certificate auth)

**Inventories:**
- **Test server:** `inventory/test-smallstep-server.yml` (recommended first!)
- **All staging:** `inventory/devops-staging-v3-hosts.yml` (after testing)
- **Custom:** Your own inventory with specific servers

**Commands:**

```bash
# For test server (RECOMMENDED FIRST!)
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml

# For all staging servers (after successful testing)
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/staging/configure-ssh-ca-trust.yml \
  --limit staging  # Only target staging group

# For specific server
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/staging/configure-ssh-ca-trust.yml \
  --limit server-name
```

**When to run:** After CA is deployed, before using certificate auth

**Expected time:** 2-5 minutes per server

**Output:**
```
✅ CA public key retrieved from DevOps
✅ CA public key installed: /etc/ssh/ca-devops.pub
✅ SSHD configured to trust CA
✅ Configuration validated
✅ Static keys still active (safe!)
```

---

### 3. `deploy-with-certificates-example.yml`

**What it does:**
- ✅ Requests SSH certificate from Smallstep CA (30 min TTL)
- ✅ Uses certificate to SSH into staging server(s)
- ✅ Runs example deployment tasks (info gathering, Docker status, etc.)
- ✅ Demonstrates complete certificate-based deployment workflow

**Target:** Staging servers (configured to trust CA)

**Inventories:**
- **Test server:** `inventory/test-smallstep-server.yml` (for testing)
- **Specific staging:** `inventory/devops-staging-v3-hosts.yml --limit staging`

**Commands:**

```bash
# Test with single server
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/deploy-with-certificates-example.yml

# Deploy to all staging
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/staging/deploy-with-certificates-example.yml \
  --limit staging
```

**When to run:** After `configure-ssh-ca-trust.yml`, for testing certificate auth

**Expected time:** 2-3 minutes

**Output:**
```
🔐 Requesting SSH certificate...
✅ Certificate issued (valid 30 min)
✅ SSH connection successful using certificate!
📊 System information retrieved
🐳 Docker containers listed
🎉 Deployment complete!
```

---

## Phase 3: Testing & Validation

### 4. `test-smallstep-ca-complete.yml`

**What it does:**
- ✅ **TEST 1:** CA health check (HTTP endpoint)
- ✅ **TEST 2:** Certificate issuance (request test cert)
- ✅ **TEST 3:** Staging server CA trust configuration
- ✅ **TEST 4:** SSH certificate authentication (end-to-end)
- ✅ **TEST 5:** End-to-end deployment simulation
- ✅ **TEST 6:** Certificate lifecycle & cleanup

**Target:** DevOps server + Staging server(s)

**Inventories:**
- **Test server:** `inventory/test-smallstep-server.yml` (recommended)
- **All staging:** `inventory/devops-staging-v3-hosts.yml`

**Commands:**

```bash
# Full test suite on test server
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml

# Full test suite on all staging
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml
```

**When to run:** After CA configuration, before production use

**Expected time:** 5-10 minutes

**Output:**
```
✅ TEST 1: CA Health Check - PASS
✅ TEST 2: Certificate Issuance - PASS
✅ TEST 3: CA Trust Configuration - PASS
✅ TEST 4: SSH Certificate Authentication - PASS
✅ TEST 5: End-to-End Deployment - PASS
✅ TEST 6: Certificate Lifecycle - PASS

🎉🎉🎉 ALL TESTS PASSED! 🎉🎉🎉
```

---

### 5. `verify-step-ca-persistence.yml`

**What it does:**
- ✅ Verifies data directory exists on host
- ✅ Checks CA configuration files present
- ✅ Checks CA private keys present (without displaying!)
- ✅ Checks SSH CA keys present
- ✅ Validates permissions
- ✅ Shows disk usage
- ✅ Optionally tests container restart (disabled by default)

**Target:** DevOps server (where CA runs)

**Inventory:** `inventory/devops-servers.yml`

**Command:**
```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/verify-step-ca-persistence.yml
```

**When to run:** After CA initialization, to verify data is persisted

**Expected time:** 1-2 minutes

**Output:**
```
✅ Data directory: /opt/devops-stack/data/step-ca
✅ CA configuration: Present
✅ CA certificates: Present
✅ CA private keys: Present (3 files)
✅ SSH CA keys: Present
✅ VERDICT: DATA IS PROPERLY PERSISTED
```

---

## Phase 4: Monitoring & Operations

### 6. `monitor-smallstep-ca.yml`

**What it does:**
- ✅ CA health status (HTTP endpoint)
- ✅ Container health and uptime
- ✅ Resource usage (CPU, memory)
- ✅ Certificate issuance statistics (1h, 24h, 7d)
- ✅ Error rates and recent errors
- ✅ Recent certificate activity (last 5)
- ✅ Performance metrics (API response time)
- ✅ Summary with recommendations

**Target:** DevOps server (where CA runs)

**Inventory:** `inventory/devops-servers.yml`

**Command:**
```bash
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml
```

**When to run:** Daily/weekly for monitoring, or when investigating issues

**Expected time:** 1-2 minutes

**Output:**
```
🏥 CA HEALTH STATUS: ✅ OK
🐳 CONTAINER STATUS: running (healthy)
💾 RESOURCE USAGE: CPU 2.5% | Memory 45MB
📊 CERTIFICATES (24h): 32 issued | 0 errors
⏱️  PERFORMANCE: 0.234s (EXCELLENT)
✅ OVERALL STATUS: HEALTHY
```

---

## Complete Command Reference

### 📋 Quick Copy-Paste Commands

```bash
# ═══════════════════════════════════════════════════════════════
# PHASE 1: DEPLOY CA (DevOps Server)
# ═══════════════════════════════════════════════════════════════

# 1. Initialize Smallstep CA on DevOps server
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-smallstep-ca.yml

# 2. Verify persistence
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/verify-step-ca-persistence.yml

# ═══════════════════════════════════════════════════════════════
# PHASE 2: CONFIGURE TEST SERVER
# ═══════════════════════════════════════════════════════════════

# 3. Configure test server to trust CA
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml

# 4. Run comprehensive tests
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml

# 5. Test example deployment
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/deploy-with-certificates-example.yml

# ═══════════════════════════════════════════════════════════════
# PHASE 3: MONITORING (Daily/Weekly)
# ═══════════════════════════════════════════════════════════════

# 6. Full monitoring report
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml

# 7. Quick dashboard (alternative - bash script)
./scripts/monitor-step-ca.sh

# ═══════════════════════════════════════════════════════════════
# PHASE 4: EXPAND TO MORE SERVERS (After Validation)
# ═══════════════════════════════════════════════════════════════

# 8. Configure specific staging server
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/staging/configure-ssh-ca-trust.yml \
  --limit staging-server-name

# 9. Configure all staging servers
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/staging/configure-ssh-ca-trust.yml \
  --limit staging
```

---

## 🎯 Typical Workflow

### Initial Setup (One-time)

```bash
# Step 1: Deploy CA to DevOps
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-smallstep-ca.yml

# Step 2: Verify persistence
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/verify-step-ca-persistence.yml

# Step 3: Configure test server
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml

# Step 4: Run full tests
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml
```

### Daily Operations

```bash
# Quick monitoring check
./scripts/monitor-step-ca.sh

# OR full report
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml
```

### Adding New Servers

```bash
# Configure new server
ansible-playbook -i inventory/your-inventory.yml \
  playbooks/staging/configure-ssh-ca-trust.yml \
  --limit new-server

# Test new server
ansible-playbook -i inventory/your-inventory.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml \
  --limit new-server
```

---

## 📊 Playbook Matrix

| Playbook | Target | Inventory | Phase | Run When |
|----------|--------|-----------|-------|----------|
| `initialize-smallstep-ca.yml` | DevOps | `devops-servers.yml` | 1 | First time / CA removal |
| `configure-ssh-ca-trust.yml` | Staging | `test-smallstep-server.yml` | 2 | Before using certs |
| `deploy-with-certificates-example.yml` | Staging | `test-smallstep-server.yml` | 2 | Testing cert auth |
| `test-smallstep-ca-complete.yml` | Both | `test-smallstep-server.yml` | 3 | After configuration |
| `verify-step-ca-persistence.yml` | DevOps | `devops-servers.yml` | 3 | After CA init |
| `monitor-smallstep-ca.yml` | DevOps | `devops-servers.yml` | 4 | Daily/weekly |

---

## 🔍 Inventory Files Explained

### `inventory/devops-servers.yml`
**Contains:** DevOps server (10.0.0.1)  
**Use for:** CA deployment, monitoring, verification  
**Target group:** `devops`

### `inventory/test-smallstep-server.yml`
**Contains:** Single test staging server  
**Use for:** Initial testing, validation  
**Target group:** `test-staging`  
**⚠️ Important:** Update `ansible_host` with your test server IP!

### `inventory/devops-staging-v3-hosts.yml`
**Contains:** DevOps + all staging servers  
**Use for:** Production rollout, all servers  
**Target groups:** `devops`, `staging`, `all`  
**Tip:** Use `--limit staging` to target only staging servers

---

## 🎯 Common Use Cases

### Use Case 1: First-Time Setup

```bash
# 1. Deploy CA
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-smallstep-ca.yml

# 2. Configure test server
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml

# 3. Test everything
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml
```

### Use Case 2: Daily Health Check

```bash
# Quick check (2 min)
./scripts/monitor-step-ca.sh

# Full report (5 min)
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml
```

### Use Case 3: Add New Staging Server

```bash
# 1. Add server to inventory
vim inventory/devops-staging-v3-hosts.yml

# 2. Configure server
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/staging/configure-ssh-ca-trust.yml \
  --limit new-server-name

# 3. Test server
ansible-playbook -i inventory/devops-staging-v3-hosts.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml \
  --limit new-server-name
```

### Use Case 4: Troubleshooting

```bash
# Check CA health
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml

# Verify persistence
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/verify-step-ca-persistence.yml

# Re-test certificate auth
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml
```

---

## 🚨 Important Notes

### About `--limit`

Use `--limit` to target specific hosts or groups:

```bash
# Target specific host
--limit server-name

# Target group
--limit staging

# Target multiple hosts
--limit "server1,server2"

# Target pattern
--limit "staging-*"
```

### About Inventory Selection

**DevOps operations** (CA itself):
- Use `inventory/devops-servers.yml`
- Targets: step-ca container, monitoring, persistence

**Staging operations** (servers using certs):
- Use `inventory/test-smallstep-server.yml` (testing)
- Use `inventory/devops-staging-v3-hosts.yml` (production)
- Targets: SSHD configuration, certificate auth testing

### About Safety

**Safe to run multiple times:**
- ✅ All playbooks are idempotent
- ✅ Won't break existing configuration
- ✅ Won't remove static SSH keys

**Require caution:**
- ⚠️ `initialize-smallstep-ca.yml` - Reinitializing CA creates NEW CA identity!

---

## 📚 Related Documentation

- [Quick Start Guide](QUICKSTART-SMALLSTEP.md) - Step-by-step deployment
- [Implementation Guide](docs/guides/Smallstep-CA-SSH-Certificates-Implementation-Guide.md) - Deep dive
- [Monitoring Guide](docs/guides/Smallstep-CA-Monitoring-Observability-Guide.md) - Operations
- [Gradual Rollout Plan](docs/guides/Smallstep-CA-Gradual-Rollout-Plan.md) - Safe deployment

---

**Last Updated:** 2026-01-14  
**Quick Ref Version:** 1.0
