# VLAN tenant isolation pattern

> [!NOTE]
> **Status** Live · pattern in active use for VLAN 6 (public-good infra) + VLAN 3 (VPN)
> **Layer** Pattern
> **Public-ready** No · needs generalization pass before publishing
> **Target repo** `github.com/LieutenantJimmy/12-vlan-tenant-isolation`
> **Card text** *"How I sandbox individual workloads on Proxmox using VLANs instead of trusting the host firewall alone. Useful for public-facing infra, AI agents, and anything where you'd rather contain the blast radius than fully audit the contents."*

## Contents

- [At a glance](#at-a-glance)
- [The brief](#the-brief)
- [Architecture](#architecture)
- [Decisions journal](#decisions-journal)
- [Phases — current tenants](#phases--current-tenants)
- [What I learned](#what-i-learned)
- [Limitations + disclaimers](#limitations--disclaimers)
- [References](#references)

---

## At a glance

A VLAN-per-trust-zone pattern that lets me run "I don't fully trust this workload" infrastructure (Tor relays, public-facing services, AI agents talking to the open internet) on the same physical host as the trusted homelab core, without the workloads being able to reach the trusted services.

The pattern: **one VLAN per trust zone**, each VLAN is a small `/28` (14 usable hosts), each VLAN gets its own `vmbr0` tag in Proxmox, the UCG handles inter-VLAN firewalling. Workloads tagged into a VLAN can only see other workloads in the same VLAN by default; reaching VLAN 4 (management) requires explicit firewall rules.

Two VLANs in active use today: **VLAN 3** for VPN clients (anything coming in via [strongSwan VPN](https://github.com/LieutenantJimmy/04-strongswan-vpn-ad) lands here), **VLAN 6** for public-good infrastructure ([Tor bridge / relays / Snowflake / onion service](https://github.com/LieutenantJimmy/05-tor-bridge-relay) plus future public-facing AI agents).

---

## The brief

What the pattern has to deliver:

- **Blast radius containment.** A compromise of any tenant LXC stops at the VLAN boundary. Even root-on-the-tenant doesn't translate to "scan VLAN 4".
- **Per-tenant default-deny.** New tenants don't get to talk to anything until firewall rules explicitly permit it.
- **No per-CT firewall config drift.** the homelab host-host firewall convention is `firewall=0` on every CT — the gating happens at the UCG, not the LXC. Single source of truth, no per-CT misconfiguration.
- **Cheap to add a tenant.** Provisioning a new tenant LXC = add the VLAN tag + assign an IP from the tenant subnet + done. No firewall reconfiguration unless the tenant needs cross-VLAN access.

---

## Architecture

```mermaid
flowchart TB
    subgraph PHO["homelab-host · single physical host"]
        subgraph VMBR["vmbr0 · single bridge"]
            direction LR
            T4[VLAN 4 untagged<br/>192.0.2.0/24<br/>management + services]
            T3[VLAN 3 tagged<br/>203.0.113.0/24<br/>remote-access · VPN clients]
            T6[VLAN 6 tagged<br/>198.51.100.0/28<br/>public-good infra]
        end
    end

    subgraph UCG["UCG Cloud Gateway Fiber · firewall + routing"]
        FW4[VLAN 4<br/>fully trusted<br/>can talk to anything]
        FW3[VLAN 3<br/>VPN clients<br/>can reach explicit services in VLAN 4]
        FW6[VLAN 6<br/>untrusted-by-default<br/>can reach internet only]
    end

    T4 --- FW4
    T3 --- FW3
    T6 --- FW6

    classDef trust fill:#1e3a3f,stroke:#34d399,color:#d1fae5
    classDef partial fill:#3a3a1a,stroke:#facc15,color:#fef9c3
    classDef untrust fill:#3a1a1a,stroke:#f87171,color:#fecaca
    class T4,FW4 trust
    class T3,FW3 partial
    class T6,FW6 untrust
```

### Subnet plan

| VLAN | Subnet | Purpose | Trust |
|---|---|---|---|
| 4 | `192.0.2.0/24` | Management + core services | Fully trusted |
| 3 | `203.0.113.0/24` | VPN clients land here | Authenticated; partial trust |
| 6 | `198.51.100.0/28` | Public-good infra (Tor, agents) | Default-deny |

VLAN 6 deliberately uses a `/28` (14 hosts) instead of a `/24` because the tenant fleet is small and the explicit smaller subnet makes the "this is a contained zone" intent visible.

---

## Decisions journal

### Why VLANs, not separate subnets-on-same-broadcast

Two ways to separate workloads on a single physical bridge:

1. **VLANs.** Layer-2 segmentation — workloads in different VLANs can't see each other's broadcast traffic, can't ARP each other directly. Hard separation.
2. **Different subnets, same VLAN.** Workloads can still see each other's broadcast traffic and could potentially probe each other; the gateway is the only thing enforcing routing.

> [!IMPORTANT]
> **Picked VLANs.** Layer-2 separation is the security-meaningful one. Subnet-only separation is "different houses with no walls between them"; VLAN separation is actual walls.

### Why UCG firewall, not homelab-host iptables

The UCG (Ubiquiti Cloud Gateway Fiber) is the routing hop between every VLAN. Inter-VLAN traffic has to cross the UCG either way, so firewalling there means:

- Single source of truth for inter-VLAN rules
- No per-host firewall drift
- UCG dashboard shows connection logs
- Traffic that's blocked at the UCG never even enters the destination VLAN

homelab-host-host iptables would mean per-host config + drift risk + no central visibility. Doing the firewalling at the UCG is the right architectural seam.

### Why `firewall=0` on every CT

Per-CT Proxmox firewall is another layer. Skipped because:

- Adds a place where rules can drift between CTs
- The UCG is already gating inter-VLAN — per-CT firewall is redundant for that
- For intra-VLAN (CT-to-CT in the same VLAN), I want them to be able to talk freely (e.g. tor-relay-01 and tor-relay-02 should see each other)

Single rule everywhere: `firewall=0` on every tenant CT. The gating happens upstream, not on the host.

### Why `/28` for VLAN 6

`/28` = 14 usable hosts. The current public-good fleet has 6 LXCs ([project 05](https://github.com/LieutenantJimmy/05-tor-bridge-relay)) plus future agents — well within 14. The smaller subnet:

- Visibly bounds the tenant zone (a `/24` would suggest a larger fleet than I actually run)
- Makes accidental misconfiguration (e.g., assigning a tenant CT a VLAN 4 IP) less likely because the address space doesn't overlap
- Easier to firewall ("source `198.51.100.0/28`" is shorter than per-IP rules)

### Why VLAN 3 specifically for VPN

VPN clients are *authenticated* (they had to present valid credentials to dial in) but they're not *trusted* the way internal workloads are — they could be compromised endpoints, lost laptops, etc. VLAN 3 sits between fully-trusted (VLAN 4) and untrusted (VLAN 6) — explicit "you authenticated, you can reach the explicit subset of services we permit, but you don't get to wander VLAN 4 by default".

---

## Phases — current tenants

```mermaid
gantt
    title VLAN tenant isolation pattern adoption
    dateFormat YYYY-MM-DD
    axisFormat %b %d

    section Pattern definition
    VLAN architecture documented            :2026-04-26, 1d

    section VLAN 6 tenants
    Tor bridge CT 6003                      :2026-04-26, 2d
    Tor relay pair CT 6004 + 6005           :2026-04-28, 2d
    Snowflake CT 6006                       :2026-04-29, 1d
    Onion service CT 6009                   :2026-05-01, 1d
    Private agent runtime VM 6010           :2026-04-25, 1d

    section VLAN 3 tenants
    VPN clients (via strongSwan)            :active, 2026-04-20, 30d
```

VLAN 6 is the active growth area — every new public-facing or untrusted-but-useful workload lands here. A private agent runtime VM (kept off the public portfolio) lives here as VM 6010, sandboxed alongside the Tor stack so a compromise of the agent runtime doesn't expose the rest of the homelab.

---

## What I learned

**The hard part of segmentation is the discipline, not the config.** VLAN tagging in Proxmox is two clicks. The discipline of "every new untrusted workload goes on its own VLAN" is the pattern; the technology is just the enabler.

**Centralised firewalling beats distributed.** The "single source of truth at the UCG" pattern means I can audit inter-VLAN access in one place. Distributed iptables across N hosts is a constant drift risk.

**Naming the trust zones explicitly helps.** "VLAN 4 = trusted, VLAN 6 = untrusted-by-default" is a one-sentence trust model. New workloads get placed by answering "do I trust this?" instead of by ad-hoc IP assignment.

**Same-host with different VLANs is plenty of isolation for homelab.** I don't need physically separate hardware for the public-good infra; the VLAN boundary plus the UCG firewall is sufficient containment.

---

## Limitations + disclaimers

> [!WARNING]

| Choice | Trade-off |
|---|---|
| All VLANs share the same physical bridge (`vmbr0`) | A compromise of homelab-host's bridge driver could cross VLANs. Production = separate physical NICs |
| UCG is the single gating point | UCG outage = all inter-VLAN traffic stops. Acceptable for homelab |
| `/28` for VLAN 6 caps tenant count at 14 | Easy to renumber if needed, but worth knowing |
| `firewall=0` on every CT | Trades local defence-in-depth for centralised control. Right call here, might be wrong in other contexts |

---

## References

### Project cross-links

- [04 — strongSwan VPN](https://github.com/LieutenantJimmy/04-strongswan-vpn-ad) — VPN clients land in VLAN 3 per this pattern
- [05 — Tor bridge / relay](https://github.com/LieutenantJimmy/05-tor-bridge-relay) — six LXCs on VLAN 6
- [02 — the homelab host hypervisor](https://github.com/LieutenantJimmy/02-homelab-host) — single physical host hosting all the VLANs
- [03 — Internal DNS + reverse proxy](https://github.com/LieutenantJimmy/03-internal-dns-reverse-proxy) — NPM-DMZ lives on VLAN 6 per this pattern

### Source documents

Private working notes from the homelab build (the IPERKA dump) are kept off the public release.


### Upstream

- [Proxmox VE — Network Configuration](https://pve.proxmox.com/wiki/Network_Configuration#sysadmin_network_vlan)
- [Ubiquiti UniFi — VLAN setup](https://help.ui.com/hc/en-us/articles/219654087-Intro-to-Networking-Network-Segmentation)
