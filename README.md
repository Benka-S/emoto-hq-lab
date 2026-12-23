# Enterprise Campus Network Lab (L3 Core · Multi-Vendor · Ansible)

<p align="center">
  <img src="diagrams/zine-pack/01-cover-campus-lab.jpg" alt="Enterprise Campus Lab Cover" width="520" />
</p>

A multi-vendor enterprise campus network built in **GNS3** with **12 active network devices**, designed around a redundant **Layer 3 Core pair** (`HSRPv2` + `LACP Po1` + `/30` ECMP `OSPF`), **Dual-WAN OPNsense Edge**, **Arista vEOS** storage fabric, **Ansible-managed VLANs**, and **real measured `iperf3` throughput benchmarks**.

---

## Topology & L3 Core Architecture

<p align="center">
  <img src="diagrams/zine-pack/00-campus-zine-topology.jpg" alt="Campus Network Topology" width="880" />
</p>

<p align="center">
  <img src="diagrams/zine-pack/02-l3-core-architecture.png" alt="L3 Core Redundancy Architecture" width="880" />
</p>

---

## Key Features Implemented

| Layer / Feature | Implementation |
| :--- | :--- |
| **Dual-WAN Edge** | **`OPNsense 26.7`** — `ISP1` + `ISP2` gateway group `WAN_LB` (round-robin LB + auto failover), outbound NAT, FRR `OSPF Area 0` to `R1` |
| **Pure L3 Perimeter** | **`R1` (`Cisco IOSv 15.9`)** — dual `/30` P2P `OSPF` links to `CORE-SW1` & `CORE-SW2` (ECMP), `default-information originate always` |
| **Redundant L3 Core** | **`CORE-SW1` + `CORE-SW2` (`IOSvL2`)** — 8 SVIs with **`HSRPv2`** (VIP `.254`, timers `1s/3s`, MD5 auth), **`LACP Po1`** (`2×1G src-dst-ip`), per-VLAN **Rapid-PVST+ Root split** |
| **Switching & Automation** | **VTP Transparent (`MY_COMPANY`)** + **[`ansible/vlans.yml`](configs/campus/ansible/vlans.yml)** as single source of truth; minimal 802.1Q trunk pruning, `PortFast`, `BPDU Guard`, `Loop Guard`, `Root Guard`, unused ports shut down |
| **Storage Fabric** | **`SAN-BACKUP-SW1` (`Arista vEOS 4.29.2F`)** — Rapid-PVST+ interop with Cisco cores, `Vlan10` mgmt `10.10.20.3/24`, backup server access port `Et4` |
| **Services & Monitoring** | 8 IOS DHCP pools on `CORE-SW1` (`.50–.250`), SSHv2 only, SNMPv3 (`NOC_RO`, SHA + AES-128), centralized Syslog & NTP → `MON-1` (`Checkmk`) |

---

## 8-VLAN Plan & Redundancy Matrix

<p align="center">
  <img src="diagrams/zine-pack/03-vlan-redundancy-matrix.png" alt="8 VLAN Redundancy Matrix" width="880" />
</p>

<p align="center">
  <img src="diagrams/zine-pack/13-ipam-and-why-hsrp.png" alt="Full IPAM Plan and Why HSRPv2" width="880" />
</p>

---

## Real Config Highlights (Sanitized)

All passwords, SNMP communities, and MD5 keys are sanitized with placeholders (`<LAB_PASSWORD>`, `<HSRP_MD5_KEY>`, `<SNMP_COMMUNITY>`).

<p align="center">
  <img src="diagrams/zine-pack/04-code-core-sw1.png" alt="CORE-SW1 Sanitized Config Snippet" width="860" />
</p>

<p align="center">
  <img src="diagrams/zine-pack/05-code-ansible-arista.png" alt="Ansible VLAN DB and Arista vEOS Snippet" width="860" />
</p>

<p align="center">
  <img src="diagrams/zine-pack/07-code-core-sw2.png" alt="CORE-SW2 Config Card" width="840" />
</p>
<p align="center">
  <img src="diagrams/zine-pack/08-code-r1-opnsense.png" alt="R1 and OPNsense Config Card" width="840" />
</p>
<p align="center">
  <img src="diagrams/zine-pack/09-code-dist-switches.png" alt="Distribution Switches Config Card" width="840" />
