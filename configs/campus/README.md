# `my_company` — Final Device Configurations (L3 Core Architecture)

Paste-ready CLI configs for the 12 in-scope network devices of GNS3 project `my_company`.
All configs are clean rebuilds (wipe first, then paste), with uniform credentials and services.

Architecture applied: **L3 core pair with HSRPv2 SVIs**, **`/30` OSPF point-to-point links to `R1`**, **VTP transparent + Ansible-driven VLAN database** (VTP v3 alternative documented), **LACP `Po1` core peer**, and STP root/HSRP active load-balancing on the dual-homed access uplinks.

| File | Platform | Role | Management IP |
|---|---|---|---|
| [DIST-DC-SW1.cfg](DIST-DC-SW1.cfg) | Cisco IOSvL2 15.2 | Data Center distribution (MON-1, Servers, SAN) | `10.10.20.2/24` |
| [DIST-CORP-SW1.cfg](DIST-CORP-SW1.cfg) | Cisco IOSvL2 15.2 | Corporate distribution (Office + Wi-Fi) | `10.10.20.4/24` |
| [ACC-OFFICE-SW1.cfg](ACC-OFFICE-SW1.cfg) | Cisco IOSvL2 15.2 | Office access (Exec/Fin/HR + Sales/Mktg) | `10.10.20.5/24` |
| [ACC-WIFI-SW1.cfg](ACC-WIFI-SW1.cfg) | Cisco IOSvL2 15.2 | Corporate + Guest Wi-Fi access | `10.10.20.6/24` |
| [SW-RD-ENG.cfg](SW-RD-ENG.cfg) | Cisco IOSvL2 15.2 | R&D access (CAD, ELEC/BMS, QA) | `10.10.20.7/24` |
| [SW-DEV.cfg](SW-DEV.cfg) | Cisco IOSvL2 15.2 | Software/Firmware Dev access | `10.10.20.8/24` |
| [SW-DMZ.cfg](SW-DMZ.cfg) | Cisco IOSvL2 15.2 | DMZ access (behind FortiGate) | `10.10.20.9/24` |
| [SAN-BACKUP-SW1.cfg](SAN-BACKUP-SW1.cfg) | Arista vEOS 4.29.2F | Storage/backup switch (`WindowsServer2022-Backup`) | `10.10.20.3/24` |
| [CORE-SW1.cfg](CORE-SW1.cfg) | Cisco IOSvL2 15.2 | **L3 core #1**: 8 SVIs + HSRPv2, `/30` OSPF, DHCP server, LACP `Po1` | `10.10.20.1/24`, `Lo0 10.10.255.2/32` |
| [CORE-SW2.cfg](CORE-SW2.cfg) | Cisco IOSvL2 15.2 | **L3 core #2**: 8 SVIs + HSRPv2, `/30` OSPF, LACP `Po1` | `10.10.20.11/24`, `Lo0 10.10.255.3/32` |
| [R1.cfg](R1.cfg) | Cisco IOSv 15.9 | **Pure L3 edge**: dual `/30` OSPF P2P to cores + transit to OPNsense | `Lo0 10.10.255.1/32` |
| [OPNsense.txt](OPNsense.txt) | OPNsense 26.7 | Dual-WAN ISP1/ISP2 LB + failover, OSPF to R1, SNMP | `10.10.10.1/24` |

**Not touched (as requested):** `BRANCH-R1`, `BRANCH-SW1`, `FW-INT-FGT`, PCs, servers, clouds.
**No ACLs** are configured yet (as requested).

---

## 1. Apply Order (important)

1. **`DIST-DC-SW1` first** — as requested. Because VTP is transparent, no core/VTP-primary bootstrap is needed: every switch carries its own identical 8-VLAN DB.
2. `DIST-CORP-SW1`, `ACC-OFFICE-SW1`, `ACC-WIFI-SW1`, `SW-RD-ENG`, `SW-DEV`, `SW-DMZ` (any order).
3. `SAN-BACKUP-SW1` (Arista, local VLANs — no VTP).
4. `CORE-SW1` (L3 SVI/HSRP/OSPF/DHCP, LACP `Po1`).
5. `CORE-SW2` (`Po1` bundles with `CORE-SW1`; HSRP + OSPF neighbours come up).
6. `R1` (no subinterfaces, no HSRP, no DHCP — just the two `/30` OSPF links and OPNsense transit).
7. `OPNsense` (runbook in `OPNsense.txt`).

Quick reference: [00-wipe-template.txt](00-wipe-template.txt).

Before pasting each Cisco config, wipe it completely:

