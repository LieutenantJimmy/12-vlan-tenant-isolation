# 03 — Provisioning a tenant LXC

> **Outcome** New tenant LXC sandboxed in the right VLAN, firewalled per the zone's policy
> **Time** ~5 min
> **Prerequisites** [02 — Network config](02-network-config.md)

## The recipe

```bash
pct create <CTID> local:vztmpl/alpine-3.22-default_<version>_amd64.tar.xz \
  --hostname <hostname> \
  --rootfs local-lvm:8 --cores 1 --memory 256 \
  --net0 name=eth0,bridge=vmbr0,tag=<VLAN>,ip=<IP>/<prefix>,gw=<gateway> \
  --features keyctl=1,nesting=0 \
  --unprivileged 1 --onboot 1 --start 1
```

The `tag=<VLAN>` is what places it in the trust zone. No additional firewall config needed on the LXC itself — the UCG handles inter-VLAN gating.

## Convention: `firewall=0` on every tenant CT

Don't run a per-CT iptables. Trust the UCG to gate inter-VLAN. Per-CT firewalls add operational drift across N tenants.

## Adding a new tenant: checklist

- [ ] Pick a VLAN matching the trust zone (4=mgmt, 3=VPN clients, 6=public infra)
- [ ] Pick an IP in that VLAN's subnet (avoid DHCP pool + reserved low addresses)
- [ ] Provision with the recipe above
- [ ] Verify the new tenant can reach what it needs + is blocked from what it shouldn't
- [ ] Document in your homelab inventory

## Where to next

← [02](02-network-config.md) → [04 — New trust zone](04-new-trust-zone.md) ↑ [Index](README.md)
