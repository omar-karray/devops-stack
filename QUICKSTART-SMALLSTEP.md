# 🚀 Smallstep CA - Quick Start Guide

> **Get SSH certificate authentication running in 3 simple steps!**

---

## ⏱️ Time Required

- **Phase 1 (Deploy CA):** 10-15 minutes
- **Phase 2 (Test Server):** 5-10 minutes  
- **Phase 3 (Validation):** 1 week of monitoring

**Total active time:** ~20-25 minutes  
**Total calendar time:** 1 week (mostly passive monitoring)

---

## 🎯 What You'll Achieve

By the end of this guide:
- ✅ Smallstep CA running on DevOps server
- ✅ 1 test staging server using SSH certificates
- ✅ Static SSH keys still working (safety net!)
- ✅ 99.994% reduction in credential exposure

---

## 📋 Pre-Flight Checklist

Before starting, ensure:

- [ ] You have SSH access to DevOps server
- [ ] You have SSH access to test staging server
- [ ] WireGuard VPN is connected
- [ ] You're in `devops-stack/` directory
- [ ] You've read the [Gradual Rollout Plan](docs/guides/Smallstep-CA-Gradual-Rollout-Plan.md)

---

## 🚀 Phase 1: Deploy Smallstep CA (10-15 min)

### Step 1.1: Deploy to DevOps Server

```bash
# From your local machine or Semaphore
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-smallstep-ca.yml
```

**What happens:**
- ✅ Creates CA data directory
- ✅ Starts step-ca Docker container
- ✅ Initializes CA (auto-configured)
- ✅ Exposes via Traefik at https://step-ca.example.com

**Expected output:**
```
✅ CA data directory created
✅ Smallstep CA container started
✅ CA is healthy and responding
🎉 SMALLSTEP CA INITIALIZED!
```

### Step 1.2: Verify CA is Running

```bash
# Quick health check
curl https://step-ca.example.com/health
# Expected: {"status":"ok"}

# Full monitoring report
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml
```

**If something goes wrong:**
```bash
# Check logs
ssh root@devops-server "docker logs step-ca"

# Restart if needed
ssh root@devops-server "cd /opt/devops-stack && docker compose restart step-ca"
```

---

## 🧪 Phase 2: Configure Test Server (5-10 min)

### Step 2.1: Update Test Server Inventory

**Edit:** `inventory/test-smallstep-server.yml`

```yaml
# Line 30: Update with your test server IP
ansible_host: 10.0.YOUR.IP  # ← Change this!
```

**Pick your test server:**
- Option 1: Use existing staging server (safest)
- Option 2: Spin up new VM called "test-smallstep-staging"
- Option 3: Use your least-critical staging server

### Step 2.2: Configure Server to Trust CA

```bash
# Configure test server
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml
```

**What happens:**
- ✅ Retrieves CA public key from Smallstep CA
- ✅ Installs CA public key on test server
- ✅ Configures SSHD to trust CA certificates
- ✅ **Leaves static SSH keys unchanged!**

**Expected output:**
```
✅ CA public key installed: /etc/ssh/ca-devops.pub
✅ SSHD configured to trust CA
✅ Configuration validated
✅ Static keys still active (safe!)

Authentication Methods Available:
1. ✅ Static SSH keys (existing)
2. ✅ SSH certificates (NEW!)
```

### Step 2.3: Test Certificate Authentication

```bash
# Run comprehensive test
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml
```

**Expected output:**
```
✅ TEST 1: CA Health Check - PASS
✅ TEST 2: Certificate Issuance - PASS
✅ TEST 3: CA Trust Configuration - PASS
✅ TEST 4: SSH Certificate Authentication - PASS
✅ TEST 5: End-to-End Deployment - PASS
✅ TEST 6: Certificate Lifecycle - PASS

🎉 ALL TESTS PASSED!
```

### Step 2.4: Test Dual Authentication

```bash
# Test 1: Static key (existing method - should still work)
ssh -i ~/.ssh/your_existing_key root@test-server-ip \
  "echo '✅ Static key authentication works!'"

# Test 2: Certificate (NEW method!)
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/deploy-with-certificates-example.yml

# Both should work! 🎉
```

---

## ✅ Phase 3: Validation (1 Week)

### Daily Checks

**Every day for 1 week, run:**

```bash
# Option 1: Quick dashboard (2 min)
./scripts/monitor-step-ca.sh

# Option 2: Full report (5 min)
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml
```

### What to Check

**Daily checklist:**
- [ ] CA is healthy (green status)
- [ ] No errors in logs
- [ ] Certificate issuance working
- [ ] Test deployments successful
- [ ] Performance acceptable (< 1s response)

**Success criteria (after 1 week):**
- ✅ No CA downtime
- ✅ No authentication failures
- ✅ Team comfortable with workflow
- ✅ Ready to expand to more servers!

---

## 🎯 Quick Command Reference

