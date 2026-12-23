# Phase 02 — Engineering Decisions, Monitoring & Full Infrastructure Roadmap

> **Keywords:** `GNS3`, `L3 Core`, `OSPF`, `ECMP`, `HSRPv2`, `LACP`, `Rapid-PVST+`, `VTP Transparent`, `Ansible`, `Open vSwitch (OVS)`, `FRRouting (FRR)`, `VyOS`, `OPNsense`, `Arista vEOS`, `SNMPv3`, `Checkmk`, `Active Directory (AD DS)`, `DNS`, `DHCP`, `GPO`, `PXE / WDS`, `DMZ`, `WAF`, `SIEM`, `NAS`, `cron`, `React`, `Node.js`, `Python (Flask/FastAPI)`, `MySQL`, `OpenStack`.

---

## 1. Story So Far — What Was Built (Phase 02 Baseline)

As a **Systems & Networks student** without access to physical Cisco hardware, I built a complete **12-device enterprise campus network** in GNS3 (`my_company`) using `Cisco IOS 15.9`, `Cisco IOSvL2`, `Arista vEOS 4.29.2F`, and `OPNsense 26.7`:

- **Dual-WAN Edge (`OPNsense 26.7`):** `ISP1` + `ISP2` gateway group `WAN_LB` (round-robin load balancing + auto failover), outbound NAT, FRR `OSPF Area 0` to `R1`.
- **Pure L3 Perimeter (`R1` — `Cisco IOSv 15.9`):** Dual `/30` P2P `OSPF` links to `CORE-SW1` & `CORE-SW2` (ECMP), advertising `default-information originate always`.
- **Redundant L3 Core (`CORE-SW1` & `CORE-SW2`):** 8 SVIs (`VLAN 10, 20, 30, 35, 40, 50, 60, 70`), **HSRPv2** (`VIP .254`, timers `1s/3s`, MD5 auth), **LACP `Po1`**, per-VLAN **Rapid-PVST+ Root split**, and 8 IOS DHCP pools on `CORE-SW1`.
- **Distribution, Access & Storage:** 7 Cisco access/dist switches + **`SAN-BACKUP-SW1` (`Arista vEOS`)**, **VTP Transparent (`MY_COMPANY`)** + [`ansible/vlans.yml`](../configs/campus/ansible/vlans.yml), `SSHv2`, `SNMPv3` (`NOC_RO`, SHA + AES-128), `Syslog`, and `NTP` → `MON-1` (`10.10.20.100`).

---

## 2. The Troubleshooting Story — Why We Are Pivoting to Open Source

During full connectivity testing inside `my_company`, everything appeared slow — **I suspected my laptop hardware first** because I had never noticed this behavior from these images before:

1. **`traceroute`:** Showed 2 hops via the **HSRP VIP (`.254`)** and unexpected **TTL drops**.
2. **`ping`:** Consistent **~30% packet loss** under load.
3. **`iperf3`:** Collapsed to **`0.00 MB/s`** during bursts (`2.31 Mbits/sec` on `IOSv`, `2.20 Mbits/sec` on `IOSvL2`).
4. **Isolation Test (`Debian 13` ↔ `Debian 13`, direct KVM link):** **`6.08 Gbits/sec`** (`0.357 ms` RTT)!

**Conclusion:** The hardware is fast — Cisco `IOSv` / `IOSvL2` enforce a **~2 Mbps software data-plane cap** (over **2,600× slower** than direct KVM). Running **WAF**, **SIEM**, **AD DS replication**, **mass PXE OS installs**, **NAS backups**, or a **multi-tier web app** over `2 Mbps` bottlenecks is completely unrealistic.

---

## 3. Full Decisions & Multi-Phase Roadmap

### Phase 03 — Full Open-Source Network Rebuild
- Replace all ~2 Mbps Cisco `IOSv` / `IOSvL2` routers and switches with **uncapped, license-free open-source platforms**: **Open vSwitch (OVS)** for switching, **FRRouting (FRR) / VyOS** for routing, and **OPNsense** for Dual-WAN edge/firewalling.
- Rebuild the full campus topology to achieve **multi-Gbps host speed** with minimal RAM overhead.

### Phase 04 — Unified Monitoring with Checkmk (`MON-1`)
- Enable **SNMPv3** across **all network devices** (routers, switches, firewalls) so **`MON-1` (`Checkmk`)** collects interface traffic, CPU/memory, link status, and availability.
- Install **Checkmk monitoring agents/daemons** on unsupported SNMP OSes — specifically **Windows Server / Windows 10** and **Debian Linux** servers — for full-stack observability (services, disk, RAM, CPU, logs).

### Phase 05 — Windows Server 2022 (`AD DS` + Backup)
- Deploy primary **`Windows Server 2022`** with enterprise identity services (**AD DS, DNS, DHCP, GPO**).
- Configure and test the dedicated backup server (**`WindowsServer2022-Backup`**) for reliable recovery.

### Phase 06 — Hardened DMZ (`WAF` + `SIEM`)
- Build an isolated, security-first **DMZ zone** protecting public-facing apps with strict firewall policies, a **WAF** (Web Application Firewall), and centralized **SIEM** log collection/alerting.

### Phase 07 — Decentralized 3-Tier Web Application in the DMZ
Deploy the web platform across **3 separate servers** instead of a single monolithic VM:

```text
[Client / Internet] --> [WAF / DMZ] --> [React Frontend Server]
                                               |
                                               v
                                        [Node.js Server]
                                               |
                                               v
                             [Python API (Flask / FastAPI) + MySQL DB]
```

1. **Team Separation:** 3 independent teams can develop, deploy, and own their own server without colliding.
2. **Resilience & Backup Plan:** Isolated failure domains — if one VM goes down, the rest stay isolated and easier to replace/restore.
3. **Processing Power & Scaling:** Dedicated CPU/RAM per service, ready for independent scaling later.

### Phase 08 — Mass OS Installation & Windows Server Automation
- Configure **network-based mass OS installation** (`PXE` / `WDS` / `MDT`) to provision all employee workstations automatically.
- Automate **Windows Server** administration (PowerShell / Ansible scripts for bulk **user, OU, and group creation**, onboarding, and policy enforcement).

### Phase 09 — NAS & Automated Team File Synchronization
- Deploy a dedicated **NAS** (evaluating NAS solutions that can be **managed/integrated with Windows Server**, e.g. SMB/AD join).
- Configure scheduled **`cron` jobs** on developer, engineering, and department workstations to automatically synchronize project files to the **NAS** or **Windows Server**.

### Future Horizon — Private Cloud (`OpenStack`)
- Longer-term goal (separate follow-on project): design and build a full **OpenStack private cloud** architecture once the campus, DMZ, AD, monitoring, and automation phases are complete.
