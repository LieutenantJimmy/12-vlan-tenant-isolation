# 04 — Adding a new trust zone

> **Outcome** You know when to spin up a new VLAN vs put a workload in an existing one
> **Time** ~10 min reading
> **Prerequisites** [03 — Provision tenant](03-provision-tenant.md)

## When to create a new zone

Each new VLAN costs:
- One UCG network entry
- One set of inter-VLAN firewall rules
- One subnet to remember

Create a new zone when:
- The trust profile is materially different from existing zones (not just "kind of different")
- You'll have ≥ 3 workloads in it (1-2 doesn't justify the overhead)
- The existing closest zone's allow-list would need awkward exceptions to fit this workload

## When to reuse an existing zone

- Workload's trust profile matches an existing zone closely
- Only 1-2 workloads of this kind expected
- Workload doesn't introduce new firewall requirements

## Future zones to consider

- **VLAN 5 — IoT** for smart-home devices that should not see your management plane
- **VLAN 7 — Guest WiFi** for visitors' devices, internet-only access
- **VLAN 8 — Lab/scratch** for ephemeral experiments that shouldn't pollute mgmt

## Where to next

← [03](03-provision-tenant.md) → [05 — Validation](05-validation.md) ↑ [Index](README.md)
