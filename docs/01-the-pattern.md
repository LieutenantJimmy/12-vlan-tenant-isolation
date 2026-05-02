# 01 — The pattern

> **Outcome** You understand what VLAN tenant isolation is + when to use it
> **Time** ~15 min reading
> **Prerequisites** Basic Proxmox + UniFi/equivalent firewall knowledge

## What

Each trust zone gets its own VLAN. Workloads in different VLANs can't talk to each other except via explicit firewall rules at the gateway. **Layer-2 separation, not just routing separation.**

## Trust zones used here

| VLAN | Subnet | Purpose | Trust |
|---|---|---|---|
| 4 | `192.0.2.0/24` | Management + core services | Fully trusted |
| 3 | `203.0.113.0/24` | VPN clients land here | Authenticated, partial trust |
| 6 | `198.51.100.0/28` | Public-facing infra (Tor relays, agents, etc.) | Default-deny |

## When to use this pattern

- You're hosting **public-facing services** on the same hardware as your management plane (Tor relays, public agents)
- You're hosting **untrusted-by-default workloads** (AI agents talking to the open internet, anything you didn't write yourself)
- You want **VPN clients sandboxed** rather than landing in your management VLAN
- You're running **multiple admins / users** with different scopes

## When NOT to use it

- Single-user homelab with only services you wrote yourself
- All workloads need to talk to each other freely
- You don't have a VLAN-capable switch + firewall

## Where to next

← (first) → [02 — Network config](02-network-config.md) ↑ [Index](README.md)