```text
enable
terminal length 0
write erase
delete flash:vlan.dat       ! confirm if prompted; "File not found" is OK
delete flash0:vlan.dat      ! confirm if prompted; "File not found" is OK
reload                      ! confirm
```

After `Press RETURN to get started!` / `Switch>`, paste the corresponding `.cfg` file.
The configs already include `no logging console` at the top so syslog cannot interleave with pasted CLI, and `write memory` at the end.

For `SAN-BACKUP-SW1` (Arista EOS): `enable` → `write erase` → `reload` → `configure terminal` → paste `SAN-BACKUP-SW1.cfg`.

> **Tip from this lab:** GNS3's `console` tool sends LF and stalls on Cisco `--More--` paging. Pasting via the GNS3 console's native telnet port (CR line endings) with `terminal length 0` first is reliable.

---

## 2. VLAN / Room / Role / Port Plan (8 VLANs)

| VLAN | Name | Subnet | HSRP Gateway (CORE-SW1 / CORE-SW2 SVIs) | HSRP Active | Rooms / Roles / Endpoints |
|---|---|---|---|---|---|
| 10 | `IT_MGMT` | `10.10.20.0/24` | `10.10.20.254` (`.1` / `.11`) | `CORE-SW1` | Management SVIs on every switch; `MON-1` (`DIST-DC-SW1 Gi0/1`) |
| 20 | `SERVERS_DC` | `10.10.21.0/24` | `10.10.21.254` (`.1` / `.11`) | `CORE-SW1` | Server Room: `WindowsServer2022-1` (`DIST-DC-SW1 Gi1/1`), `WindowsServer2022-Backup` (`SAN-BACKUP-SW1 Et4`) |
| 30 | `EXEC_FIN_HR` | `10.10.30.0/24` | `10.10.30.254` (`.1` / `.11`) | `CORE-SW2` | Executive/Finance/HR: `EXEC-PC1..4` (`ACC-OFFICE-SW1`), `WIFI-CORP-CLIENT` (`ACC-WIFI-SW1 Gi0/1`) |
| 35 | `SALES_MKTG` | `10.10.35.0/24` | `10.10.35.254` (`.1` / `.11`) | `CORE-SW1` | Sales/Marketing/Support: `SALES-PC1..4` (`ACC-OFFICE-SW1`), `WIFI-GUEST-CLIENT` (`ACC-WIFI-SW1 Gi0/2`) |
| 40 | `CAD` | `10.10.40.0/24` | `10.10.40.254` (`.1` / `.11`) | `CORE-SW2` | R&D Chassis CAD: `CAD-PC1..4` (`SW-RD-ENG`) |
| 50 | `ELEC_BMS` | `10.10.50.0/24` | `10.10.50.254` (`.1` / `.11`) | `CORE-SW1` | R&D Electrical/BMS: `ELEC-PC1..4` (`SW-RD-ENG`) |
| 60 | `DEV` | `10.10.60.0/24` | `10.10.60.254` (`.1` / `.11`) | `CORE-SW2` | Firmware/Software Dev: `DEV-PC1..4` (`SW-DEV`) |
| 70 | `QA` | `10.10.70.0/24` | `10.10.70.254` (`.1` / `.11`) | `CORE-SW1` | QA / Dyno / Battery Safety: `QA-PC1..4` (`SW-RD-ENG`) |

VLANs from the IPAM plan **intentionally not provisioned yet**: `110 VoIP`, `120 Corp Wi-Fi`, `130 Guest Wi-Fi`, `140 Storage/Backup`, `150 DMZ`, `200 Branch`. They are documented in `my_company/docs/ipam-plan.json` for the next phase.

### Trunk / Access / EtherChannel / VTP / DTP / STP Rules Applied

- **Every switch-to-switch, switch-to-router, and switch-to-firewall link is an 802.1Q trunk**, with an explicit minimal `switchport trunk allowed vlan` list (not `all`).
- **Every endpoint port is `switchport mode access` only**, with `portfast`, `bpduguard`, and broadcast storm-control; unused ports are `shutdown`.
- **DTP** stays enabled on Cisco trunk uplinks (no `switchport nonegotiate`); verify with `show dtp interface`.
- **VTP:** `vtp domain MY_COMPANY`, `vtp mode transparent` on all Cisco switches — no VTP propagation (no wrong-revision VLAN wipe). All 8 VLANs are defined locally on every switch and enforced by [ansible/vlans.yml](ansible/vlans.yml). A VTP **v3** alternative (`vtp version 3`, `vtp primary` on `CORE-SW1`) is included in that playbook as comments; in this IOSvL2 lab, transparent + Ansible is deterministic. Arista uses local VLAN definitions.
- **EtherChannel:** LACP `Po1` (`channel-group 1 mode active`, `port-channel load-balance src-dst-ip`) on `CORE-SW1 Gi0/1-2` ↔ `CORE-SW2 Gi0/1-2` — the only parallel-link pair in the topology. `Po1` is an **L2 trunk carrying all 8 VLANs** (HSRP hellos and inter-core L2 forwarding need it on IOSvL2). `lacp rate fast` is not supported by IOSvL2; production hardware should enable it.
- **Spanning tree:** Rapid-PVST+, `loopguard default`, `portfast default`, `bpduguard default`, `root guard` on core downlinks. STP root is **split per VLAN** and aligned with the HSRP active gateway (`CORE-SW1`: 10/20/35/50/70; `CORE-SW2`: 30/40/60), so both downstream uplinks actively forward traffic instead of one being permanently blocked.

