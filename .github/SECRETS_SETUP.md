# GitHub Secrets Setup Guide

> **Step-by-step guide to configure GitHub Actions secrets for automated DevOps deployment**

---

## 🎯 What You'll Configure

GitHub Actions needs these secrets to deploy infrastructure to your DevOps server:

| Secret Name | Purpose | Example Value |
|-------------|---------|---------------|
| `VPN_SETUP_KEY` | WireGuard VPN setup key for mesh access | `A1B2C3D4-E5F6-7890-ABCD-EF1234567890` |
| `VPN_MANAGEMENT_URL` | WireGuard management URL (optional) | `https://vpn.example.com:33073` |
| `DEVOPS_SERVER_SSH_KEY` | SSH private key for server access | `-----BEGIN OPENSSH PRIVATE KEY-----...` |
| `DEVOPS_SERVER_IP` | DevOps server IP address | `10.0.0.1` |
| `DEVOPS_SERVER_USER` | SSH username (optional) | `root` (default) |

---

## 📍 Step 1: Navigate to Secrets Page

### **Option A: Direct Link**

```
https://github.com/your-org/devops-stack/settings/secrets/actions
```

### **Option B: Manual Navigation**

1. Go to: **https://github.com/your-org/devops-stack**

2. Click the **"Settings"** tab (top navigation bar)

   ```
   ┌──────────────────────────────────────────────────────┐
   │  your-org / devops-stack                      │
   │                                                      │
   │  [Code] [Issues] [Pull requests] [Actions] [Settings]│
   │                                          ↑            │
   │                                    Click here        │
   └──────────────────────────────────────────────────────┘
   ```

3. In the **left sidebar**, scroll down to **"Secrets and variables"**

4. Click **"Actions"**

   ```
   Left Sidebar:
   ┌────────────────────┐
   │ General            │
   │ Access             │
   │ Branches           │
   │ ...                │
   │ Secrets and        │
   │ variables ►        │ ← Click here
   │   - Actions ────   │ ← Then click this
   │   - Codespaces     │
   │   - Dependabot     │
   └────────────────────┘
   ```

You should now see:

```
┌──────────────────────────────────────────────────────────┐
│  Actions secrets and variables                           │
│  ┌────────────────────────────────────────────────────┐  │
│  │ [Secrets]  Variables                               │  │
│  │                                                    │  │
│  │ [New repository secret] ← Click this button        │  │
│  │                                                    │  │
│  │ Repository secrets                                 │  │
│  │ (Empty or existing secrets listed here)           │  │
│  └────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────┘
```

---

## 🌐 Step 2: Add WireGuard Setup Key

### **2.1: Click "New repository secret"**

### **2.2: Fill in the form**

**Name**: 
```
VPN_SETUP_KEY
```

**Secret**: 
```
A1B2C3D4-E5F6-7890-ABCD-EF1234567890
```

> **📍 Where to Get This:**
> - Login to: https://vpn.example.com
> - Go to **Setup Keys** section
> - Create a new key named: `github-actions-devops` (or use existing)
> - Copy the key value

### **2.3: Click "Add secret"**

You should see:

```
✅ Secret VPN_SETUP_KEY was created
```

---

## 🌐 Step 3: Add WireGuard Management URL (Optional)

### **3.1: Click "New repository secret" again**

### **3.2: Fill in the form**

**Name**: 
```
VPN_MANAGEMENT_URL
```

**Secret**: 
```
https://vpn.example.com:33073
```

> **📍 Note:**
> - This is optional - defaults to `https://vpn.example.com:33073`
> - Only add this if your WireGuard instance URL is different

### **3.3: Click "Add secret"**

You should see:

```
✅ Secret VPN_MANAGEMENT_URL was created
```

---

## 🔐 Step 4: Add SSH Key Secret

### **4.1: Click "New repository secret" again**

### **4.2: Fill in the form**

**Name**: 
```
DEVOPS_SERVER_SSH_KEY
```

**Secret**: 
```
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
QyNTUxOQAAACBOYXRoYW5pZWwgS2FycmF5IDxuYXRoYW5pZWwua2FycmF5QGdtYWlsLmNv
bT4AAAAgOPH6vZYwH2r3P6vYwH2r3P6vYwH2r3P6vYwH2r3P6vY=
-----END OPENSSH PRIVATE KEY-----
```

> **⚠️ Important Notes:**
> - Paste the **ENTIRE key** including `-----BEGIN` and `-----END` lines
> - No extra spaces before or after
> - Do NOT modify the key content
> - This is the **private key** (NOT the `.pub` file)

### **4.3: Get Your SSH Key**

**Option A: From Your Local Mac**
```bash
# If you have it stored locally:
cat ~/.ssh/devops_to_staging_ed25519
```

**Option B: From Bitwarden**
```bash
# Login to: bitbit.example.com
# Search for: "DevOps to Staging SSH Key"
# Copy the private key content
```

**Option C: From Server (if needed)**
```bash
# SSH to DevOps server first
ssh root@10.0.0.1

# View the key
cat ~/.ssh/devops_to_staging_ed25519
```

### **4.4: Click "Add secret"**

You should see:

```
✅ Secret DEVOPS_SERVER_SSH_KEY was created
```

---

## 🌐 Step 5: Add Server IP Secret

### **5.1: Click "New repository secret" again**

### **5.2: Fill in the form**

**Name**: 
```
DEVOPS_SERVER_IP
```

**Secret**: 
```
10.0.0.1
```

### **3.3: Click "Add secret"**

---

