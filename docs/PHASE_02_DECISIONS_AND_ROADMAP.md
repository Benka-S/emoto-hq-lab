# Phase 02 — Engineering Decisions & Open-Source Migration Roadmap

## 1. Context & Completed Baseline (12 Devices Configured)

Before deciding to pivot the data-plane platform, the full **Layer 3 Core Campus** baseline was designed, documented, and configured across **12 network devices** (all sanitized configs live in [`configs/campus/`](../configs/campus/)):

- **Dual-WAN Edge (`OPNsense 26.7`):** `ISP1` + `ISP2` gateway group `WAN_LB` (round-robin load balancing + automatic failover), outbound NAT, FRR `OSPF Area 0` to `R1` (no VPN yet).
- **Pure L3 Perimeter (`R1` — `Cisco IOSv 15.9`):** Dual `/30` P2P `OSPF` links to `CORE-SW1` (`10.10.0.0/30`) & `CORE-SW2` (`10.10.0.4/30`) with ECMP, injecting `default-information originate always`.
- **Redundant L3 Core (`CORE-SW1` & `CORE-SW2` — `Cisco IOSvL2`):**
  - 8 SVIs (`VLAN 10, 20, 30, 35, 40, 50, 60, 70`) with **HSRPv2** (VIP `.254`, timers `1s/3s`, MD5 auth).
  - **LACP `Po1`** (`2 × 1G` L2 trunk, `src-dst-ip` load balancing).
  - **Per-VLAN Rapid-PVST+ Root Split** aligned with HSRP Active (`CORE-SW1`: `10/20/35/50/70` | `CORE-SW2`: `30/40/60`).
  - 8 IOS DHCP pools on `CORE-SW1` (`.50–.250`, DNS `10.10.21.10` + `8.8.8.8`).
- **Distribution, Access & Storage Fabric:**
  - 7 Cisco IOSvL2 switches (`DIST-DC-SW1`, `DIST-CORP-SW1`, `ACC-OFFICE-SW1`, `ACC-WIFI-SW1`, `SW-RD-ENG`, `SW-DEV`, `SW-DMZ`) with minimal 802.1Q trunk pruning, DTP enabled, `PortFast`, `BPDU Guard`, `Loop Guard`, `Root Guard`, and unused ports shut down.
  - **`SAN-BACKUP-SW1` (`Arista vEOS 4.29.2F`):** Rapid-PVST+ interop with Cisco cores, `Vlan10` mgmt (`10.10.20.3/24`), backup server access on `Et4`.
- **Automation & Observability:**
  - **VTP Transparent (`MY_COMPANY`)** + [`ansible/vlans.yml`](../configs/campus/ansible/vlans.yml) as single source of truth (prevents wrong-revision VLAN wipes).
  - Uniform `SSHv2`, `SNMPv3` (`NOC_RO`, SHA + AES-128), `Syslog` & `NTP` → `MON-1` (`10.10.20.100`).
  - *Intentionally deferred for this baseline:* ACLs and VPN.

---

## 2. The Bottleneck Discovery (`iperf3` Proof)

As a student without access to physical Cisco hardware, virtual images are my only way to build enterprise labs. During throughput validation with `iperf3` (`Debian 13` ↔ `Debian 13`, same laptop, 10s TCP):

| Path Tested | `iperf3` Receiver Bitrate | Retransmits | Avg RTT |
| :--- | :---: | :---: | :---: |
| **Direct KVM Link (`enp2s0` ↔ `enp2s0`)** | **`6.08 Gbits/sec`** | `218` | `0.357 ms` |
| **Through `Cisco IOSv 15.9` (`R1`)** | **`2.31 Mbits/sec`** | `580` | `0.476 ms` |
| **Through `Cisco IOSvL2 20200929`** | **`2.20 Mbits/sec`** | `328` | `0.689 ms` |