### L3 Core, OSPF & DHCP

- `CORE-SW1` and `CORE-SW2` each have **8 SVIs with HSRPv2** (VIP = `<subnet>.254`, timers `1 3`, MD5 auth `<LAB_PASSWORD>`). Physical SVI IPs are `.1` on `CORE-SW1` and `.11` on `CORE-SW2`. **Lab limitation:** IOSvL2 `standby <grp> track` accepts only tracked object numbers (`track` supports `list`/`stub-object`, not interface state), so `standby <grp> track GigabitEthernet0/0 20` is commented in the configs; add it on production gear so a lost R1 link moves the active gateway.
- **`/30` OSPF area 0 point-to-point links to `R1`** (from `ipam-plan.json`):

| Link | R1 side | Core side |
|---|---|---|
| `10.10.0.0/30` | `R1 Gi0/1` `.1` | `CORE-SW1 Gi0/0` (routed port, `no switchport`) `.2` |
| `10.10.0.4/30` | `R1 Gi0/2` `.5` | `CORE-SW2 Gi0/0` (routed port, `no switchport`) `.6` |
| `10.10.10.0/24` | `R1 Gi0/0` `.2` | OPNsense `vtnet2` `.1` |
| Loopbacks | `R1 Lo0 10.10.255.1/32` | `CORE-SW1 Lo0 .2`, `CORE-SW2 Lo0 .3` |

  Both cores advertise their 8 VLAN subnets into area 0 → `R1` has **two equal-cost paths (ECMP)** to every VLAN; `R1` injects `default-information originate always` toward the cores and learns `10.10.10.0/24` from OPNsense (FRR OSPF). `10.10.0.8/30` (`CORE-SW1`↔`CORE-SW2`) is reserved for future use; the core peer is currently the L2 `Po1` trunk.
- **`R1` is pure L3** — no 802.1Q subinterfaces, no HSRP, no DHCP pools, no trunk ports.
- **DHCP:** `CORE-SW1` runs the 8 IOS DHCP pools (`default-router <subnet>.254`, DNS `10.10.21.10 8.8.8.8`, excluded `.1–.49` / `.251–.255`, lease 7 days). Production migration: disable `service dhcp` + pools on `CORE-SW1` and add `ip helper-address 10.10.21.10` to all 8 SVIs on both cores once Windows AD/DHCP is up.

### Shared Services (every device)

- SSHv2 only (`transport input ssh`, `login local`), user `admin` / `<LAB_PASSWORD>`, enable `<LAB_PASSWORD>`.
- SNMPv2c RO `<SNMP_COMMUNITY>` (plus `<LAB_PASSWORD>` RO) and SNMPv3 group `NOC_RO` / user `admin` (SHA `<LAB_PASSWORD>`, AES `<LAB_PASSWORD>`), host `10.10.20.100` (`MON-1`).
- Syslog to `10.10.20.100`, NTP `10.10.21.10 prefer` + `192.168.122.1`, UTC timestamps, CDP/LLDP.

### Lab Limitation vs. Requested MLAG / vPC / Stacked Cores

Cisco IOSvL2 (vIOS-L2 15.2) **cannot form a VSS, StackWise stack, or MLAG/vPC peer**. True MLAG/vPC requires Nexus (vPC) or Catalyst 9000 with StackWise Virtual / dual-active detection, or Arista MLAG on vEOS pairs. In this lab:

