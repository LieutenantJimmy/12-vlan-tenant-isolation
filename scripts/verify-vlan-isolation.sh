#!/usr/bin/env bash
#
# verify-vlan-isolation.sh — confirm VLAN inter-zone firewall is doing its job.
# Run from inside a tenant LXC (or any host in a VLAN you want to test).
#
# Configurable:
#   MGMT_HOST  — a host in VLAN 4 expected to be unreachable (default: 192.0.2.30)
#   MGMT_PORT  — port to test (default: 8006 = Proxmox UI)

set -uo pipefail

MGMT_HOST="${MGMT_HOST:-192.0.2.30}"
MGMT_PORT="${MGMT_PORT:-8006}"

PASS=0
FAIL=0
pass() { printf '\033[1;32m[PASS]\033[0m %s\n' "$*"; PASS=$((PASS+1)); }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*"; FAIL=$((FAIL+1)); }

# Determine our local VLAN by IP
my_ip="$(hostname -I | awk '{print $1}')"
my_vlan=""
case "$my_ip" in
  192.0.2.*) my_vlan="4 (management)" ;;
  203.0.113.*) my_vlan="3 (VPN clients)" ;;
  198.51.100.*) my_vlan="6 (public-infra)" ;;
  *) my_vlan="unknown ($my_ip)" ;;
esac

echo "Running from VLAN $my_vlan ($my_ip)"
echo ""

# If we're on VLAN 6 or 3, we should NOT reach VLAN 4 mgmt
if [[ "$my_ip" == 198.51.100.* ]] || [[ "$my_ip" == 203.0.113.* ]]; then
  if nc -z -w 3 "$MGMT_HOST" "$MGMT_PORT" >/dev/null 2>&1; then
    fail "Reached $MGMT_HOST:$MGMT_PORT from $my_vlan — ISOLATION BROKEN"
  else
    pass "Cannot reach $MGMT_HOST:$MGMT_PORT from $my_vlan (correct — firewall is blocking)"
  fi
fi

# If we're on VLAN 4, we SHOULD reach the others
if [[ "$my_ip" == 192.0.2.* ]]; then
  for tenant in 203.0.113.1 198.51.100.1; do
    if nc -z -w 3 "$tenant" 22 >/dev/null 2>&1 || ping -c 1 -W 2 "$tenant" >/dev/null 2>&1; then
      pass "Mgmt VLAN reaches $tenant (admin direction works)"
    else
      fail "Mgmt VLAN cannot reach $tenant (check UCG firewall allow rules)"
    fi
  done
fi

# Internet always allowed
if curl -fsS -m 5 -o /dev/null https://1.1.1.1; then
  pass "Internet reachable"
else
  fail "Internet unreachable (your VLAN's outbound rules?)"
fi

echo "------------------------"
echo "PASS: $PASS  FAIL: $FAIL"
if [ "$FAIL" -eq 0 ]; then exit 0; else exit 1; fi
