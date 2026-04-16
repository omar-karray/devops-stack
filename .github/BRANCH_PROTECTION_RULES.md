# 🛡️ Branch Protection Rules for `devops-stack`

This document describes how to configure GitHub Branch Protection Rules for the `devops-stack` repository to ensure safe infrastructure changes.

---

## 🎯 Why Branch Protection?

**Infrastructure-as-Code (IaC) repositories** like `devops-stack` contain critical configuration that directly affects production systems. Branch protection ensures:

- ✅ **All changes are reviewed** before deployment
- ✅ **Quality checks pass** (YAML syntax, Ansible validation, etc.)
- ✅ **No accidental direct pushes** to production
- ✅ **Audit trail** of all infrastructure changes
- ✅ **Safer deployments** with peer review

---

## 📋 Recommended Rules for `production` Branch

### 🔧 How to Configure

1. **Go to Repository Settings:**
   ```
   https://github.com/your-org/devops-stack/settings/branches
   ```

2. **Click "Add branch protection rule"**

3. **Configure the following settings:**

---

### ✅ **Rule 1: Branch Name Pattern**

```
production
```

**What it does:** Applies protection rules to the `production` branch.

---

### ✅ **Rule 2: Require Pull Request Before Merging**

- [x] **Require a pull request before merging**
  - [x] **Require approvals**: `1` or `2` (depending on team size)
  - [x] **Dismiss stale pull request approvals when new commits are pushed**
  - [x] **Require review from Code Owners** (if you create a CODEOWNERS file)

**What it does:** 
- No direct pushes to `production`
- At least 1-2 reviewers must approve
- Re-approval needed if code changes after approval

---

### ✅ **Rule 3: Require Status Checks to Pass**

- [x] **Require status checks to pass before merging**
  - [x] **Require branches to be up to date before merging**
  - Required checks:
    - `✅ Validate YAML Files`
    - `🤖 Validate Ansible Playbooks`
    - `🐚 Validate Shell Scripts`
    - `📝 Validate Markdown`
    - `📚 Check Documentation`
    - `✅ All Checks Complete`

**What it does:** 
- All CI/CD quality checks must pass
- Branch must be up-to-date with `production`
- Prevents merging broken code

---

### ✅ **Rule 4: Additional Rules**

- [x] **Require conversation resolution before merging**
  - All PR comments must be resolved

- [ ] **Require signed commits** (optional, but recommended)
  - Ensures commits are cryptographically signed

- [x] **Include administrators**
  - Even admins must follow the rules (recommended for safety)

- [x] **Restrict who can push to matching branches**
  - Only allow specific users/teams (optional)

- [ ] **Allow force pushes** (keep disabled)
  - Prevents force-pushing to protected branch

- [ ] **Allow deletions** (keep disabled)
  - Prevents accidental branch deletion

---

## 🚀 Workflow After Protection is Enabled

### **Making Changes (Example Flow):**

1. **Create feature branch:**
   ```bash
   cd devops-stack
   git checkout production
   git pull
   git checkout -b PROJ-XXXX-your-feature-name
   ```

2. **Make changes & commit:**
   ```bash
   # Edit files
   git add -A
   git commit -m "[PROJ-XXXX] Your descriptive commit message"
   git push origin PROJ-XXXX-your-feature-name
   ```

3. **Create Pull Request:**
   ```
   https://github.com/your-org/devops-stack/compare/production...PROJ-XXXX-your-feature-name
   ```
   - Fill out PR template
   - Wait for CI/CD checks to pass
   - Request reviews

4. **Address Review Feedback:**
   - Make requested changes
   - Push new commits
   - Re-request review if needed

5. **Merge PR:**
   - Once approved and checks pass
   - Use "Squash and merge" (recommended)
   - Format: `[PROJ-XXXX] Description #PR_NUMBER`

6. **Deploy (if manual):**
   ```
   GitHub Actions → Deploy DevOps Infrastructure → Run workflow
   ```

---

## 🔓 Emergency Bypass (Use Sparingly!)

**If you need to bypass protection rules** (e.g., critical hotfix):

### Option 1: Temporarily Disable Protection
1. Go to branch protection settings
2. Uncheck rules temporarily
3. Make direct push
4. **RE-ENABLE immediately after**

### Option 2: Admin Override
- Admins can push directly even with rules enabled (if "Include administrators" is unchecked)

### Option 3: Bypass Rule Violations (GitHub Setting)
- In your repository settings, you can allow certain users to bypass required pull requests
- **Use this for emergencies only!**

---

## 📊 Benefits Summary

| Without Protection | With Protection |
|-------------------|----------------|
| ❌ Anyone can push directly | ✅ All changes via PR |
| ❌ No code review | ✅ Mandatory reviews |
| ❌ Syntax errors can merge | ✅ CI/CD validates first |
| ❌ No audit trail | ✅ Full PR history |
| ❌ Risky deployments | ✅ Safe, reviewed deployments |

---

## 🎯 Recommended Team Workflow

### **For Small Teams (1-3 people):**
- **Require 1 approval**
- Self-review allowed (if needed)
- All CI/CD checks required

### **For Larger Teams (4+ people):**
- **Require 2 approvals**
- No self-approvals
- Code owners review specific areas
- All CI/CD checks required

---

## 📝 Creating CODEOWNERS File (Optional)

Create `.github/CODEOWNERS` to assign automatic reviewers:

```
# DevOps Infrastructure Code Owners

# Default owners for all files
* @your-github-username @team-lead

# Docker Compose files
/docker/ @infrastructure-team

# Ansible playbooks
/playbooks/ @automation-team @infrastructure-team

# GitHub Actions workflows
/.github/workflows/ @devops-lead

# Documentation
/docs/ @documentation-team
```

**Benefits:**
- Auto-assigns reviewers based on files changed
- Ensures right people review right changes
- Can be required for approval

---

## ✅ Checklist for Setting Up Protection

- [ ] Navigate to repository settings
- [ ] Create branch protection rule for `production`
- [ ] Enable "Require pull request before merging"
- [ ] Set required approvals (1-2)
- [ ] Enable "Require status checks to pass"
- [ ] Add all CI/CD checks as required
- [ ] Enable "Require conversation resolution"
- [ ] Enable "Include administrators" (recommended)
- [ ] Disable "Allow force pushes"
- [ ] Disable "Allow deletions"
- [ ] Test by creating a test PR
- [ ] Document workflow in team docs

---

## 🔗 Useful Links

- **GitHub Branch Protection Docs:** https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches
- **GitHub Actions Status Checks:** https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/about-status-checks
- **CODEOWNERS File:** https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners

---

**🛡️ Branch protection is your safety net for infrastructure changes. Configure it once, benefit forever!**