- Inter-VLAN gateway redundancy is delivered by **HSRPv2 on the L3 cores** plus **ECMP `/30` OSPF uplinks to `R1`** (no STP dependence on the core-to-R1 paths).
- Downstream dual-homed switches (`DIST-DC-SW1`, `SAN-BACKUP-SW1`, `DIST-CORP-SW1`) still have **two independent L2 trunks to the two cores**, so one uplink per VLAN is STP-blocked and failover still relies on Rapid-PVST+ convergence (~seconds). The per-VLAN root/HSRP split makes both uplinks carry traffic in steady state, but this is **not** MLAG.
- **Production equivalent:** replace the L2 `Po1` core peer with a stacked/VSS/StackWise Virtual pair or Nexus vPC / Arista MLAG pair, then bundle each downstream switch's two uplinks into a **single LACP port-channel across the MLAG peer** (or move to L3 routed access / EVPN VXLAN, which removes STP from the fabric entirely).

---

## 3. What to Add to Make This Production-Grade ("Real Engineer" Checklist)

The configs above are a clean **CCNP-grade lab baseline** implementing the requested architecture. Below is what a network engineer would layer on for a real deployment, ordered by impact.

### Tier 1 — High-value hardening (do next, easy to add)

1. **Restrict management access to VLAN 10 only.** Today any host that can route to a switch SVI can try SSH/SNMP:
   ```text
   ip access-list standard MGMT-ONLY
    permit 10.10.20.0 0.0.0.255
   line vty 0 4
    access-class MGMT-ONLY in
   snmp-server community <SNMP_COMMUNITY> RO MGMT-ONLY
   snmp-server host 10.10.20.100 version 2c <SNMP_COMMUNITY>
   ```
   On `CORE-SW1`/`CORE-SW2`, also apply `ip access-list` on the SVI or use a management VRF. On OPNsense: bind SNMP to LAN and allow UDP 161 only from `10.10.20.100`.
2. **Prefer SNMPv3 `authPriv` only; drop SNMPv2c and the `<LAB_PASSWORD>` community** once MON-1 is configured for v3 (v2c is kept here for lab simplicity / Checkmk quick setup).
3. **Use SSH key authentication + centralized AAA (TACACS+/RADIUS)** instead of local `admin/<LAB_PASSWORD>`; add `aaa new-model`, TACACS servers, and per-user privilege levels, keeping a break-glass local account with `algorithm-type scrypt`. Add `login block-for 120 attempts 5 within 60`.
4. **Port security on endpoint access ports** (MAC count 2–3, `sticky`, `violation restrict`) plus `errdisable recovery cause psecure-violation` and `errdisable recovery interval 300`.
5. **DHCP snooping + Dynamic ARP Inspection + IP Source Guard** on all access switches, with `ip dhcp snooping trust` only on trunk uplinks toward the cores. This kills rogue-DHCP and ARP spoofing in the office/R&D VLANs.
6. **Disable unused services and add config change logging:**
   ```text
   no ip http server
   no ip http secure-server
   no service pad
   no ip source-route
   banner motd #Authorized access only - my_company NOC#
   archive
    log config
     logging enable
     notify syslog contenttype plaintext
     hidekeys
   ```
7. **Source-interface for syslog/SNMP/NTP** (`logging source-interface Vlan10`, `snmp-server trap-source Vlan10`, `ntp source Vlan10`) so monitoring sees a stable management IP.
8. **UDLD aggressive** on fibre uplinks (when real optics replace the lab e1000 NICs); `root guard` on core downlinks is already included.

### Tier 2 — Architecture improvements (design-level)

1. **True dual-homing without STP (MLAG/vPC or stacked cores)** — *the remaining gap in the current lab design.* On Catalyst 9500/9300 StackWise Virtual or Nexus 9000 vPC (or Arista MLAG), bundle each downstream switch's two uplinks into one port-channel across the pair (`mlag 1` / `vpc 1`), so no upstream port is STP-blocked and link failure is sub-second. Alternative: L3 routed access with OSPF/BFD on every access switch (no L2 trunks, no STP at all). IOSvL2 cannot emulate this, which is why `Po1` + per-VLAN STP root/HSRP split is the lab equivalent.
2. **Move DHCP off `CORE-SW1` IOS pools to Windows AD/DHCP (`10.10.21.10`)** with `ip helper-address` on all 8 core SVIs, plus DHCP failover/HA between two AD servers. Today a `CORE-SW1` outage also removes DHCP.
3. **Replace VTP transparent + Ansible with VTP v3 (or keep Ansible and disable VTP entirely)** — VTP v3 adds primary-server election, hidden/secret password, and extended VLANs; `vtp mode off` removes VTP processing completely on Catalyst platforms that support it. Both are already documented in [ansible/vlans.yml](ansible/vlans.yml).
4. **Turn off DTP on endpoint ports and trunks to non-Cisco devices** (`switchport nonegotiate`) once the lab requirement to run DTP is lifted, to avoid VLAN-hopping / negotiation surprises. Here DTP is intentionally left on.
5. **Dedicated out-of-band management VRF / mgmt port** (`vrf instance MGMT`, `ip route vrf MGMT ...`) so management traffic never shares a data plane with users.
6. **QoS trust boundary:** `mls qos` / `auto qos voip cisco-phone` on access, DSCP EF (46) for VoIP (future VLAN 110), strict-priority queue on uplinks, and `trust dscp` only on trunk ports.
7. **First-hop redundancy + fast convergence tuning:** HSRP `timers 1 3` are already configured; on production gear add `standby <grp> track GigabitEthernet0/0 20` (IOSvL2 lacks interface tracking), **BFD on OSPF** (`bfd interval 50 min_rx 50 multiplier 3`, `router ospf 1` → `bfd all-interfaces`), tune HSRP `track` to also watch `Po1`/peer core, and consider HSRP object tracking of the OPNsense next-hop.
8. **Use the reserved `/30` links** (`10.10.0.8/30` core-to-core for L3 peer/OSPF, `10.10.0.12/30` and `10.10.0.16/30` to `FW-INT-FGT`) to make the firewall path routed rather than a VLAN-10-only trunk.
9. **Add the remaining VLANs from the IPAM plan** (`110`, `120`, `130`, `140`, `150`, `200`) when their endpoints exist, with `ip helper-address 10.10.21.10`.

