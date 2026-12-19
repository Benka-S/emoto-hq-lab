# E-Moto HQ — Architecture Decisions & Master Build Plan

**Author:** Said Benkaddour  
**Location:** Rabat–Salé, Morocco  
**Target Roles:** Junior Systems & Network Administrator · NOC · SOC / Junior Cybersecurity  
**GNS3 Project:** `e bikes` (`316c2401-d908-4fbb-9a38-30cd31304ede`)  
**Host Constraint:** 16 GB RAM Linux host (`~15 GiB` usable) — **Staged Boot Waves** (~4.5–8.5 GB active per episode; never all VMs booted simultaneously)

---

## 1. Business Context (The "Why")

This lab models the headquarters network of a future Moroccan **electric motorcycle R&D & prototyping company** (Sur-Ron business model):
- **In-House (Morocco HQ):** Mechanical CAD, Electrical/BMS Lab, Firmware R&D, Prototype Assembly, Corporate Ops, IT/NOC/SOC.
- **Outsourced (China Partners):** Mass production is externalized; external partners and public customers only reach an isolated **DMZ**, never internal R&D or Corporate VLANs.
- **Engineering Philosophy:** Build **brique par brique** (brick by brick) with real, bootable multi-vendor infrastructure — proving mastery of the *underlying protocols, security controls, automation, and incident response*, not just memorized CLI commands.

---

## 2. Architecture Decision Records (ADRs)

### ADR-001 — Dual-ISP Edge Router: OPNsense 26.7 (Router Mode)
- **Decision:** Deploy `OPNsense-EDGE` (`OPNsense 26.7`) directly facing `ISP1` (Primary Fiber `192.168.201.0/24`) and `ISP2` (Backup Broadband `192.168.202.0/24`) in permissive router/SD-WAN mode.
- **Why:** Zero license/bandwidth caps (unlike FortiGate free eval), full `dpinger` RTT/jitter/loss health probes, `Monit` L7 HTTPS/DNS checks, weighted Gateway Groups (`70/30`), PBR, WireGuard dual-WAN tunnels, and FRR (`eBGP AS 65100` + `OSPF Area 0`).
- **Status:** **Configured & Verified** (survives reboot; WebUI `https://192.168.201.10` & `https://192.168.202.20`).

### ADR-002 — Dedicated Enterprise NGFW: FortiGate 7.2.4 (`FGT-FW01`)
- **Decision:** Place `FGT-FW01` (`FortiGate 7.2.4`) directly behind `OPNsense-EDGE` as the dedicated 3-zone internal/DMZ perimeter firewall:
  - `port1` → Edge Transit (`10.10.0.2/24`, default GW `10.10.0.1`)
  - `port2` → Internal Cisco Core (`10.10.1.1/24`)
  - `port3` → Isolated DMZ (`10.10.150.1/24`)
- **Why:** Fortinet FortiOS is the #1 firewall skill requested by Rabat/Salé Technopolis employers. Designing exactly 3 security zones fits FortiGate's evaluation limit (`3 interfaces / 3 policies / 3 routes`) cleanly (`LAN → Internet`, `LAN → DMZ`, `Edge/WAN → DMZ VIP`) while separating SD-WAN routing from stateful NGFW enforcement.

### ADR-003 — Cisco Routing & Department Switching (`R-CORE-01` + `5× Cisco IOSvL2`)
- **Decision:** Use **Cisco IOSv 15.9(3)M6** as the internal L3 router (`R-CORE-01`) + **5× Cisco IOSvL2** (`SW-CORE-01` Core/Server-Room aggregation switch + 4 dedicated floor/department switches: `SW-CORP-01`, `SW-ENG-01`, `SW-WKSHP-01`, `SW-IT-SEC-01`) linked via redundant **2× LACP EtherChannels (`Po1`–`Po4`)**.
- **Why:** Models a real 3-floor company network rather than a toy single-switch lab, proving mastery of:
  - Router-on-a-Stick / SVI Inter-VLAN routing + OSPF Area 0 to `FGT-FW01`
  - **DHCP Relay (`ip helper-address`)** forwarding multi-VLAN DHCP requests to `WIN-DC01` (including WDS PXE boot options!)
  - **RSTP Root Bridge**, **BPDU Guard**, **Root Guard**, **Port-Security**, **DHCP Snooping**, and **Dynamic ARP Inspection (DAI)** across every floor switch (later attack-tested with Kali Linux).