</p>
<p align="center">
  <img src="diagrams/zine-pack/10-code-acc-office-wifi.png" alt="Office and WiFi Access Switches Config Card" width="840" />
</p>
<p align="center">
  <img src="diagrams/zine-pack/11-code-rd-dev-dmz.png" alt="R&D Dev and DMZ Switches Config Card" width="840" />
</p>
<p align="center">
  <img src="diagrams/zine-pack/12-code-arista-san.png" alt="Arista vEOS SAN-BACKUP-SW1 Config Card" width="840" />
</p>

### All Sanitized Config Files ([`configs/campus/`](configs/campus/))
- **Core & Edge:** [`OPNsense.txt`](configs/campus/OPNsense.txt) · [`R1.cfg`](configs/campus/R1.cfg) · [`CORE-SW1.cfg`](configs/campus/CORE-SW1.cfg) · [`CORE-SW2.cfg`](configs/campus/CORE-SW2.cfg)
- **Distribution & Storage:** [`DIST-DC-SW1.cfg`](configs/campus/DIST-DC-SW1.cfg) · [`DIST-CORP-SW1.cfg`](configs/campus/DIST-CORP-SW1.cfg) · [`SAN-BACKUP-SW1.cfg`](configs/campus/SAN-BACKUP-SW1.cfg)
- **Access:** [`ACC-OFFICE-SW1.cfg`](configs/campus/ACC-OFFICE-SW1.cfg) · [`ACC-WIFI-SW1.cfg`](configs/campus/ACC-WIFI-SW1.cfg) · [`SW-RD-ENG.cfg`](configs/campus/SW-RD-ENG.cfg) · [`SW-DEV.cfg`](configs/campus/SW-DEV.cfg) · [`SW-DMZ.cfg`](configs/campus/SW-DMZ.cfg)
- **Automation & Docs:** [`ansible/vlans.yml`](configs/campus/ansible/vlans.yml) · [`QUICK-REFERENCE.md`](configs/campus/QUICK-REFERENCE.md) · [`00-wipe-template.txt`](configs/campus/00-wipe-template.txt)

---

## Honest `iperf3` Benchmark: Direct vs Cisco `IOSv` / `IOSvL2`

<p align="center">
  <img src="diagrams/zine-pack/06-benchmark-iosv-iperf3.png" alt="iperf3 Throughput Benchmark" width="880" />
</p>

Full details in [`tests/iosv-throughput-benchmark.md`](tests/iosv-throughput-benchmark.md):
- **Direct (`Debian 13` ↔ `Debian 13`):** **`6.08 Gbits/sec`** (`0.357 ms` RTT)
- **Through Cisco `IOSv 15.9`:** **`2.31 Mbits/sec`** (`580` retransmits)
- **Through Cisco `IOSvL2 20200929`:** **`2.20 Mbits/sec`** (`328` retransmits)

*Takeaway:* `IOSv` / `IOSvL2` are great for control-plane protocol labs (`OSPF`, `HSRPv2`, `LACP`, `STP`, `SNMPv3`), while uncapped platforms (`OPNsense`, `VyOS`, `FRRouting`, `Open vSwitch`) should handle high-throughput data-plane traffic.

---

## Engineering Decisions & Open-Source Migration Roadmap

Read the full decision log and next-episode plan in **[`docs/PHASE_02_DECISIONS_AND_ROADMAP.md`](docs/PHASE_02_DECISIONS_AND_ROADMAP.md)**:
1. **Full Open-Source Network Rebuild:** Replace ~2 Mbps Cisco `IOSv`/`IOSvL2` with uncapped **Open vSwitch (OVS)**, **FRR / VyOS**, and **OPNsense** so upcoming **WAF**, **SIEM**, and server workloads run realistically.
2. **AD DS & Backup:** Configure **Windows Server 2022** (`AD DS`, `DNS`, `DHCP`, `GPO`) + dedicated backup server.
3. **Hardened DMZ:** Build a security-first DMZ with strict segmentation, **WAF**, and **SIEM** visibility.
4. **Decentralized 3-Tier Web App in the DMZ:** Host **`React`**, **`Node.js`**, and **`Python (Flask/FastAPI) + MySQL`** on 3 separate servers for team separation, resilience/backup, and dedicated compute.