### Tier 3 — Security segmentation & visibility (when ACLs are allowed)

1. **Inter-VLAN ACLs / zone firewalls** per `network-design.md`: deny Corporate → R&D/Dev, Guest → RFC1918, DMZ → internal; allow IT Mgmt (`V10`) → all devices for SSH/SNMP/syslog only. Apply at the L3 core SVIs (or on `FW-INT-FGT` for firewalled VLANs).
2. **802.1X + MAB** (FreeRADIUS / Cisco ISE) on access ports, with a dead-end/guest VLAN for unauthenticated devices.
3. **NetFlow/IPFIX** (`flow exporter` → `MON-1` or SIEM) and **SNMP traps** for link down, HSRP state change, LACP member loss, and OSPF adjacency changes.
4. **Config compliance & backups:** nightly `show running-config` / `show tech` archive into Git (Ansible `ios_config` + `eos_config`), with drift detection and a documented rollback snapshot before every change window.
5. **Time sync + certificate hygiene:** authenticated NTP, and rotate the lab passwords / SSH host keys before anything leaves the lab.

### Tier 4 — Operational discipline

- Take a **GNS3 snapshot / config backup** before any wipe (a snapshot failed earlier in this session because the project was running — stop nodes or back up `project-files/qemu/<id>/hda_disk.qcow2` first).
- Apply in a controlled order (Section 1), then run the per-file verification commands at the bottom of each `.cfg` and record the results.
- Keep `my_company/docs/ipam-plan.json` as the single source of truth for VLAN/subnet allocation and `/30` backbone links; every port description in these files already names its endpoint.

---

## 4. Quick Acceptance Test Checklist

```text
ACC-OFFICE-SW1# show vlan brief           ! all 8 named VLANs present, ports in 30/35
DIST-DC-SW1# show interfaces status       ! endpoints access VLANs, unused disabled
CORE-SW1# show vtp status                 ! VTP transparent, domain MY_COMPANY
CORE-SW1# show dtp interface              ! DTP operational on trunks
CORE-SW1# show etherchannel summary       ! Po1(SU), Gi0/1-2(P)
CORE-SW1# show interfaces trunk           ! allowed VLAN lists per uplink
CORE-SW1# show spanning-tree summary      ! root primary 10/20/35/50/70, secondary 30/40/60
CORE-SW2# show spanning-tree summary      ! mirrored root split
CORE-SW1# show standby brief              ! 5 active / 3 standby groups, VIP .254
CORE-SW2# show standby brief              ! 3 active / 5 standby groups, VIP .254
CORE-SW1# show ip ospf neighbor           ! FULL with R1 10.10.0.1 (and CORE-SW2 via LAN if enabled)
R1# show ip ospf neighbor                 ! FULL with OPNsense 10.10.10.1, CORE-SW1 .2, CORE-SW2 .6
R1# show ip route ospf                    ! 8 VLAN subnets via 10.10.0.2 and 10.10.0.6 (ECMP)
CORE-SW1# show ip dhcp binding            ! leases for PCs, default-router .254
MON-1 (10.10.20.100): snmpwalk -v2c -c <SNMP_COMMUNITY> <device-ip> 1.3.6.1.2.1.1.1.0
OPNsense: pfctl -sn (dual-WAN NAT), vtysh -c "show ip ospf neighbor"
```
