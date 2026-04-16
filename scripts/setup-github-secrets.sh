#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════
# Setup GitHub Secrets for DevOps Infrastructure
# ═══════════════════════════════════════════════════════════════════════════
#
# 🎯 Purpose: Helper script to generate and add all required secrets to GitHub
#
# Usage:
#   ./scripts/setup-github-secrets.sh
#
# Prerequisites:
#   - GitHub CLI installed: brew install gh
#   - Authenticated: gh auth login
#   - Have values ready from Bitwarden (if updating existing secrets)
#
# ═══════════════════════════════════════════════════════════════════════════

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║                                                                ║${NC}"
echo -e "${BLUE}║   🔐 DEVOPS GITHUB SECRETS SETUP                              ║${NC}"
echo -e "${BLUE}║                                                                ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Check if gh CLI is installed
if ! command -v gh &> /dev/null; then
    echo -e "${RED}❌ GitHub CLI (gh) is not installed!${NC}"
    echo ""
    echo "Install it with:"
    echo "  macOS: brew install gh"
    echo "  Linux: https://github.com/cli/cli#installation"
    exit 1
fi

# Check if authenticated
if ! gh auth status &> /dev/null; then
    echo -e "${RED}❌ Not authenticated with GitHub!${NC}"
    echo ""
    echo "Authenticate with:"
    echo "  gh auth login"
    exit 1
fi

echo -e "${GREEN}✅ GitHub CLI is installed and authenticated${NC}"
echo ""

# ═══════════════════════════════════════════════════════════════════════════
# Helper Functions
# ═══════════════════════════════════════════════════════════════════════════

generate_password() {
    openssl rand -base64 32 | tr -d '/+='
}

generate_encryption_key() {
    openssl rand -hex 16
}

add_secret() {
    local name=$1
    local value=$2
    local description=$3
    
    if [ -z "$value" ]; then
        echo -e "${YELLOW}⚠️  $name is empty, skipping...${NC}"
        return
    fi
    
    echo -e "${BLUE}📝 Adding secret: $name${NC}"
    echo "$value" | gh secret set "$name"
    echo -e "${GREEN}✅ $name added${NC}"
    echo ""
}

prompt_secret() {
    local name=$1
    local description=$2
    local generate_option=$3
    local value=""
    
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}$name${NC}"
    echo -e "${description}"
    
    if [ "$generate_option" = "generate" ]; then
        echo ""
        read -r -p "Press Enter to generate, or paste existing value: " value
        if [ -z "$value" ]; then
            value=$(generate_password)
            echo -e "${GREEN}✅ Generated: $value${NC}"
            echo -e "${YELLOW}⚠️  Save this to Bitwarden now!${NC}"
        fi
    elif [ "$generate_option" = "encryption" ]; then
        echo ""
        read -r -p "Press Enter to generate, or paste existing value: " value
        if [ -z "$value" ]; then
            value=$(generate_encryption_key)
            echo -e "${GREEN}✅ Generated: $value${NC}"
            echo -e "${RED}⚠️  CRITICAL: Save this to Bitwarden now! Never change this after deployment!${NC}"
        fi
    else
        echo ""
        read -r -p "Enter value: " value
    fi
    
    echo "$value"
}

# ═══════════════════════════════════════════════════════════════════════════
# Check Existing Secrets
# ═══════════════════════════════════════════════════════════════════════════

echo -e "${BLUE}🔍 Checking existing secrets...${NC}"
echo ""

EXISTING_SECRETS=$(gh secret list --json name --jq '.[].name')

echo -e "${GREEN}Existing secrets:${NC}"
if [ -z "$EXISTING_SECRETS" ]; then
    echo "  (none)"
else
    echo "$EXISTING_SECRETS" | while read -r secret; do
        echo "  • $secret"
    done
fi
echo ""

read -r -p "Do you want to update/add secrets? (y/N): " confirm
if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
    echo -e "${YELLOW}Aborted.${NC}"
    exit 0
fi

echo ""

# ═══════════════════════════════════════════════════════════════════════════
# Core Application Secrets (Required)
# ═══════════════════════════════════════════════════════════════════════════

echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║   CORE APPLICATION SECRETS (Required)                         ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

POSTGRES_PASSWORD=$(prompt_secret \
    "DEVOPS_POSTGRES_PASSWORD" \
    "PostgreSQL database password for Infisical" \
    "generate")

REDIS_PASSWORD=$(prompt_secret \
    "DEVOPS_REDIS_PASSWORD" \
    "Redis cache password for Infisical" \
    "generate")

