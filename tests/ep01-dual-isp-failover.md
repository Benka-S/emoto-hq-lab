# Episode 01 — Dual-ISP OPNsense Edge Verification (`OPNsense-EDGE`)

## Lab Scope
- **Node:** `OPNsense-EDGE` (OPNsense 26.7, 2 vCPU, 2048 MB RAM, 6× `virtio` NICs, Router Mode)
- **WAN1 (`vtnet0`):** `192.168.201.10/24` → Gateway `192.168.201.1` (`tap-wan1`, `dpinger` monitor `1.1.1.1`)
- **WAN2 (`vtnet1`):** `192.168.202.20/24` → Gateway `192.168.202.1` (`tap-wan2`, `dpinger` monitor `8.8.8.8`)
- **Core Transit (`vtnet2`):** `10.10.0.1/24` (OSPF Area 0, `default-information originate`)
- **DMZ (`vtnet3`):** `10.10.150.1/24` (OSPF passive, Dual-WAN symmetric `reply-to` dNAT)
- **OOB MGMT (`vtnet4`):** `10.10.250.1/24`

---

## Verified Mechanisms

| # | Mechanism | Implementation | Verification Result |
|---|---|---|---|
| **01** | Active-Standby Failover | `GW_FAILOVER_ISP1` (Tier 1 `WAN1_GW` → Tier 2 `WAN2_GW`) + Monit HTTPS (`1.1.1.1:443`) & DNS (`8.8.8.8:53`) checks | **PASS** — Automatic switchover `< 3s`, automatic return on recovery |
| **02** | Weighted Active-Active LB | `GW_LB_70_30` (Tier 1 `WAN1_GW` weight `7` + `WAN2_GW` weight `3`, `sticky-address`) + Hybrid Outbound NAT | **PASS** — Multi-session distribution verified across both uplinks |
| **03** | SD-WAN Performance-SLA | `dpinger` 1s probes (`<150ms` RTT / `<15%` loss) → `GW_SLA_REALTIME` (`downlosslatency`) | **PASS** — Latency/loss degradation triggers automatic path switch |
| **04** | Policy-Based Routing (PBR) | Firewall aliases: `NET_CORP_RD` → `GW_FAILOVER_ISP1`, `NET_GUEST_BACKUP` → `GW_FAILOVER_ISP2`, `PORTS_REALTIME_SLA` → `GW_SLA_REALTIME` | **PASS** — Traffic pinned per VLAN/application policy |
| **05** | Redundant VPN + OSPF | Persistent WireGuard `wg0` (`172.31.1.1/30`, OSPF P2P Cost `10`) & `wg1` (`172.31.2.1/30`, Cost `50`), Hello `2s` / Dead `6s` | **PASS** — Survives reboot via `rc.syshook.d/start`, fast OSPF convergence |
| **06** | Inbound Redundancy & eBGP | Symmetric DMZ dNAT (`80→80`, `8443→443`, `reply-to`) + FRR eBGP `AS 65100` announcing `198.51.100.0/24` (ISP1 LP `200` / ISP2 `3× prepend`) | **PASS** — FRR `zebra`/`ospfd`/`bgpd`/`bfdd` running & verified post-reboot |

---

## Key Production Takeaways
1. **Flush stale NAT states on failover (`monitor_killstates=1`):** Without killing states when `WAN1_GW` goes down, long-lived TCP/UDP sessions remain pinned to the dead WAN interface until timeout.
2. **Preserve `reply-to` symmetry on Dual-WAN DMZ:** Inbound traffic arriving on `WAN2` must return via `WAN2` even when the default route points to `WAN1`, avoiding asymmetric routing drops.
3. **Separate `dpinger` monitor targets per WAN:** Pin `1.1.1.1` via `WAN1_GW` and `8.8.8.8` via `WAN2_GW` so each ISP health check is strictly bound to its own interface route.