### ADR-004 — Windows Enterprise Services, Mass PXE Deployment & Realistic Worker Fleet
- **Decision:** Deploy **Windows Server 2022** (`WIN-DC01`, `10.10.20.10/24`) + **14 department worker PCs** across all company floors (`EXEC-CEO-PC01`, `EXEC-CTO-PC01`, `SALES-PC-01`, `MKT-PC-01`, `FIN-PC-01`, `HR-PC-01`, `CAD-PC-01`, `CAD-PC-02`, `ELEC-BMS-PC01`, `RND-DEV-PC01`, `WKSHP-PC-01`, `DYNO-TEST-PC01`, `QC-PC-01`, `IT-ADMIN-PC01`).
- **Lab vs. Production OS Honesty:**
  - **Production HLD (`Homelable` & `homelab-diagram`):** Modeled as **`Windows 11 Enterprise`** across the full corporate/engineering/workshop fleet.
  - **Executable GNS3 Lab (`e bikes`):** Provisioned with **`Windows 10 Enterprise LTSC 2021`** (all stopped at rest; boot 1–2 workstations during AD/GPO/WDS PXE validation waves to stay cleanly inside the 16 GB RAM host limit without TPM 2.0 overhead, while avoiding EOL Windows 7).
  - Pulls maximum enterprise value from a single Windows Server VM: **Active Directory (AD DS)**, **Split-Horizon DNS**, **Multi-VLAN DHCP**, **GPO Security Hardening** (USB lock, SMB signing, disable LLMNR/NBT-NS against Responder, mapped NAS drives), **AD CS (internal PKI)**, and **WDS (Windows Deployment Services)** for **PXE Mass OS Installation**.

### ADR-005 — No Nested Hypervisor (Skip Proxmox)
- **Decision:** Do **not** deploy Proxmox VE inside GNS3.
- **Why:** On a 16 GB RAM host, GNS3/QEMU/KVM is already the hypervisor; nested virtualization wastes 2–3 GB RAM and CPU cycles with zero architectural gain for this lab.

### ADR-006 — Linux App Hosting, Voice AI Assistant, `n8n` Automation, Monitoring & NAS
- **Decision:** Four lightweight **Debian 13** / **Checkmk** appliances:
  - `SRV-WEB-AI` (`10.10.150.10/24`, DMZ): Hosts the E-Moto Web Application + **Voice AI Assistant** behind an Nginx/Caddy HTTPS reverse proxy.
  - `AUTO-N8N-01` (`10.10.20.101/24`, Servers): **n8n** workflow automation bridging **Voice AI webhooks**, **Checkmk NOC alerts**, **Firewall/Syslog SOC alerts**, and scheduled config backups.
  - `MON-01` (`10.10.20.100/24`, Servers): **Checkmk 2.5 Community** monitoring all network gear (SNMPv3), Windows/Linux servers (agents), and WAN SLA probes — pushing webhooks to `AUTO-N8N-01`.
  - `NAS-01` (`10.10.170.10/24`, Storage): Debian NAS (Samba AD-integrated shares + NFS) executing automated **3-2-1 backups** (AD System State, Web DB, OPNsense/FortiGate/Cisco running configs) + documented restore tests.

### ADR-007 — Purple-Team Security Verification (`KALI-01`)
- **Decision:** Add `KALI-01` (`10.10.99.10/24`, Security Audit VLAN 99 / untrusted test port) as the final validation phase after full hardening.
- **Why:** Ties directly to **eJPT+** & **CNAM Licence Pro Sécurité**:
  - Run controlled internal & DMZ assessments: Nmap recon, ARP spoofing / rogue DHCP (verify Cisco DAI/DHCP Snooping blocks it), LLMNR/Responder (verify Windows GPO blocks it), Web/SSH brute-force against DMZ (verify FortiGate/fail2ban + **Checkmk/n8n automated SOC alert**).

---

## 3. Master Node Inventory (30 Real, Bootable Nodes)

