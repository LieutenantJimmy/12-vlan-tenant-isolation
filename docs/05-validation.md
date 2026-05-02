# 05 — Validation

> **Outcome** Isolation actually works as designed
> **Time** ~10 min · do once per change
> **Prerequisites** Whole pattern in place

```bash
sudo ./scripts/verify-vlan-isolation.sh
```

Manual:

```bash
# From a VLAN 6 host: should NOT reach VLAN 4 management services
nc -z -w 3 192.0.2.30 8006
# Expected: connection refused / timeout (UCG firewall blocks)

# From VLAN 4 (admin): SHOULD reach VLAN 6 hosts
nc -z -w 3 198.51.100.3 22
# Expected: success
```

## Where to next

← [04](04-new-trust-zone.md) → (last) ↑ [Index](README.md)
