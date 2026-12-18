#!/bin/bash

# ============================================
#   WiFi Hotspot Auto Setup Script
#   wlan0 = Internet Source
#   wlan1 = USB Adapter (Hotspot)
# ============================================

# --- SETTINGS (Edit these) ---
SSID="MyHotspot"
PASSWORD="change-me-123"   # set your own
HOTSPOT_INTERFACE="wlan1"
INTERNET_INTERFACE="wlan0"
# ------------------------------

echo "======================================"
echo "   WiFi Hotspot Setup Starting..."
echo "======================================"

# Step 1 - Fix wlan0 if stuck in monitor mode
echo "[1/6] Checking wlan0 mode..."
sudo ip link set $HOTSPOT_INTERFACE down
sudo iwconfig $HOTSPOT_INTERFACE mode managed 2>/dev/null
sudo ip link set $HOTSPOT_INTERFACE up
echo "      Done."

# Step 2 - Restart NetworkManager
echo "[2/6] Restarting NetworkManager..."
sudo systemctl restart NetworkManager
sleep 3
echo "      Done."

# Step 3 - wlan1 must already be connected to whatever WiFi you want extended
echo "[3/6] Checking internet connection on $INTERNET_INTERFACE..."
STATE=$(nmcli -t -f DEVICE,STATE dev status | grep "^$INTERNET_INTERFACE" | cut -d: -f2)
if [ "$STATE" != "connected" ]; then
    echo "      ERROR: $INTERNET_INTERFACE is not connected to any WiFi."
    echo "      Connect it first, e.g.: nmcli dev wifi connect \"<SSID>\" password \"<PASSWORD>\" ifname $INTERNET_INTERFACE"
    exit 1
else
    CURRENT_SSID=$(nmcli -t -f active,ssid dev wifi | grep '^yes' | cut -d: -f2)
    echo "      $INTERNET_INTERFACE is connected to \"$CURRENT_SSID\". Extending this connection."
fi

# Step 4 - Make sure wlan0 isn't attached to any WiFi connection
echo "[4/6] Freeing $HOTSPOT_INTERFACE for hotspot use..."
ACTIVE_CONN=$(nmcli -t -f DEVICE,CONNECTION dev status | grep "^$HOTSPOT_INTERFACE:" | cut -d: -f2)
if [ -n "$ACTIVE_CONN" ] && [ "$ACTIVE_CONN" != "--" ]; then
    nmcli con down "$ACTIVE_CONN" 2>/dev/null
fi
sleep 1
echo "      Done."

# Step 5 - Delete old Hotspot profile if exists
echo "[5/6] Cleaning old Hotspot profile..."
nmcli con delete Hotspot 2>/dev/null
sleep 1

# Create fresh Hotspot
echo "      Creating new Hotspot profile..."
nmcli con add type wifi ifname $HOTSPOT_INTERFACE con-name Hotspot autoconnect yes ssid "$SSID"
nmcli con modify Hotspot 802-11-wireless.mode ap \
    802-11-wireless.band bg \
    ipv4.method shared \
    connection.interface-name $HOTSPOT_INTERFACE
nmcli con modify Hotspot wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PASSWORD"
echo "      Done."

# Step 6 - Start Hotspot
echo "[6/6] Starting Hotspot..."
nmcli con up Hotspot
sleep 2

# Step 7 - Allow forwarding through Docker's DOCKER-USER chain
# Docker sets the FORWARD chain's default policy to DROP, which blocks
# hotspot traffic between $HOTSPOT_INTERFACE and $INTERNET_INTERFACE
# unless explicitly allowed here.
echo "Allowing hotspot traffic through Docker's firewall rules..."
sudo iptables -C DOCKER-USER -i $HOTSPOT_INTERFACE -o $INTERNET_INTERFACE -j ACCEPT 2>/dev/null || \
    sudo iptables -I DOCKER-USER -i $HOTSPOT_INTERFACE -o $INTERNET_INTERFACE -j ACCEPT 2>/dev/null
sudo iptables -C DOCKER-USER -i $INTERNET_INTERFACE -o $HOTSPOT_INTERFACE -j ACCEPT 2>/dev/null || \
    sudo iptables -I DOCKER-USER -i $INTERNET_INTERFACE -o $HOTSPOT_INTERFACE -j ACCEPT 2>/dev/null
echo "      Done."

# Final Status
echo ""
echo "======================================"
echo "         HOTSPOT STATUS"
echo "======================================"
nmcli device status
echo ""
echo "  SSID     : $SSID"
echo "  Password : $PASSWORD"
echo "  Interface: $HOTSPOT_INTERFACE"
echo "======================================"
echo ""

# Test internet
echo "Testing internet connection..."
ping -c 2 -I $INTERNET_INTERFACE 8.8.8.8 > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "  Internet : WORKING ✓"
else
    echo "  Internet : FAILED ✗ (check wlan1 connection)"
fi
echo "======================================"
