# 🚀 Smallstep CA - One-Page Cheat Sheet

> **Print this! Quick reference for all commands.**

---

## 📋 Playbook → Inventory → Command

| # | Playbook | What It Does | Inventory | Target |
|---|----------|--------------|-----------|--------|
| **1** | `initialize-smallstep-ca.yml` | Deploy CA to DevOps | `devops-servers.yml` | DevOps |
| **2** | `configure-ssh-ca-trust.yml` | Configure server to trust CA | `test-smallstep-server.yml` | Staging |
| **3** | `deploy-with-certificates-example.yml` | Test cert deployment | `test-smallstep-server.yml` | Staging |
| **4** | `test-smallstep-ca-complete.yml` | Run all tests | `test-smallstep-server.yml` | Both |
| **5** | `verify-step-ca-persistence.yml` | Check data is persisted | `devops-servers.yml` | DevOps |
| **6** | `monitor-smallstep-ca.yml` | Monitoring report | `devops-servers.yml` | DevOps |

---

## 🎯 Phase-by-Phase Commands

### **Phase 1: Deploy CA** (15 min)

```bash
ansible-playbook -i inventory/devops-servers.yml playbooks/local/initialize-smallstep-ca.yml
ansible-playbook -i inventory/devops-servers.yml playbooks/diagnostics/verify-step-ca-persistence.yml
```

### **Phase 2: Configure Test Server** (10 min)

```bash
# Update test server IP first: vim inventory/test-smallstep-server.yml
ansible-playbook -i inventory/test-smallstep-server.yml playbooks/staging/configure-ssh-ca-trust.yml
ansible-playbook -i inventory/test-smallstep-server.yml playbooks/diagnostics/test-smallstep-ca-complete.yml
```

### **Phase 3: Validate** (Daily for 1 week)

```bash
./scripts/monitor-step-ca.sh
# OR
ansible-playbook -i inventory/devops-servers.yml playbooks/diagnostics/monitor-smallstep-ca.yml
```

---

## 📍 Inventory Files

| File | Contains | Use For |
|------|----------|---------|
| `devops-servers.yml` | DevOps server | CA operations |
| `test-smallstep-server.yml` | Test server | Testing cert auth |
| `devops-staging-v3-hosts.yml` | All servers | Production rollout |

---

## 🔍 Quick Commands

```bash
# Check CA health
curl https://step-ca.example.com/health

# View CA logs
ssh root@devops-server "docker logs --tail 50 step-ca"

# Check CA status
ssh root@devops-server "docker ps | grep step-ca"

# Monitor dashboard
./scripts/monitor-step-ca.sh

# Restart CA
ssh root@devops-server "cd /opt/devops-stack && docker compose restart step-ca"
```

---

## 📊 Typical Workflow

```
1. Deploy CA (devops-servers.yml)
   ↓
2. Configure test server (test-smallstep-server.yml)
   ↓
3. Run tests (test-smallstep-server.yml)
   ↓
4. Monitor daily (devops-servers.yml)
   ↓
5. Expand to more servers (devops-staging-v3-hosts.yml)
```

---

## 🚨 Troubleshooting

```bash
# CA not responding
ansible-playbook -i inventory/devops-servers.yml playbooks/diagnostics/monitor-smallstep-ca.yml

# Certificate auth fails
ansible-playbook -i inventory/test-smallstep-server.yml playbooks/staging/configure-ssh-ca-trust.yml

# Check persistence
ansible-playbook -i inventory/devops-servers.yml playbooks/diagnostics/verify-step-ca-persistence.yml
```

---

## 📚 Documentation

- **Quick Start:** `QUICKSTART-SMALLSTEP.md`
- **Full Reference:** `PLAYBOOK-REFERENCE-SMALLSTEP.md`
- **Implementation:** `docs/guides/Smallstep-CA-SSH-Certificates-Implementation-Guide.md`
- **Monitoring:** `docs/guides/Smallstep-CA-Monitoring-Observability-Guide.md`

---

**Version:** 1.0 | **Last Updated:** 2026-01-14
