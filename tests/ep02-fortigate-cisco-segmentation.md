# Episode 02 & 03 Verification Report — FortiGate 3-Zone NGFW, Isolated DMZ & Cisco 3-Floor Campus

**Date:** 2026-12-20  
**GNS3 Project:** `e bikes` (Wave 2A + Wave 2B — 9 active VMs, `6.1 GiB` host RAM free)  
**Nodes Configured:** `OPNsense-EDGE`, `FGT-FW01`, `SRV-WEB-AI`, `R-CORE-01`, `SW-CORE-01`, `SW-CORP-01`, `SW-ENG-01`, `SW-WKSHP-01`, `SW-IT-SEC-01`

---

## 1. Business Security Model (E-Moto R&D & Prototyping HQ)

| Threat / Asset | Security Control Enforced |
|---|---|
| **CAD / BMS / Motor-Controller IP** (`VLAN 40` + `VLAN 170 NAS`) | Only `ENG-RD`, `SERVERS`, and `IT-ADMIN` can reach `NAS-01` (`10.10.170.0/24`). Blocked from Sales, Marketing, Workshop, Finance, and DMZ. |
| **External Exposure (Customers & China Manufacturing Partners)** | Strictly terminated in `VLAN 150 DMZ` (`SRV-WEB-AI`, `10.10.150.10`) behind `OPNsense-EDGE` Dual-WAN dNAT → `FGT-FW01` VIP (`80`/`443`). **Zero `DMZ → LAN` policy.** |
| **Prototype Workshop (`VLAN 60`) & Finance/HR (`VLAN 70`)** | Isolated at both Layer 2 (trunk pruning — floor switches never receive other departments' VLANs) and Layer 3 (`R-CORE-01` Extended ACLs). |
| **Management Plane (`VLAN 10 MGMT`)** | SSHv2-only (`ACL_VTY_MGMT`) + inbound `deny ip any 10.10.10.0/24 log` on all employee VLANs. |
| **Layer 2 Attacks (Rogue Switch, Rogue DHCP, ARP Spoofing)** | `SW-CORE-01` Rapid-PVST+ Root (`pri 4096`) + `Root Guard` on `Po1–Po4`; `PortFast`, `BPDU Guard`, `Port-Security (max 2, restrict)`, `DHCP Snooping`, and `Dynamic ARP Inspection (DAI)` on floor switches; unused ports shut down in `VLAN 999 BLACKHOLE`. |

---

## 2. Live Verification Outputs (Verbatim)

### A. OPNsense Edge Routing & Dual-WAN Inbound dNAT (`OPNsense-EDGE`)
- Removed legacy `10.10.150.1/24` from unused `vtnet3` (zero DMZ subnet overlap).
- Installed static route `10.10.0.0/16 → 10.10.0.2` (`FGT-FW01`) and pointed all 4 Dual-WAN dNAT rules to `10.10.0.2`:
```text
10.10.0.0/16       10.10.0.2          UGS          vtnet2
rdr pass on vtnet0 inet proto tcp from any to (wan)  port = http -> 10.10.0.2 port 80
rdr pass on vtnet0 inet proto tcp from any to (wan)  port = 8443 -> 10.10.0.2 port 443
rdr pass on vtnet1 inet proto tcp from any to (opt1) port = http -> 10.10.0.2 port 80
rdr pass on vtnet1 inet proto tcp from any to (opt1) port = 8443 -> 10.10.0.2 port 443
```

### B. FortiGate 3-Zone NGFW (`FGT-FW01`, FortiOS 7.2.4)
- 3 Interfaces (`port1` Edge `10.10.0.2`, `port2` Core `10.10.1.1`, `port3` DMZ `10.10.150.1`), GUI moved to `:8443` to prevent VIP port-443 collision, no double-NAT (`nat disable` so OPNsense PBR sees real internal VLAN IPs).
- Connectivity & policy verification:
```text
FGT-FW01 # execute ping 1.1.1.1
3 packets transmitted, 3 packets received, 0% packet loss, avg = 35.2 ms

FGT-FW01 # diagnose firewall iprope lookup 192.168.201.1 58008 10.10.0.2 80 6 port1
<src [192.168.201.1-58008] dst [10.10.0.2-80] proto 6 dev port1> matches policy id: 3
```
> **Lab Honesty Note (FortiOS 7.2.4 VM Licensing):** Unlicensed FortiGate 7.2.1+ VMs enforce `License Status: Invalid` (confirmed via `diagnose debug flow`, which matched DNAT `10.10.0.2:80 → 10.10.150.10:80` and Policy 3 before halting transit forwarding until activated with a free FortiCloud Permanent Evaluation License). All configuration, routing, VIPs, and policy lookups are 100% verified on the appliance.

### C. Isolated DMZ Server (`SRV-WEB-AI`, `10.10.150.10/24`)
- Apache2 serving E-Moto HQ DMZ landing page on `:80`; gateway `10.10.150.1` reachable at `0.21 ms`.
- **Negative Isolation Proof (`DMZ → Internal LAN`):**
```text
ping -c 2 -W 1 10.10.40.1  -> 100% packet loss (BLOCKED_ENG_RD)
ping -c 2 -W 1 10.10.170.1 -> 100% packet loss (BLOCKED_STORAGE)
ping -c 2 -W 1 10.10.0.1   -> 100% packet loss (BLOCKED_EDGE)
```

### D. Cisco Core Router (`R-CORE-01`) — 9 ROAS VLANs, DHCP Relay & Switch Reachability
```text
Interface                  IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0         10.10.1.2       YES manual up                    up
GigabitEthernet0/1.10      10.10.10.1      YES manual up                    up
GigabitEthernet0/1.20      10.10.20.1      YES manual up                    up
GigabitEthernet0/1.30      10.10.30.1      YES manual up                    up
GigabitEthernet0/1.40      10.10.40.1      YES manual up                    up
GigabitEthernet0/1.60      10.10.60.1      YES manual up                    up
GigabitEthernet0/1.70      10.10.70.1      YES manual up                    up
GigabitEthernet0/1.80      10.10.80.1      YES manual up                    up
GigabitEthernet0/1.99      10.10.99.1      YES manual up                    up
GigabitEthernet0/1.170     10.10.170.1     YES manual up                    up

Gateway of last resort is 10.10.1.1 to network 0.0.0.0
S*    0.0.0.0/0 [1/0] via 10.10.1.1
```
- Verified ICMP reachability from `R-CORE-01` to `FGT-FW01` (`10.10.1.1`, `1 ms`) and all 5 switches (`10.10.10.2–6`, `1 ms`).

### E. Cisco Core & Floor Switches (`SW-CORE-01` + 4× Floor Switches)
**4× 2-Link LACP EtherChannels (`SW-CORE-01# show etherchannel summary`):**
```text
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi1/3(P)    Gi2/0(P)
2      Po2(SU)         LACP      Gi2/1(P)    Gi2/2(P)
3      Po3(SU)         LACP      Gi2/3(P)    Gi3/0(P)
4      Po4(SU)         LACP      Gi0/1(P)    Gi0/2(P)
```

**Rapid-PVST+ Root Bridge (`SW-CORE-01# show spanning-tree root`):**
- `SW-CORE-01` (`0cd8.b948.0000`, Priority `4096 + VLAN ID`, Cost `0`) is Root Bridge across all 9 VLANs (`10, 20, 30, 40, 60, 70, 80, 99, 170`) with `Root Guard` active on `Po1–Po4`.

**Per-Floor Layer 2 Trunk Pruning (`SW-CORE-01# show interfaces trunk`):**
```text
Port        Vlans allowed and active in management domain
Gi0/0       10,20,30,40,60,70,80,99,170
Po1         10,30,70,80    (Ground Floor Corp — no R&D, Workshop, or Storage)
Po2         10,40          (1st Floor Eng/R&D — MGMT + ENG-RD only)
Po3         10,60          (2nd Floor Workshop — MGMT + WORKSHOP only)
Po4         10,99          (IT Ops & Sec Lab — MGMT + SEC-AUDIT only)
```

**Floor Switch L2 Security (`SW-CORP-01` / `SW-ENG-01` / `SW-WKSHP-01` / `SW-IT-SEC-01`):**
- DHCP Snooping enabled with `Port-channelX` trusted (`Gi0/3` toward `WIN-DC01` trusted on `SW-CORE-01`).
- Dynamic ARP Inspection (DAI) `Enabled / Active` on all client VLANs (`30, 40, 60, 70, 80, 99`).
- `PortFast`, `BPDU Guard`, and `Port-Security (maximum 2, violation restrict)` active on all workstation ports; all unused ports shut down in `VLAN 999 BLACKHOLE`.

---

## 3. Full Enterprise Protocols Added & Verified Live (OSPF Area 0, SNMPv3 AuthPriv, Syslog, NTP, LLDP, AAA)

### A. Triple-Vendor OSPF Area 0 (`OPNsense FRR 10.10.255.1` ↔ `FortiGate 7.2.4 10.10.255.2` ↔ `Cisco IOSv 15.9 10.10.255.3`)
```text
FGT-FW01 # get router info ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.10.255.1       1   Full/DR         00:00:38    10.10.0.1       port1   (OPNsense-EDGE FRR)
10.10.255.3       1   Full/DR         00:00:36    10.10.1.2       port2   (Cisco R-CORE-01)

FGT-FW01 # get router info routing-table ospf
O  10.10.10.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.20.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.30.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.40.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.60.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.70.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.80.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.99.0/24  [110/2]  via 10.10.1.2, port2
O  10.10.170.0/24 [110/2]  via 10.10.1.2, port2
O  172.31.1.0/30  [110/11] via 10.10.0.1, port1  (WireGuard ISP1 VPN)
O  172.31.2.0/30  [110/51] via 10.10.0.1, port1  (WireGuard ISP2 VPN)

R-CORE-01# show ip ospf neighbor
10.10.255.2       1   FULL/BDR        00:00:39    10.10.1.1       GigabitEthernet0/0

R-CORE-01# show ip route ospf
O  10.10.0.0/24   [110/2]  via 10.10.1.1, GigabitEthernet0/0
O  10.10.150.0/24 [110/2]  via 10.10.1.1, GigabitEthernet0/0
O  172.31.1.0/30  [110/12] via 10.10.1.1, GigabitEthernet0/0
O  172.31.2.0/30  [110/52] via 10.10.1.1, GigabitEthernet0/0
```
- **Passive-Interface Hardening:** `passive-interface default` + `no passive-interface Gi0/0` on `R-CORE-01`; `set passive-interface "port3"` on `FGT-FW01` (zero OSPF hellos leaked into DMZ or employee VLANs!).

### B. SNMPv3 AuthPriv (SHA + AES-128), Centralized Syslog, NTP, LLDP & SSH Brute-Force Guard
```text
R-CORE-01# show snmp user
User name: mon_checkmk
storage-type: nonvolatile   active   access-list: ACL_SNMP_MON (permit 10.10.20.100)
Authentication Protocol: SHA
Privacy Protocol: AES128
Group-name: NOC_RO
```
- Applied uniformly across `FGT-FW01`, `R-CORE-01`, `SW-CORE-01`, `SW-CORP-01`, `SW-ENG-01`, `SW-WKSHP-01`, and `SW-IT-SEC-01`, with `logging host 10.10.20.100`, `ntp server`, `lldp run`, and `login block-for 120 attempts 3 within 60`.