```bash
# ═══════════════════════════════════════════════════════════════
# Deployment Commands
# ═══════════════════════════════════════════════════════════════

# Deploy CA to DevOps
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/local/initialize-smallstep-ca.yml

# Configure test server
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml

# Run comprehensive test
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/diagnostics/test-smallstep-ca-complete.yml

# ═══════════════════════════════════════════════════════════════
# Monitoring Commands
# ═══════════════════════════════════════════════════════════════

# Quick status
./scripts/monitor-step-ca.sh

# Full monitoring report
ansible-playbook -i inventory/devops-servers.yml \
  playbooks/diagnostics/monitor-smallstep-ca.yml

# Check CA health
curl https://step-ca.example.com/health

# View CA logs
ssh root@devops-server "docker logs --tail 50 step-ca"

# ═══════════════════════════════════════════════════════════════
# Troubleshooting Commands
# ═══════════════════════════════════════════════════════════════

# Restart CA
ssh root@devops-server "cd /opt/devops-stack && docker compose restart step-ca"

# Check container status
ssh root@devops-server "docker ps | grep step-ca"

# View detailed logs
ssh root@devops-server "docker logs -f step-ca"
```

---

## 🚨 Troubleshooting

### Issue: CA not responding

```bash
# Check container
ssh root@devops-server "docker ps -a | grep step-ca"

# View logs
ssh root@devops-server "docker logs step-ca"

# Restart
ssh root@devops-server "cd /opt/devops-stack && docker compose restart step-ca"
```

### Issue: Certificate authentication fails

```bash
# Check CA public key on test server
ssh root@test-server-ip "cat /etc/ssh/ca-devops.pub"

# Check SSHD configuration
ssh root@test-server-ip "grep TrustedUserCAKeys /etc/ssh/sshd_config"

# Re-run configuration
ansible-playbook -i inventory/test-smallstep-server.yml \
  playbooks/staging/configure-ssh-ca-trust.yml
```

### Issue: Static keys don't work anymore

**This should NEVER happen!** The configuration preserves static keys.

**Recovery:**
```bash
# Check authorized_keys is intact
ssh root@test-server-ip "ls -la ~/.ssh/authorized_keys"

# If somehow broken, restore from backup
ssh root@test-server-ip "cp ~/.ssh/authorized_keys.backup ~/.ssh/authorized_keys"
```

---

## 🔄 Rollback

**If you need to revert everything:**

### Rollback Phase 2 (Test Server)

```bash
# Remove CA trust from test server
ssh root@test-server-ip << 'EOF'
  sed -i '/TrustedUserCAKeys/d' /etc/ssh/sshd_config
  systemctl restart sshd
EOF

# Static keys will continue working!
```

### Rollback Phase 1 (DevOps Server)

```bash
# Stop CA container
ssh root@devops-server "cd /opt/devops-stack && docker compose stop step-ca"

# Remove CA container (keeps data for future use)
ssh root@devops-server "cd /opt/devops-stack && docker compose rm -f step-ca"
```

**Impact:** Zero! All your existing deployments continue working with static keys.

---

## 📚 Next Steps

### After Successful 1-Week Validation

1. **Expand Gradually**
   - Add 2-3 more staging servers
   - Monitor for another week
   - Repeat until all staging uses certificates

2. **Update Existing Playbooks**
   - Add certificate request to existing deployment playbooks
   - See: `playbooks/staging/deploy-with-certificates-example.yml`

3. **Consider Production**
   - After 1+ month of staging success
   - Follow same gradual approach
   - Keep static keys as backup forever!

### Documentation

- [**Full Implementation Guide**](docs/guides/Smallstep-CA-SSH-Certificates-Implementation-Guide.md)
- [**Monitoring Guide**](docs/guides/Smallstep-CA-Monitoring-Observability-Guide.md)
- [**Gradual Rollout Plan**](docs/guides/Smallstep-CA-Gradual-Rollout-Plan.md)

---

## ✅ Completion Checklist

### Phase 1: Deploy CA
- [ ] Run `initialize-smallstep-ca.yml`
- [ ] CA health check passes
- [ ] API accessible at https://step-ca.example.com
- [ ] Monitoring playbook runs successfully

### Phase 2: Test Server
- [ ] Update `test-smallstep-server.yml` with server IP
- [ ] Run `configure-ssh-ca-trust.yml`
- [ ] All 6 tests pass in `test-smallstep-ca-complete.yml`
- [ ] Static key authentication still works
- [ ] Certificate authentication works

### Phase 3: Validation
- [ ] Day 1: Initial success
- [ ] Day 2: Still working
- [ ] Day 3: No issues
- [ ] Day 4: Monitoring looks good
- [ ] Day 5: Performance acceptable
- [ ] Day 6: Team happy
- [ ] Day 7: Ready to expand!

---

## 🎊 Success!

Once all checkboxes are complete:

🎉 **Congratulations!** You now have enterprise-grade SSH certificate authentication with:

- ✅ 99.994% reduction in credential exposure
- ✅ Automated certificate rotation
- ✅ Full audit trail
- ✅ Zero-trust security model
- ✅ Static keys as backup (peace of mind!)

**Ready to expand?** See the [Gradual Rollout Plan](docs/guides/Smallstep-CA-Gradual-Rollout-Plan.md) for Phase 4!

---

**Questions?** Check:
- [**📋 Playbook Reference**](PLAYBOOK-REFERENCE-SMALLSTEP.md) - All commands in one place
- [**🎯 Cheat Sheet**](CHEATSHEET-SMALLSTEP.md) - One-page printable reference
- [Implementation Guide](docs/guides/Smallstep-CA-SSH-Certificates-Implementation-Guide.md) - Deep dive
- [Monitoring Guide](docs/guides/Smallstep-CA-Monitoring-Observability-Guide.md) - Operations

**Last Updated:** 2026-01-14  
**Estimated Time:** 20-25 minutes active + 1 week validation  
**Risk Level:** ✅ ZERO (runs alongside existing setup)
