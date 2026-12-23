# Real Throughput Benchmark: Direct vs Cisco `IOSv` / `IOSvL2`

Measured in GNS3 project `testing` on the **exact same laptop** (`Debian 13` ↔ `Debian 13`, 10-second TCP `iperf3`, single stream):

| Forwarding Path | `iperf3` Receiver Bitrate | Retransmits | Avg Ping RTT | Notes |
| :--- | :---: | :---: | :---: | :--- |
| **Direct (`enp2s0` ↔ `enp2s0`)** | **`6.08 Gbits/sec`** | `218` | `0.357 ms` | Proves host hardware & QEMU KVM are fast |
| **Through Cisco `IOSv 15.9` (`R1`)** | **`2.31 Mbits/sec`** | `580` | `0.476 ms` | Hardcoded ~2 Mbps software data-plane cap |
| **Through Cisco `IOSvL2 20200929`** | **`2.20 Mbits/sec`** | `328` | `0.689 ms` | Hardcoded ~2 Mbps software data-plane cap |

## Key Engineering Takeaway
- Giving `IOSv` extra RAM/vCPUs does **not** raise throughput — the bottleneck is the image's intentional software forwarding cap (over **2,600× slower** than a direct KVM link).
- `IOSv` / `IOSvL2` remain ideal for **control-plane labs** (`OSPF`, `HSRPv2`, `LACP`, `Rapid-PVST+`, `VTP`, `SNMPv3`, `SSHv2`).
- For **high-throughput VM/data-plane testing**, use uncapped virtual appliances like **OPNsense**, **VyOS / FRRouting**, **Open vSwitch (OVS)**, or **Arista vEOS**.