| # | Node | Zone / Floor | GNS3 Template / HLD OS | RAM (when booted) | IP / VLAN |
|---|---|---|---|---|---|
| 1 | `ISP1` | Dual-ISP Edge | `Cloud` (`tap-wan1`) | Built-in | `192.168.201.1/24` (WAN1) |
| 2 | `ISP2` | Dual-ISP Edge | `Cloud` (`tap-wan2`) | Built-in | `192.168.202.1/24` (WAN2) |
| 3 | `OPNsense-EDGE` | Dual-ISP Edge | `OPNsense 26.7` | `2048 MB` | `192.168.201.10`, `192.168.202.20`, `10.10.0.1` |
| 4 | `FGT-FW01` | Perimeter NGFW | `FortiGate 7.2.4` | `1024 MB` | `10.10.0.2`, `10.10.1.1`, `10.10.150.1` |
| 5 | `SRV-WEB-AI` | Isolated DMZ | `Debian 13 Server` (Web + Voice AI) | `1536 MB` | `10.10.150.10/24` (VLAN 150 DMZ) |
| 6 | `R-CORE-01` | Cisco Core | `Cisco IOSv 15.9(3)M6` | `512 MB` | `10.10.1.2/24` + Internal VLAN GWs |
| 7 | `SW-CORE-01` | Cisco Core / Rack | `Cisco IOSvL2` (RSTP Root, LACP Po1–Po4) | `512 MB` | `10.10.10.2/24` (VLAN 10 MGMT) |
| 8 | `SW-CORP-01` | Ground Floor Corp | `Cisco IOSvL2` (`LACP Po1`) | `512 MB` | `10.10.10.3/24` (VLAN 10 MGMT) |
| 9 | `SW-ENG-01` | 1st Floor Eng/R&D | `Cisco IOSvL2` (`LACP Po2`) | `512 MB` | `10.10.10.4/24` (VLAN 10 MGMT) |
| 10 | `SW-WKSHP-01` | 2nd Floor Workshop | `Cisco IOSvL2` (`LACP Po3`) | `512 MB` | `10.10.10.5/24` (VLAN 10 MGMT) |
| 11 | `SW-IT-SEC-01` | IT Ops & Sec Lab | `Cisco IOSvL2` (`LACP Po4`) | `512 MB` | `10.10.10.6/24` (VLAN 10 MGMT) |
| 12 | `WIN-DC01` | HQ Server Room | `Windows Server 2022` (AD/DNS/DHCP/GPO/AD CS/WDS) | `3072 MB` | `10.10.20.10/24` (VLAN 20 SERVERS) |
| 13 | `MON-01` | HQ Server Room | `MON-01 Checkmk Community` (2.5 NOC) | `1536 MB` | `10.10.20.100/24` (VLAN 20 SERVERS) |
| 14 | `AUTO-N8N-01` | HQ Server Room | `Debian 13 Server` (n8n SOC/Voice-AI) | `1024 MB` | `10.10.20.101/24` (VLAN 20 SERVERS) |
| 15 | `NAS-01` | HQ Server Room | `Debian 13 Server` (Samba/NFS 3-2-1) | `512 MB` | `10.10.170.10/24` (VLAN 170 STORAGE) |
| 16–17 | `EXEC-CEO-PC01`, `EXEC-CTO-PC01` | Ground Floor — Executive | `Win10 LTSC` (GNS3) / `Win11 Ent` (HLD) | `2560 MB` ea | `10.10.80.10–11/24` (VLAN 80 EXEC) |
| 18–19 | `SALES-PC-01`, `MKT-PC-01` | Ground Floor — Sales & Mkt | `Win10 LTSC` (GNS3) / `Win11 Ent` (HLD) | `2560 MB` ea | `10.10.30.10–11/24` (VLAN 30 SALES/MKT) |
| 20–21 | `FIN-PC-01`, `HR-PC-01` | Ground Floor — Finance & HR | `Win10 LTSC` (GNS3) / `Win11 Ent` (HLD) | `2560 MB` ea | `10.10.70.10–11/24` (VLAN 70 FIN-HR) |
| 22–25 | `CAD-PC-01/02`, `ELEC-BMS-PC01`, `RND-DEV-PC01` | 1st Floor — Eng & R&D | `Win10 LTSC` (GNS3) / `Win11 Ent` (HLD) | `2560 MB` ea | `10.10.40.10–13/24` (VLAN 40 ENG-RD) |
| 26–28 | `WKSHP-PC-01`, `DYNO-TEST-PC01`, `QC-PC-01` | 2nd Floor — Workshop & QC | `Win10 LTSC` (GNS3) / `Win11 Ent` (HLD) | `2560 MB` ea | `10.10.60.10–12/24` (VLAN 60 WORKSHOP) |
| 29 | `IT-ADMIN-PC01` | IT Ops & Security | `Win10 LTSC` (GNS3) / `Win11 Ent` (HLD) | `2560 MB` | `10.10.10.50/24` (VLAN 10 MGMT Jump) |
| 30 | `KALI-01` | IT Ops & Security | `Debian 13` placeholder → `Kali Linux` | `1536 MB` | `10.10.99.10/24` (VLAN 99 SEC-AUDIT) |

---

## 4. VLAN & IP Addressing Plan (14 Networks, Clean, Zero Overlap)

