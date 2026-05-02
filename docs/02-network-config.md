# 02 — Switch + UCG VLAN config

> **Outcome** Proxmox host VLAN-aware bridge configured, UCG knows about the VLANs + has firewall rules between them
> **Time** ~30 min
> **Prerequisites** [01 — The pattern](01-the-pattern.md)

## VLAN-aware bridge on Proxmox

Edit `/etc/network/interfaces`:

```
auto vmbr0
iface vmbr0 inet static
    address 192.0.2.30/24
    gateway 192.0.2.1
    bridge-ports <your-NIC-name>
    bridge-stp off
    bridge-fd 0
    bridge-vlan-aware yes
    bridge-vids 2-4094
```

Apply: `ifreload -a` (or reboot to be safe).

Now any LXC/VM with `tag=N` on its `net0` lands in VLAN N.

## UCG VLAN setup

UniFi Network → Settings → Networks → Add:

| VLAN | Subnet | Gateway | DHCP |
|---|---|---|---|
| 3 | `203.0.113.0/24` | `203.0.113.1` | enabled, pool `.6` – `.254` |
| 6 | `198.51.100.0/28` | `198.51.100.1` | enabled, pool `.3` – `.14` |

Set **Network Purpose: VLAN-Only** for the new VLANs (UCG handles routing + firewall, no LAN-bridging).

## UCG firewall rules

Default-deny between VLANs is the safe baseline. Add explicit allow rules per direction:

| From | To | Port/Protocol | Allow? | Reason |
|---|---|---|---|---|
| VLAN 4 (mgmt) | VLAN 3 (VPN clients) | TCP 443, 22 | Allow | Admin can SSH/HTTPS into VPN clients |
| VLAN 4 → VLAN 6 (public infra) | TCP 22, 9090 | Allow | Admin SSH + Prometheus scrape |
| VLAN 3 (VPN clients) → VLAN 4 | TCP 443 only | Allow | VPN users can reach internal HTTPS services |
| VLAN 6 → VLAN 4 | (nothing) | **Deny** | Public infra has no business in management |
| Anything → Internet | (everything) | Allow | Outbound is fine for all VLANs |

UCG → Settings → Routing → Firewall → Add rule per direction.

## Validation

- [ ] `bridge vlan show dev vmbr0` on Proxmox lists VLAN 3 + 6
- [ ] LXC with `tag=6` gets DHCP from UCG's VLAN 6 pool
- [ ] From a VLAN 6 LXC: `ping 192.0.2.30` fails (or returns no reply within UCG firewall denying)
- [ ] From VLAN 4: `ping 198.51.100.3` succeeds (admin → public infra direction allowed)

## Where to next

← [01](01-the-pattern.md) → [03 — Provision tenant](03-provision-tenant.md) ↑ [Index](README.md)
