# E-Moto HQ — Enterprise Network, Security & Automation Lab (GNS3)

![E-Moto HQ High-Level Architecture](diagrams/hld-enterprise-30-nodes.png)

> **Build-in-Public Infrastructure Lab** by **Said Benkaddour** (*Administrateur Systèmes & Réseaux — Sécurité Infrastructure · Rabat–Salé, Maroc*)  
> Designing, deploying, securing, and documenting a realistic **30-node, 14-VLAN headquarters network** for an electric motorcycle R&D & prototyping company — running in staged waves on a single **16 GB RAM** host.

---

## Series Roadmap

| Episode | Focus | Status | Key Deliverables |
|---|---|---|---|
| **EP.01** | **Dual-ISP Edge Router (`OPNsense 26.7`)** | **LIVE ✓** | Active-Standby Failover (`dpinger` + Monit), Weighted LB 70/30, SD-WAN SLA, VLAN PBR, Dual WireGuard + OSPF, FRR eBGP (`AS 65100`) |
| **EP.02** | **Perimeter NGFW & DMZ (`FortiGate 7.2.4`)** | **LIVE ✓** | 3-Zone NGFW (`Edge / Core / DMZ`), VIP 80/443, No Double-NAT, Isolated Debian Web/Voice-AI DMZ |
| **EP.03** | **Cisco Core & Access (`IOSv` + `5× IOSvL2`)** | **LIVE ✓** | 9 Internal VLANs, East-West ACLs, `4× 2-Link LACP (Po1–Po4)`, RSTP Root, Trunk Pruning, Port-Security, DHCP Snooping & DAI |
| **EP.04** | Windows Enterprise (`Server 2022` + `Win10 LTSC`) | Planned | Active Directory (`AD DS`), DNS/DHCP, Hardened GPOs, AD CS, Mass OS Deployment (`WDS / PXE`) |
| **EP.05** | NOC Monitoring, Automation & Backup | Planned | `Checkmk` SNMP/Agent Monitoring, `n8n` Alert Pipelines, Samba/NFS NAS (`3-2-1` Backups) |
| **EP.06** | Purple-Team Security Audit (`Kali Linux`) | Planned | Internal Attack Simulation → Detection → Hardening & Alert Verification |

---

## Repository Structure

```text
emoto-hq-lab/
├── README.md
├── diagrams/
│   ├── hld-enterprise-30-nodes.png     # Full 3-floor High-Level Architecture (14 VLANs, 4x LACP)
│   └── gns3-topology.png               # Real 30-node GNS3 topology canvas
├── docs/
│   └── ARCHITECTURE_DECISIONS.md       # ADR-001 through ADR-007 + 16 GB RAM Staged Boot Waves
├── configs/
│   ├── edge/
│   │   ├── opnsense-edge-frr.conf      # Sanitized FRR config (OSPF Area 0 + eBGP AS 65100 + BFD)
│   │   └── setup-host-wan.sh           # Linux host Dual-ISP TAP + NAT masquerade script
│   ├── firewall/
│   │   └── fgt-fw01.conf               # FortiGate 7.2.4 3-Zone NGFW (VIPs, 3 policies, no double-NAT)
│   ├── dmz/
│   │   └── srv-web-ai-netplan.yaml     # Isolated DMZ Debian 13 Web/Voice-AI static network config
│   └── cisco/
│       ├── r-core-01.cfg               # Cisco IOSv ROAS (9 VLANs), DHCP Relay & 6 East-West ACLs
│       ├── sw-core-01.cfg              # Cisco IOSvL2 RSTP Root Bridge, 4x LACP (Po1-Po4), Root Guard
│       └── sw-floor-switches.cfg       # 4x Hardened Floor Switches (DAI, DHCP Snooping, Port-Security)
└── tests/
    ├── ep01-dual-isp-failover.md       # Episode 01 verification matrix & engineering takeaways
    └── ep02-fortigate-cisco-segmentation.md  # Episode 02 & 03 live CLI proofs & security matrix
```

---

## Episode 01 Highlight — Dual-ISP Edge Architecture (`OPNsense-EDGE`)

- **Dual Independent Uplinks:** `ISP1` (`vtnet0`, `192.168.201.10/24`, Weight `7`) + `ISP2` (`vtnet1`, `192.168.202.20/24`, Weight `3`).
- **Gateway Groups:**
  - `GW_FAILOVER_ISP1` (Tier 1 `WAN1_GW` → Tier 2 `WAN2_GW`, Member Down)
  - `GW_LB_70_30` (Weighted Active-Active `70/30` with `sticky-address`)
  - `GW_SLA_REALTIME` (Packet loss `>15%` or RTT `>150ms` automatic steering)
- **Production Takeaways:** Enabled `allow_gateway_switching=1`, `monitor_killstates=1` (prevents stale NAT sessions hanging on a dead ISP), and symmetric `reply-to` on DMZ port forwards.
- **Dynamic Routing (FRR):** OSPF Area 0 across LAN + dual WireGuard tunnels (`wg0` cost `10`, `wg1` cost `50`, Hello `2s` / Dead `6s`) and eBGP `AS 65100` announcing `198.51.100.0/24` (ISP1 `local-preference 200`, ISP2 `as-path prepend 65100 65100 65100`).

See full test details in [tests/ep01-dual-isp-failover.md](tests/ep01-dual-isp-failover.md) and all architectural decisions in [docs/ARCHITECTURE_DECISIONS.md](docs/ARCHITECTURE_DECISIONS.md).

---

## Author

**Said Benkaddour** — Administrateur Systèmes & Réseaux · Sécurité Infrastructure (eJPT+ · CCNA)  
LinkedIn: [linkedin.com/in/said-benkaddour](https://www.linkedin.com/in/said-benkaddour/) · Rabat–Salé, Maroc