## 👤 Step 6: Add Server User (Optional)

> **Note**: This is optional. If not set, defaults to `root`.

### **4.1: Click "New repository secret" again**

### **4.2: Fill in the form**

**Name**: 
```
DEVOPS_SERVER_USER
```

**Secret**: 
```
root
```

### **4.3: Click "Add secret"**

---

## ✅ Step 7: Verify Configuration

After adding all secrets, you should see:

```
┌──────────────────────────────────────────────────────────┐
│  Repository secrets                                      │
│  ┌────────────────────────────┬─────────┬────────────┐  │
│  │ Name                       │ Updated │ Actions    │  │
│  ├────────────────────────────┼─────────┼────────────┤  │
│  │ DEVOPS_SERVER_SSH_KEY      │ Just now│ [Update]   │  │
│  │ DEVOPS_SERVER_IP           │ Just now│ [Update]   │  │
│  │ DEVOPS_SERVER_USER         │ Just now│ [Update]   │  │
│  └────────────────────────────┴─────────┴────────────┘  │
└──────────────────────────────────────────────────────────┘
```

---

## 🧪 Step 8: Test the Workflow

### **6.1: Manual Test (Recommended)**

1. Go to: **https://github.com/your-org/devops-stack/actions**

2. Click **"Deploy DevOps Infrastructure"** workflow

3. Click **"Run workflow"** button (right side)

4. Select branch: **`production`**

5. Click **"Run workflow"**

6. Watch the deployment progress in real-time

### **6.2: Automatic Test**

Make a small change to test auto-deployment:

```bash
cd devops-stack/

# Make a harmless change (update a comment)
echo "# Test deployment $(date)" >> docker/devops-server/README.md

git add docker/devops-server/README.md
git commit -m "Test GitHub Actions deployment"
git push origin production
```

**Then watch:**
- Go to: https://github.com/your-org/devops-stack/actions
- You should see a new workflow run start automatically
- It should complete successfully in ~2-3 minutes

---

## 🚨 Troubleshooting

### **Problem: Workflow fails with "Permission denied (publickey)"**

**Causes:**
1. ❌ SSH key not pasted correctly
2. ❌ Missing BEGIN/END lines
3. ❌ Wrong key (public instead of private)
4. ❌ Extra spaces or line breaks

**Solution:**
1. Re-copy the **private key** (the one WITHOUT `.pub` extension)
2. Ensure BEGIN/END lines are included
3. Delete and re-add the `DEVOPS_SERVER_SSH_KEY` secret

---

### **Problem: "Could not resolve hostname"**

**Cause:**
❌ Wrong IP address in `DEVOPS_SERVER_IP`

**Solution:**
1. Verify IP: `10.0.0.1`
2. Update the secret if wrong

---

### **Problem: Workflow doesn't trigger automatically**

**Causes:**
1. ❌ Changes not in monitored paths (`docker/`, `scripts/`, `playbooks/devops-server/`)
2. ❌ Not pushing to `production` branch

**Solution:**
1. Check which files you changed
2. Ensure you're on `production` branch: `git branch`
3. Manually trigger workflow to test

---

### **Problem: Can't find "Settings" tab**

**Cause:**
❌ Insufficient permissions

**Solution:**
1. You need **Admin** or **Write** access to the repository
2. Ask @Maxime Gratens to grant access
3. Or use a repository owner's account

---

## 🔒 Security Best Practices

### **✅ DO:**
- Store SSH keys in GitHub Secrets (encrypted)
- Use read-only keys when possible
- Rotate keys periodically
- Monitor workflow run logs

### **❌ DON'T:**
- Never commit SSH keys to git
- Never share secret values in Slack/email
- Never use production keys in development
- Never skip validation steps

---

## 📋 Quick Reference

### **Secrets URLs**

| Action | URL |
|--------|-----|
| View/Add Secrets | https://github.com/your-org/devops-stack/settings/secrets/actions |
| View Workflows | https://github.com/your-org/devops-stack/actions |
| Workflow File | `.github/workflows/deploy-devops-infrastructure.yml` |

### **Required Secrets Checklist**

- [ ] `DEVOPS_SERVER_SSH_KEY` - Private SSH key
- [ ] `DEVOPS_SERVER_IP` - `10.0.0.1`
- [ ] `DEVOPS_SERVER_USER` - `root` (optional, defaults to `root`)

### **Secret Format Examples**

```
Name: DEVOPS_SERVER_SSH_KEY
Value: -----BEGIN OPENSSH PRIVATE KEY-----
       b3BlbnNzaC1rZXktdjEAAAA...
       -----END OPENSSH PRIVATE KEY-----

Name: DEVOPS_SERVER_IP
Value: 10.0.0.1

Name: DEVOPS_SERVER_USER
Value: root
```

---

## 🎉 Next Steps

After secrets are configured:

1. ✅ **Test deployment** (manual workflow run)
2. ✅ **Monitor first run** (check logs)
3. ✅ **Verify services** (SSH to server and check `docker compose ps`)
4. ✅ **Make a real change** (update docker-compose.prod.yml)
5. ✅ **Watch auto-deployment** (should trigger on push)

---

## 🆘 Need Help?

If you encounter issues:

1. Check workflow logs in Actions tab
2. Verify secrets are correctly set
3. Test SSH connection manually:
   ```bash
   ssh -i ~/.ssh/devops_to_staging_ed25519 root@10.0.0.1
   ```
4. Ask in DevOps channel

---

**Setup Time**: ~5 minutes  
**Next**: [GitHub Actions README](.github/README.md)