### Why This Changes the Architecture
- Giving `IOSv` / `IOSvL2` more RAM or vCPUs does **not** fix the cap — the images throttle data-plane forwarding to **~2 Mbps** (over **2,600× slower** than the host).
- Cisco IOU/IOL binaries require an internal Cisco license (`iourc`), which is not publicly sold to students.
- **Upcoming workloads cannot run realistically at 2 Mbps:**
  - Deploying and tuning a **WAF** (Web Application Firewall)
  - Streaming logs and telemetry into a **SIEM**
  - **Active Directory (AD DS)** replication & **Windows Server backups**
  - Real **multi-tier web application** traffic & stress tests

---

## 3. Architectural Decisions for Upcoming Episodes

### Decision 1 — Full Migration to Open-Source Networking
- Replace all Cisco `IOSv` / `IOSvL2` routers and switches with **uncapped, license-free, open-source** alternatives (e.g., **Open vSwitch (OVS)** for L2/L3 switching, **FRRouting (FRR) / VyOS** for routing, and **OPNsense** for edge/firewalling).
- Rebuild the complete campus topology end-to-end on the open-source stack so the entire lab runs at **multi-Gbps host speed** with low RAM usage.

### Decision 2 — Active Directory (AD DS) & Backup Infrastructure
- Deploy and configure **`Windows Server 2022`** with full enterprise services (**AD DS, DNS, DHCP, GPO**, etc.).
- Deploy and validate the dedicated **backup server** (`WindowsServer2022-Backup`) so identity and infrastructure data are recoverable.

### Decision 3 — Security-First Hardened DMZ
- Build a properly isolated **DMZ zone** designed with security first: strict firewall segmentation, **WAF** protection in front of public-facing services, and full log visibility feeding into a **SIEM**.

### Decision 4 — Decentralized 3-Tier Web Application Hosted in the DMZ
Instead of placing everything on one monolithic VM, host the application across **3 separate services/servers**:

```text
[Client / Internet] --> [WAF / DMZ Edge] --> [React Frontend Server]
                                                    |
                                                    v
                                             [Node.js Server]
                                                    |
                                                    v
                                  [Python API (Flask / FastAPI) + MySQL DB]
```

- **Tier 1 — Frontend Server:** **`React`**
- **Tier 2 — Middleware / Gateway Server:** **`Node.js`**
- **Tier 3 — Backend API + Database Server:** **`Python` (`Flask` or `FastAPI`)** + **`MySQL`** on the same server

**Why decentralize into 3 separate servers?**
1. **Team Separation:** Three independent teams (Frontend, Middleware, Backend/Data) can work, deploy, and maintain their own server cleanly without stepping on each other.
2. **Resilience & Backup Plan:** If one server goes down or needs maintenance/rollback, the other tiers remain isolated and easier to recover or replace with a standby copy.
3. **Processing Power & Scaling:** Each tier gets dedicated CPU/RAM budget and can later be scaled or hardened independently.

---

## 4. Next Steps Checklist
- [x] Complete & publish 12-device L3 Core baseline configs (sanitized) + Ansible VLAN DB
- [x] Benchmark data-plane throughput (`6.08 Gbps` direct vs `~2.2 Mbps` Cisco `IOSv`/`IOSvL2`)
- [ ] **Phase 03:** Rebuild full campus network with uncapped open-source stack (**Open vSwitch**, **FRR / VyOS**, **OPNsense**)
- [ ] **Phase 04:** Deploy **Windows Server 2022** (`AD DS`, `DNS`, `DHCP`, `GPO`) + dedicated **Backup**
- [ ] **Phase 05:** Build hardened **DMZ** (segmentation + **WAF** + **SIEM** logging)
- [ ] **Phase 06:** Develop & host decentralized 3-tier web app (**React** / **Node.js** / **Python Flask or FastAPI + MySQL**) in the DMZ
- [ ] **Phase 07:** Evaluate results & plan subsequent security/automation milestones
