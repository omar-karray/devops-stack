#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════════
# Smallstep CA - Quick Monitoring Dashboard
# ═══════════════════════════════════════════════════════════════════════════════
#
# Purpose: Display real-time monitoring dashboard for Smallstep CA
#
# Usage:
#   ./scripts/monitor-step-ca.sh                # Single run
#   watch -n 30 ./scripts/monitor-step-ca.sh    # Continuous (refresh every 30s)
#
# ═══════════════════════════════════════════════════════════════════════════════

set -euo pipefail

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║         SMALLSTEP CA - LIVE MONITORING DASHBOARD               ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# ═══════════════════════════════════════════════════════════════
# CHECK 1: CA Health
# ═══════════════════════════════════════════════════════════════
echo -e "${BLUE}🏥 HEALTH STATUS${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

HEALTH_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:9000/health 2>/dev/null || echo "ERROR")
if [ "$HEALTH_STATUS" = "200" ]; then
  echo -e "API Health: ${GREEN}✅ OK${NC} (HTTP $HEALTH_STATUS)"
else
  echo -e "API Health: ${RED}❌ FAIL${NC} (HTTP $HEALTH_STATUS)"
fi

# ═══════════════════════════════════════════════════════════════
# CHECK 2: Container Status
# ═══════════════════════════════════════════════════════════════
CONTAINER_STATUS=$(docker inspect step-ca --format='{{.State.Status}}' 2>/dev/null || echo "NOT RUNNING")
CONTAINER_HEALTH=$(docker inspect step-ca --format='{{.State.Health.Status}}' 2>/dev/null || echo "no healthcheck")

if [ "$CONTAINER_STATUS" = "running" ]; then
  echo -e "Container: ${GREEN}✅ $CONTAINER_STATUS${NC} ($CONTAINER_HEALTH)"
else
  echo -e "Container: ${RED}❌ $CONTAINER_STATUS${NC}"
fi

# ═══════════════════════════════════════════════════════════════
# CHECK 3: Uptime
# ═══════════════════════════════════════════════════════════════
STARTED_AT=$(docker inspect step-ca --format='{{.State.StartedAt}}' 2>/dev/null || echo "Unknown")
echo "Started: $STARTED_AT"
echo ""

# ═══════════════════════════════════════════════════════════════
# CHECK 4: Resource Usage
# ═══════════════════════════════════════════════════════════════
echo -e "${BLUE}💾 RESOURCE USAGE${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
docker stats step-ca --no-stream --format "CPU: {{.CPUPerc}} | Memory: {{.MemUsage}}" 2>/dev/null || echo "Unable to get stats"
echo ""

# ═══════════════════════════════════════════════════════════════
# CHECK 5: Certificate Statistics
# ═══════════════════════════════════════════════════════════════
echo -e "${BLUE}📊 CERTIFICATE STATISTICS${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

CERT_1H=$(docker logs --since 1h step-ca 2>&1 | grep -c "certificate signed" 2>/dev/null || echo "0")
CERT_24H=$(docker logs --since 24h step-ca 2>&1 | grep -c "certificate signed" 2>/dev/null || echo "0")
ERROR_1H=$(docker logs --since 1h step-ca 2>&1 | grep -c '"level":"error"' 2>/dev/null || echo "0")
ERROR_24H=$(docker logs --since 24h step-ca 2>&1 | grep -c '"level":"error"' 2>/dev/null || echo "0")

echo "Last 1 hour:  $CERT_1H certificates | $ERROR_1H errors"
echo "Last 24 hours: $CERT_24H certificates | $ERROR_24H errors"
echo ""

# ═══════════════════════════════════════════════════════════════
# CHECK 6: Recent Activity
# ═══════════════════════════════════════════════════════════════
echo -e "${BLUE}📋 RECENT CERTIFICATE ISSUANCE (Last 5)${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

RECENT_CERTS=$(docker logs --tail 100 step-ca 2>&1 | grep "certificate signed" | tail -5 2>/dev/null)
if [ -z "$RECENT_CERTS" ]; then
  echo "No recent certificate activity"
else
  echo "$RECENT_CERTS" | while IFS= read -r line; do
    # Try to parse JSON, fallback to raw output
    if echo "$line" | jq -e . >/dev/null 2>&1; then
      TIMESTAMP=$(echo "$line" | jq -r '.timestamp // "N/A"')
      SUBJECT=$(echo "$line" | jq -r '.subject // "N/A"')
      TTL=$(echo "$line" | jq -r '.ttl_seconds // "N/A"')
      echo "[$TIMESTAMP] $SUBJECT (TTL: ${TTL}s)"
    else
      # Fallback: just show raw line
      echo "$line"
    fi
  done
fi
echo ""

# ═══════════════════════════════════════════════════════════════
# CHECK 7: Performance
# ═══════════════════════════════════════════════════════════════
echo -e "${BLUE}⏱️  PERFORMANCE${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

RESPONSE_TIME=$(curl -o /dev/null -s -w '%{time_total}' http://localhost:9000/health 2>/dev/null || echo "ERROR")
if [ "$RESPONSE_TIME" != "ERROR" ]; then
  echo "API Response Time: ${RESPONSE_TIME}s"
  
  # Performance rating
  if (( $(echo "$RESPONSE_TIME < 0.5" | bc -l) )); then
    echo -e "Performance: ${GREEN}✅ EXCELLENT${NC} (< 0.5s)"
  elif (( $(echo "$RESPONSE_TIME < 1.0" | bc -l) )); then
    echo -e "Performance: ${GREEN}✅ GOOD${NC} (< 1.0s)"
  elif (( $(echo "$RESPONSE_TIME < 2.0" | bc -l) )); then
    echo -e "Performance: ${YELLOW}⚠️  ACCEPTABLE${NC} (< 2.0s)"
  else
    echo -e "Performance: ${RED}❌ SLOW${NC} (> 2.0s)"
  fi
else
  echo -e "API Response Time: ${RED}ERROR${NC}"
fi
echo ""

# ═══════════════════════════════════════════════════════════════
# SUMMARY & ALERTS
# ═══════════════════════════════════════════════════════════════
echo "═══════════════════════════════════════════════════════════════"
echo -e "${BLUE}📋 SUMMARY & ALERTS${NC}"
echo "═══════════════════════════════════════════════════════════════"

# Overall health
if [ "$HEALTH_STATUS" = "200" ] && [ "$CONTAINER_STATUS" = "running" ]; then
  echo -e "${GREEN}✅ Overall Status: HEALTHY${NC}"
else
  echo -e "${RED}❌ Overall Status: UNHEALTHY - REQUIRES ATTENTION${NC}"
fi

# Alerts
if [ "$ERROR_24H" -gt 10 ]; then
  echo -e "${YELLOW}⚠️  High error rate: $ERROR_24H errors in last 24h${NC}"
fi

if [ "$CERT_24H" -eq 0 ]; then
  echo -e "${YELLOW}⚠️  No certificates issued in last 24h${NC}"
fi

if [ "$RESPONSE_TIME" != "ERROR" ] && (( $(echo "$RESPONSE_TIME > 2.0" | bc -l) )); then
  echo -e "${YELLOW}⚠️  Slow API response time: ${RESPONSE_TIME}s${NC}"
fi

echo ""
echo "Generated: $(date '+%Y-%m-%d %H:%M:%S')"
echo "═══════════════════════════════════════════════════════════════"
