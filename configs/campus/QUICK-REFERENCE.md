# my_company — Quick Reference

## 1. Device Users / Passwords

| Device(s) | Username | Password | Enable / Privilege password |
|---|---|---|---|
| Cisco IOS / IOSvL2 (`R1`, `CORE-SW1`, `CORE-SW2`, `DIST-DC-SW1`, `DIST-CORP-SW1`, `ACC-OFFICE-SW1`, `ACC-WIFI-SW1`, `SW-RD-ENG`, `SW-DEV`, `SW-DMZ`) | `admin` | `<LAB_PASSWORD>` | `<LAB_PASSWORD>` |
| Arista vEOS (`SAN-BACKUP-SW1`) | `admin` | `<LAB_PASSWORD>` | `<LAB_PASSWORD>` |
| OPNsense | `root` | `opnsense` | — |
| MON-1 (Debian / Checkmk) | `root` | `<LAB_PASSWORD>` | — |

## 2. IP Address Ranges and Masks

| VLAN / Link | Network | Mask | Gateway / Notes |
|---|---|---|---|
| VLAN 10 `IT_MGMT` | `10.10.20.0/24` | `255.255.255.0` | HSRP VIP `10.10.20.254` (`.1` / `.11`); `SAN-BACKUP-SW1` `.3`, `MON-1` `.50` |
| VLAN 20 `SERVERS_DC` | `10.10.21.0/24` | `255.255.255.0` | HSRP VIP `10.10.21.254` |
| VLAN 30 `EXEC_FIN_HR` | `10.10.30.0/24` | `255.255.255.0` | HSRP VIP `10.10.30.254` |
| VLAN 35 `SALES_MKTG` | `10.10.35.0/24` | `255.255.255.0` | HSRP VIP `10.10.35.254` |
| VLAN 40 `CAD` | `10.10.40.0/24` | `255.255.255.0` | HSRP VIP `10.10.40.254` |
| VLAN 50 `ELEC_BMS` | `10.10.50.0/24` | `255.255.255.0` | HSRP VIP `10.10.50.254` |
| VLAN 60 `DEV` | `10.10.60.0/24` | `255.255.255.0` | HSRP VIP `10.10.60.254` |
| VLAN 70 `QA` | `10.10.70.0/24` | `255.255.255.0` | HSRP VIP `10.10.70.254` |
| R1 ↔ CORE-SW1 (`/30` P2P) | `10.10.0.0/30` | `255.255.255.252` | `R1 Gi0/1 .1`, `CORE-SW1 Gi0/0 .2` |
| R1 ↔ CORE-SW2 (`/30` P2P) | `10.10.0.4/30` | `255.255.255.252` | `R1 Gi0/2 .5`, `CORE-SW2 Gi0/0 .6` |
| OPNsense ↔ R1 transit | `10.10.10.0/24` | `255.255.255.0` | `OPNsense vtnet2 .1`, `R1 Gi0/0 .2` |
| ISP1 (WAN) | `192.168.122.0/24` | `255.255.255.0` | `OPNsense vtnet0 .10`, gateway `.1` |
| ISP2 (WAN2) | `192.168.123.0/24` | `255.255.255.0` | `OPNsense vtnet1 .20`, gateway `.1` |
| Loopbacks | `10.10.255.1/32`, `.2/32`, `.3/32` | `255.255.255.255` | `R1`, `CORE-SW1`, `CORE-SW2` |

DHCP pools on `CORE-SW1`: `.50–.250` per VLAN, default-router `.254`, DNS `10.10.21.10` + `8.8.8.8`.

## 3. Technologies Used

- **Layer 2:** 802.1Q trunks (minimal allowed VLAN lists), DTP on Cisco trunks, VTP transparent (`MY_COMPANY`), local VLAN DB on Arista, Rapid-PVST+ with per-VLAN root split, PortFast, BPDU Guard, Loop Guard, Root Guard, unused ports shutdown, access-only endpoint ports.
- **Redundancy:** HSRPv2 on 8 core SVIs (VIP `.254`, timers `1 3`, MD5 auth), LACP EtherChannel `Po1` (2 × 1 Gbps L2 trunk between `CORE-SW1`/`CORE-SW2`, `src-dst-ip` load balancing), dual-WAN gateway group `WAN_LB` (round-robin load balancing + failover).
- **Routing:** OSPF area 0 (P2P `/30` core-to-R1 links with ECMP, `default-information originate always` on R1), FRR OSPF on OPNsense, static default routes on R1, OPNsense, and `SAN-BACKUP-SW1`.
- **Edge / Services:** Dual-WAN outbound NAT, DHCP server (8 IOS pools on `CORE-SW1`), SSHv2, SNMPv2c (`<SNMP_COMMUNITY>`) + SNMPv3 (`NOC_RO`, user `admin`), NTP, syslog → `10.10.20.100`, CDP/LLDP.
- **No VPN** configured; **no ACLs** configured.