INFISICAL_KEY=$(prompt_secret \
    "DEVOPS_INFISICAL_ENCRYPTION_KEY" \
    "Infisical master encryption key\n⚠️  NEVER change this after initial setup!" \
    "encryption")

SEMAPHORE_DB_PASSWORD=$(prompt_secret \
    "DEVOPS_SEMAPHORE_DB_PASSWORD" \
    "Semaphore PostgreSQL database password" \
    "generate")

SEMAPHORE_ADMIN_EMAIL=$(prompt_secret \
    "DEVOPS_SEMAPHORE_ADMIN_EMAIL" \
    "Semaphore admin email address" \
    "")

SEMAPHORE_ADMIN_PASSWORD=$(prompt_secret \
    "DEVOPS_SEMAPHORE_ADMIN_PASSWORD" \
    "Semaphore admin password" \
    "generate")

# ═══════════════════════════════════════════════════════════════════════════
# Machine Identity Secrets (Optional - add after Infisical setup)
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║   MACHINE IDENTITY SECRETS (Optional)                         ║${NC}"
echo -e "${BLUE}║   Add these after creating Machine Identity in Infisical UI  ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

read -r -p "Have you created Machine Identity in Infisical yet? (y/N): " has_machine_identity

if [ "$has_machine_identity" = "y" ] || [ "$has_machine_identity" = "Y" ]; then
    INFISICAL_CLIENT_ID=$(prompt_secret \
        "DEVOPS_INFISICAL_CLIENT_ID" \
        "Infisical Machine Identity Client ID\n(from Infisical UI → Organization Settings → Machine Identities)" \
        "")

    INFISICAL_CLIENT_SECRET=$(prompt_secret \
        "DEVOPS_INFISICAL_CLIENT_SECRET" \
        "Infisical Machine Identity Client Secret" \
        "")

    INFISICAL_ORG_ID=$(prompt_secret \
        "DEVOPS_INFISICAL_ORG_ID" \
        "Infisical Organization ID" \
        "")
else
    echo -e "${YELLOW}ℹ️  Skipping machine identity secrets. Add them later after Infisical setup.${NC}"
    INFISICAL_CLIENT_ID=""
    INFISICAL_CLIENT_SECRET=""
    INFISICAL_ORG_ID=""
fi

# ═══════════════════════════════════════════════════════════════════════════
# Add All Secrets to GitHub
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║   ADDING SECRETS TO GITHUB                                    ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

add_secret "DEVOPS_POSTGRES_PASSWORD" "$POSTGRES_PASSWORD" "Infisical PostgreSQL password"
add_secret "DEVOPS_REDIS_PASSWORD" "$REDIS_PASSWORD" "Infisical Redis password"
add_secret "DEVOPS_INFISICAL_ENCRYPTION_KEY" "$INFISICAL_KEY" "Infisical encryption key"
add_secret "DEVOPS_SEMAPHORE_DB_PASSWORD" "$SEMAPHORE_DB_PASSWORD" "Semaphore DB password"
add_secret "DEVOPS_SEMAPHORE_ADMIN_EMAIL" "$SEMAPHORE_ADMIN_EMAIL" "Semaphore admin email"
add_secret "DEVOPS_SEMAPHORE_ADMIN_PASSWORD" "$SEMAPHORE_ADMIN_PASSWORD" "Semaphore admin password"

if [ -n "$INFISICAL_CLIENT_ID" ]; then
    add_secret "DEVOPS_INFISICAL_CLIENT_ID" "$INFISICAL_CLIENT_ID" "Infisical client ID"
    add_secret "DEVOPS_INFISICAL_CLIENT_SECRET" "$INFISICAL_CLIENT_SECRET" "Infisical client secret"
    add_secret "DEVOPS_INFISICAL_ORG_ID" "$INFISICAL_ORG_ID" "Infisical org ID"
fi

# ═══════════════════════════════════════════════════════════════════════════
# Summary
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║                                                                ║${NC}"
echo -e "${BLUE}║   🎉 SECRETS SETUP COMPLETE!                                  ║${NC}"
echo -e "${BLUE}║                                                                ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${GREEN}✅ All secrets have been added to GitHub${NC}"
echo ""

echo -e "${YELLOW}📝 IMPORTANT NEXT STEPS:${NC}"
echo "1. Save ALL generated passwords to Bitwarden immediately"
echo "2. Test deployment: gh workflow run deploy-devops-infrastructure.yml --ref production"
echo "3. After deployment, login to Infisical and create Machine Identity"
echo "4. If Machine Identity not added yet, run this script again to add those secrets"
echo ""

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