| Segment / VLAN | Name | Subnet | Gateway | Purpose & Policy |
|---|---|---|---|---|
| **WAN1** | ISP1 Primary Fiber | `192.168.201.0/24` | `192.168.201.1` | 70% LB · Primary Failover · `dpinger 1.1.1.1` |
| **WAN2** | ISP2 Backup Broadband | `192.168.202.0/24` | `192.168.202.1` | 30% LB · Backup Failover · `dpinger 8.8.8.8` |
| **Transit-Edge** | Edge ↔ FortiGate | `10.10.0.0/24` | `10.10.0.1` | Point-to-point transit `OPNsense-EDGE` ↔ `FGT-FW01` |
| **Transit-Core** | FortiGate ↔ Cisco Core | `10.10.1.0/24` | `10.10.1.1` | OSPF Area 0 transit `FGT-FW01` ↔ `R-CORE-01` |
| **VLAN 10** | `MGMT` | `10.10.10.0/24` | `10.10.10.1` | Switches (`SW-CORE/CORP/ENG/WKSHP/IT-SEC`), UPS & `IT-ADMIN-PC01` Jump Host |
| **VLAN 20** | `SERVERS` | `10.10.20.0/24` | `10.10.20.1` | `WIN-DC01`, `MON-01` Checkmk, `AUTO-N8N-01` |
| **VLAN 30** | `SALES-MKT` | `10.10.30.0/24` | `10.10.30.1` | `SALES-PC-01`, `MKT-PC-01` (AD-joined, Cisco DHCP Relay, WDS PXE) |
| **VLAN 40** | `ENG-RD` | `10.10.40.0/24` | `10.10.40.1` | `CAD-PC-01/02`, `ELEC-BMS-PC01`, `RND-DEV-PC01` (10G NAS CAD access) |
| **VLAN 60** | `WORKSHOP` | `10.10.60.0/24` | `10.10.60.1` | `WKSHP-PC-01`, `DYNO-TEST-PC01`, `QC-PC-01` (segmented prototyping/dyno floor) |
| **VLAN 70** | `FIN-HR` | `10.10.70.0/24` | `10.10.70.1` | `FIN-PC-01`, `HR-PC-01` (strictly isolated accounting/payroll VLAN) |
| **VLAN 80** | `EXECUTIVE` | `10.10.80.0/24` | `10.10.80.1` | `EXEC-CEO-PC01`, `EXEC-CTO-PC01` (executive offices, restricted ACLs) |
| **VLAN 99** | `SEC-AUDIT` | `10.10.99.0/24` | `10.10.99.1` | `KALI-01` Purple-Team attack/validation segment |
| **VLAN 150** | `DMZ` | `10.10.150.0/24` | `10.10.150.1` | `SRV-WEB-AI` (E-Moto Web App + Voice AI, strictly isolated on `FGT-FW01 port3`) |
| **VLAN 170** | `STORAGE` | `10.10.170.0/24` | `10.10.170.1` | `NAS-01` (Samba/NFS shares + 3-2-1 automated backups) |

---

## 5. Staged Boot Waves (16 GB RAM Safe — Max ~8.5 GB Active)

| Wave / Episode | LinkedIn Story | Active VMs | Est. RAM |
|---|---|---|---|
| **Ep 01 — Edge** | Dual-ISP + OPNsense Failover, LB 70/30, SLA, eBGP | `ISP1`, `ISP2`, `OPNsense-EDGE` | **~2.0 GB** |
| **Ep 02 — Firewall** | FortiGate 3-Zone NGFW (Edge / LAN / DMZ + VIP) | `OPNsense-EDGE`, `FGT-FW01`, `SRV-WEB-AI` | **~4.5 GB** |
| **Ep 03 — Cisco Core** | Cisco Router + 2× Switches (OSPF, ROAS, LACP, RSTP, DAI, DHCP Relay) | `FGT-FW01`, `R-CORE-01`, `SW-CORE-01`, `SW-ACCESS-01` | **~2.5 GB** |
| **Ep 04 — Windows & PXE** | Windows Server 2022 (AD, DNS, DHCP, GPO, AD CS) + **WDS Mass Install Win10 LTSC** | `R-CORE-01`, `SW-CORE-01`, `SW-ACCESS-01`, `WIN-DC01`, `WIN10-CLIENT` | **~7.0 GB** |
| **Ep 05 — App, AI, NOC & NAS** | Debian Web App + Voice AI, Checkmk NOC, **n8n** Webhooks & NAS 3-2-1 Backups | `FGT-FW01`, `R-CORE-01`, `SW-CORE-01`, `SRV-WEB-AI`, `MON-01`, `AUTO-N8N-01`, `NAS-01` | **~6.5 GB** |
| **Ep 06 — Red vs. Blue** | Kali Pentest (ARP Spoof, Responder, Web/SSH) → Hardening Block + **n8n SOC Auto-Alert** | `FGT-FW01`, `R-CORE-01`, `SW-CORE-01`, `SW-ACCESS-01`, Target (`WIN-DC01`/`SRV-WEB-AI`), `AUTO-N8N-01`, `KALI-01` | **~8.0 GB** |
