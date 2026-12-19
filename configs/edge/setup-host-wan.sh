#!/usr/bin/env bash
set -euo pipefail

# Host Dual-ISP TAP + NAT setup for GNS3 project "e bikes"
# ISP1 (tap-wan1): 192.168.201.1/24  (OPNsense-EDGE vtnet0 = 192.168.201.10/24)
# ISP2 (tap-wan2): 192.168.202.1/24  (OPNsense-EDGE vtnet1 = 192.168.202.20/24)

OWNER_USER="${SUDO_USER:-diib}"
UPLINK_IF="$(ip route show default | awk '/default/ {print $5; exit}')"

if [[ -z "${UPLINK_IF}" ]]; then
    echo "ERROR: Could not detect default internet uplink interface." >&2
    exit 1
fi

echo "Using internet uplink interface: ${UPLINK_IF} (TAP owner: ${OWNER_USER})"

setup_tap() {
    local dev="$1"
    local cidr="$2"
    if ! ip link show "${dev}" >/dev/null 2>&1; then
        ip tuntap add dev "${dev}" mode tap user "${OWNER_USER}"
    fi
    ip addr replace "${cidr}" dev "${dev}"
    ip link set dev "${dev}" up
}

setup_tap tap-wan1 192.168.201.1/24
setup_tap tap-wan2 192.168.202.1/24

# Optional bootstrap IP for first-boot SSH into cloned OPNsense disk (safe to remove after re-IP)
if [[ "${1:-}" == "--bootstrap" ]]; then
    ip addr replace 192.168.123.1/24 dev tap-wan2
    echo "Added temporary bootstrap IP 192.168.123.1/24 on tap-wan2"
fi

# Enable IPv4 forwarding
sysctl -w net.ipv4.ip_forward=1 >/dev/null

# Idempotent NAT MASQUERADE + FORWARD rules for both WAN subnets
for subnet in 192.168.201.0/24 192.168.202.0/24; do
    iptables -t nat -C POSTROUTING -s "${subnet}" -o "${UPLINK_IF}" -j MASQUERADE 2>/dev/null \
        || iptables -t nat -A POSTROUTING -s "${subnet}" -o "${UPLINK_IF}" -j MASQUERADE
done

for dev in tap-wan1 tap-wan2; do
    iptables -C INPUT -i "${dev}" -j ACCEPT 2>/dev/null \
        || iptables -I INPUT 1 -i "${dev}" -j ACCEPT
    iptables -C FORWARD -i "${dev}" -o "${UPLINK_IF}" -j ACCEPT 2>/dev/null \
        || iptables -I FORWARD 1 -i "${dev}" -o "${UPLINK_IF}" -j ACCEPT
    iptables -C FORWARD -i "${UPLINK_IF}" -o "${dev}" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT 2>/dev/null \
        || iptables -I FORWARD 1 -i "${UPLINK_IF}" -o "${dev}" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
done

echo "Done! Current TAP interfaces:"
ip -br addr show tap-wan1 tap-wan2
