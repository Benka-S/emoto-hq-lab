# Enterprise Campus Network Lab — Multi-Vendor L3 Core, Automation & Open-Source Evolution

> *A production-simulated enterprise campus network built by a Systems & Networks student — from a 12-device Cisco/Arista/OPNsense L3 Core baseline, through a real `iperf3` troubleshooting discovery (`6.08 Gbps` vs `2 Mbps`), toward a fully uncapped open-source infrastructure with Checkmk monitoring, AD DS, WAF/SIEM DMZ, and a decentralized 3-tier web application.*

![GNS3](https://img.shields.io/badge/Platform-GNS3%203.1-blue?style=flat-square)
![Multi-Vendor](https://img.shields.io/badge/Vendors-Cisco%20%7C%20Arista%20%7C%20OPNsense-0D9488?style=flat-square)
![Automation](https://img.shields.io/badge/Automation-Ansible%20%7C%20Python-D97706?style=flat-square)
![Monitoring](https://img.shields.io/badge/Monitoring-SNMPv3%20%7C%20Checkmk-E11D48?style=flat-square)
![Status](https://img.shields.io/badge/Phase-02%20Complete%20%E2%86%92%20OSS%20Pivot-18181B?style=flat-square)

<p align="center">
  <img src="diagrams/zine-pack/01-cover-campus-lab.jpg" alt="Enterprise Campus Lab Cover" width="500" />
</p>

---

## Table of Contents
1. [The Story (Why I Built This)](#-the-story-why-i-built-this)
2. [Topology & Architecture](#-topology--architecture)
3. [Tech Stack & Skills Matrix](#-tech-stack--skills-matrix)
4. [IP Addressing & Why HSRPv2](#-ip-addressing--why-hsrpv2)
5. [War Room Troubleshooting Story: The 2 Mbps Mystery](#-war-room-troubleshooting-story-the-2-mbps-mystery)
6. [Sanitized Golden Configurations (12 Devices)](#-sanitized-golden-configurations-12-devices)
7. [Roadmap: What Happens Next](#-roadmap-what-happens-next)

---

## The Story (Why I Built This)

Most student networking labs are a tangle of flat subnets and copy-pasted commands with no real operational purpose. Building my path in **Systems, Networks & Infrastructure Security** without access to physical Cisco hardware, I wanted an environment that actually behaves like a real company headquarters — complete with **multi-vendor switching, Layer 3 redundancy, Dual-WAN failover, Infrastructure-as-Code (Ansible), centralized monitoring (Checkmk + SNMPv3), Active Directory, a hardened DMZ (WAF + SIEM), and real application hosting**.

I started by building and configuring a **12-device Layer 3 Core Campus** (`my_company`) using **Cisco IOS / IOSvL2**, **Arista vEOS**, and **OPNsense 26.7**. Everything routed cleanly — until I started running real end-to-end load and connectivity tests inside `my_company`. What I discovered changed the entire roadmap of the project (see the [War Room Troubleshooting Story](#-war-room-troubleshooting-story-the-2-mbps-mystery) below).

---

## Topology & Architecture

<p align="center">
  <img src="diagrams/zine-pack/00-campus-zine-topology.jpg" alt="Full Campus Network Topology" width="880" />
</p>

<p align="center">
  <img src="diagrams/zine-pack/02-l3-core-architecture.png" alt="L3 Core Redundancy Architecture" width="880" />
</p>

```mermaid
flowchart TD
    ISP1["ISP1 · Primary WAN\n192.168.122.0/24"] --> OPN["OPNsense 26.7\nDual-WAN LB + Failover (WAN_LB)\nFRR OSPF Area 0"]
    ISP2["ISP2 · Backup WAN\n192.168.123.0/24"] --> OPN
    OPN -->|"10.10.10.0/24 · OSPF"| R1["R1 · Cisco IOSv 15.9\nPure L3 Edge · Lo0 10.10.255.1"]
    R1 -->|"10.10.0.0/30 · ECMP"| SW1["CORE-SW1 · L3 Core #1\nHSRP Active: 10,20,35,50,70\nDHCP Pools (.50-.250)"]
    R1 -->|"10.10.0.4/30 · ECMP"| SW2["CORE-SW2 · L3 Core #2\nHSRP Active: 30,40,60\nMD5 Auth · 1s/3s Timers"]
    SW1 <-->|"LACP Po1 (2x1G Trunk)"| SW2
    SW1 & SW2 --> DC["DIST-DC-SW1\nMON-1 · WinServer2022-1"]
    SW1 & SW2 --> SAN["SAN-BACKUP-SW1\nArista vEOS 4.29.2F"]
    SW1 & SW2 --> CORP["DIST-CORP-SW1\nACC-OFFICE · ACC-WIFI"]
    SW1 & SW2 --> RD["SW-RD-ENG · SW-DEV · SW-DMZ"]
```

---

## Tech Stack & Skills Matrix

| Domain | Technologies, Protocols & Standards | Platforms / Tools |
| :--- | :--- | :--- |
| **Routing & Redundancy** | `OSPFv2 Area 0`, `ECMP /30 P2P`, `HSRPv2` (MD5, timers `1s/3s`), `Dual-WAN Load Balancing & Failover`, `NAT` | `OPNsense 26.7` (FRR), `Cisco IOSv 15.9` → pivoting to `FRRouting / VyOS` |
| **Switching & Layer 2** | `802.1Q VLAN Trunking`, `LACP EtherChannel (Po1)`, `Rapid-PVST+`, `Root Guard`, `Loop Guard`, `BPDU Guard`, `PortFast`, `VTP Transparent`, `DTP` | `Cisco IOSvL2`, `Arista vEOS 4.29.2F` → pivoting to `Open vSwitch (OVS)` |
| **Automation & IaC** | `Ansible` (`cisco.ios.ios_config`), Single Source of Truth YAML, `Git`, `Python`, `Bash` | `ansible/vlans.yml`, automated user provisioning (planned) |
| **Monitoring & Telemetry** | `SNMPv3` (`authPriv` SHA + AES-128), `Checkmk` agents/daemons (Windows & Debian), centralized `Syslog`, `NTP`, `CDP` / `LLDP` | `MON-1` (`Debian 13` + `Checkmk Community`) |
| **Security & Infrastructure** | `SSHv2`, `Active Directory (AD DS)`, `DNS`, `DHCP`, `GPO`, `PXE / WDS` mass OS install, `DMZ`, `WAF`, `SIEM`, `NAS` + `cron` sync | `Windows Server 2022`, `Debian 13`, `OPNsense` |
| **Decentralized Web App** | 3-tier microservices architecture inside the DMZ | `React` · `Node.js` · `Python (Flask / FastAPI)` + `MySQL` |

---

## IP Addressing & Why HSRPv2

<p align="center">
  <img src="diagrams/zine-pack/03-vlan-redundancy-matrix.png" alt="8 VLAN Redundancy Matrix" width="880" />
</p>

<p align="center">
  <img src="diagrams/zine-pack/13-ipam-and-why-hsrp.png" alt="Full IPAM Plan and Why HSRPv2" width="880" />
</p>

### Why We Chose HSRPv2 + Per-VLAN STP Root Split
- **High Availability (`VIP .254`):** If `CORE-SW1` goes down, `CORE-SW2` takes over the default gateway in **~3 seconds** (`timers 1 3` + `preempt`).
- **Active/Active Load Sharing:** By aligning `HSRP Active` with `Rapid-PVST+ Root` (`CORE-SW1`: VLANs `10/20/35/50/70` | `CORE-SW2`: VLANs `30/40/60`), **both** downstream uplinks actively forward traffic instead of leaving one idle.
- **Security:** `MD5` authentication blocks rogue gateway spoofing inside the VLANs.
- **Real Lab Tradeoff:** `IOSvL2` cannot form a `vPC` / `StackWise` / `MLAG` pair, so **HSRPv2 + dual `/30` ECMP OSPF** was the cleanest standards-based redundancy design on this platform.

---

## War Room Troubleshooting Story: The 2 Mbps Mystery

> *Never trust a green link light without measuring real data-plane throughput.*

<p align="center">
  <img src="diagrams/zine-pack/06-benchmark-iosv-iperf3.png" alt="Diagnostic Story and iperf3 Benchmark" width="880" />
</p>

### Symptoms (Inside `my_company`)
While running full end-to-end connectivity validation across `my_company`, traffic felt painfully slow even on an idle laptop. **At first, I suspected my host hardware**, because I had never noticed this behavior from those virtual appliances before.

### Investigation & Root Cause Analysis
1. **`traceroute`:** Confirmed the path crossed **2 hops via the HSRP VIP (`.254`)** — and revealed unexpected **TTL drops**.
2. **`ping`:** Showed a consistent **~30% packet loss** under traffic.
3. **`iperf3`:** Throughput collapsed to **`0.00 MB/s`** during bursts (averaging just **`2.31 Mbits/sec`** through `IOSv` and **`2.20 Mbits/sec`** through `IOSvL2` with hundreds of TCP retransmits).
4. **Isolation Test (No Router / No Switch):** Wired two `Debian 13` VMs directly (`enp2s0` ↔ `enp2s0`) and ran the exact same `iperf3` test → **`6.08 Gbits/sec`** (`0.357 ms` RTT)!

### Resolution & Architectural Decision
- **Root Cause:** My laptop hardware is completely fine — the bottleneck is a hardcoded **~2 Mbps software data-plane cap** inside Cisco `IOSv` / `IOSvL2` reference images (over **2,600× slower** than a direct KVM link).
- **Why It Matters:** Running a **WAF**, **SIEM** log streaming, **AD DS** replication, **NAS backups**, or a **multi-tier web app** through `2 Mbps` bottlenecks is completely unrealistic.
- **Decision:** Keep these configs documented as the **Cisco/Arista Phase 02 baseline**, and **rebuild the full campus network on uncapped open-source networking** (**Open vSwitch**, **FRRouting / VyOS**, **OPNsense**) for all upcoming phases.

Full benchmark report: [`tests/iosv-throughput-benchmark.md`](tests/iosv-throughput-benchmark.md) · Full ADR: [`docs/PHASE_02_DECISIONS_AND_ROADMAP.md`](docs/PHASE_02_DECISIONS_AND_ROADMAP.md).

---

## Sanitized Golden Configurations (12 Devices)

All credentials, SNMP communities, and MD5 keys are sanitized with placeholders (`<LAB_PASSWORD>`, `<HSRP_MD5_KEY>`, `<SNMP_COMMUNITY>`). Every file is browsable inside [`configs/campus/`](configs/campus/).

- **Core & Edge:** [`OPNsense.txt`](configs/campus/OPNsense.txt) · [`R1.cfg`](configs/campus/R1.cfg) · [`CORE-SW1.cfg`](configs/campus/CORE-SW1.cfg) · [`CORE-SW2.cfg`](configs/campus/CORE-SW2.cfg)
- **Distribution & Storage:** [`DIST-DC-SW1.cfg`](configs/campus/DIST-DC-SW1.cfg) · [`DIST-CORP-SW1.cfg`](configs/campus/DIST-CORP-SW1.cfg) · [`SAN-BACKUP-SW1.cfg`](configs/campus/SAN-BACKUP-SW1.cfg)
- **Access:** [`ACC-OFFICE-SW1.cfg`](configs/campus/ACC-OFFICE-SW1.cfg) · [`ACC-WIFI-SW1.cfg`](configs/campus/ACC-WIFI-SW1.cfg) · [`SW-RD-ENG.cfg`](configs/campus/SW-RD-ENG.cfg) · [`SW-DEV.cfg`](configs/campus/SW-DEV.cfg) · [`SW-DMZ.cfg`](configs/campus/SW-DMZ.cfg)
- **Automation & Reference:** [`ansible/vlans.yml`](configs/campus/ansible/vlans.yml) · [`QUICK-REFERENCE.md`](configs/campus/QUICK-REFERENCE.md) · [`00-wipe-template.txt`](configs/campus/00-wipe-template.txt)

<p align="center">
  <img src="diagrams/zine-pack/04-code-core-sw1.png" alt="CORE-SW1 Config Card" width="840" />
  <img src="diagrams/zine-pack/05-code-ansible-arista.png" alt="Ansible VLAN DB and Arista vEOS Card" width="840" />
  <img src="diagrams/zine-pack/07-code-core-sw2.png" alt="CORE-SW2 Config Card" width="840" />
  <img src="diagrams/zine-pack/08-code-r1-opnsense.png" alt="R1 and OPNsense Config Card" width="840" />
  <img src="diagrams/zine-pack/09-code-dist-switches.png" alt="Distribution Switches Config Card" width="840" />
  <img src="diagrams/zine-pack/10-code-acc-office-wifi.png" alt="Office and WiFi Access Switches Config Card" width="840" />
  <img src="diagrams/zine-pack/11-code-rd-dev-dmz.png" alt="R&D Dev and DMZ Switches Config Card" width="840" />
  <img src="diagrams/zine-pack/12-code-arista-san.png" alt="Arista vEOS SAN-BACKUP-SW1 Config Card" width="840" />
</p>

---

## Roadmap: What Happens Next

- [x] **Phase 01 — Dual-WAN Edge:** `OPNsense 26.7` failover, load balancing & FRR OSPF.
- [x] **Phase 02 — 12-Device L3 Core Baseline & Troubleshooting:** `HSRPv2`, `LACP Po1`, `/30` ECMP `OSPF`, 8 VLANs, `Ansible`, `Arista vEOS`, `SNMPv3`, and `iperf3` bottleneck isolation.
- [ ] **Phase 03 — Full Open-Source Network Rebuild:** Migrate routers & switches to uncapped **Open vSwitch (OVS)**, **FRRouting / VyOS**, and **OPNsense** (full multi-Gbps speed).
- [ ] **Phase 04 — Monitoring with Checkmk (`MON-1`):** Monitor **all** network devices via **SNMPv3**, and deploy **Checkmk agents/daemons** on OSes like **Windows** and **Debian**.
- [ ] **Phase 05 — Windows Server 2022 (`AD DS` + Backup):** Full Active Directory (`AD DS`, `DNS`, `DHCP`, `GPO`) + dedicated backup server (`WindowsServer2022-Backup`).
- [ ] **Phase 06 — Hardened DMZ (`WAF` + `SIEM`):** Isolated security-first DMZ with strict firewall policies, **WAF**, and centralized **SIEM** visibility.
- [ ] **Phase 07 — Decentralized 3-Tier Web Application (in DMZ):** Three separate servers (**`React`** frontend · **`Node.js`** middleware · **`Python Flask/FastAPI` + `MySQL`** backend/DB) for team separation, resilience/backup, and dedicated compute.
- [ ] **Phase 08 — Mass OS Installation & AD Automation:** Network **PXE/WDS** deployment for all employee PCs + automated **Windows Server** user/OU/group provisioning.
- [ ] **Phase 09 — NAS & Automated Team Sync:** Dedicated **NAS** (evaluating Windows-Server-controllable solutions) with scheduled **`cron` jobs** on dev and engineering workstations syncing work reliably to the NAS / Windows Server.
- [ ] **Future Horizon — Private Cloud (`OpenStack`):** Full **OpenStack** private cloud architecture *(planned as a separate follow-on journey)*.

---

## Repository Layout

```text
enterprise-campus-network-lab/
├── configs/campus/        # 12 sanitized golden configs + ansible/vlans.yml + QUICK-REFERENCE.md
├── diagrams/zine-pack/    # 14 Manga-Zine editorial visuals (topology, IPAM, HSRP, configs, iperf3)
├── docs/                  # Architecture Decision Records (ADRs) & migration roadmap
└── tests/                 # Verbatim connectivity & iperf3 benchmark logs
```
