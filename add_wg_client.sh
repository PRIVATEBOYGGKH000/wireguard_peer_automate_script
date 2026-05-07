#!/bin/bash
umask 077

# ===== CONFIG =====
WG_DIR="/etc/wireguard"
CLIENT_DIR="$WG_DIR/Client"
SERVER_CONF="$WG_DIR/wg0.conf"
SERVER_PUB_KEY=$(wg show wg0 public-key)
SERVER_ENDPOINT="yourdomain.site:51820"
DNS="1.1.1.1"

BASE_IP="10.0.0"
START_IP=2

# ===== INPUT =====
USERNAME="$1"

if [ -z "$USERNAME" ]; then
  echo "Usage: $0 telegram_username (without @)"
  exit 1
fi

CLIENT_NAME="@${USERNAME}"
CLIENT_PATH="$CLIENT_DIR/$CLIENT_NAME"

mkdir -p "$CLIENT_PATH"

# ===== FIND NEXT AVAILABLE IP =====
USED_IPS=$(grep AllowedIPs $SERVER_CONF | awk -F'[./]' '{print $4}')
CLIENT_IP=$START_IP

while echo "$USED_IPS" | grep -q "^$CLIENT_IP$"; do
  CLIENT_IP=$((CLIENT_IP + 1))
done

CLIENT_ADDRESS="$BASE_IP.$CLIENT_IP/32"

# ===== GENERATE KEYS =====
wg genkey | tee "$CLIENT_PATH/${CLIENT_NAME}_private.key" | wg pubkey > "$CLIENT_PATH/${CLIENT_NAME}_public.key"
wg genpsk > "$CLIENT_PATH/${CLIENT_NAME}_psk.key"

CLIENT_PRIVATE_KEY=$(cat "$CLIENT_PATH/${CLIENT_NAME}_private.key")
CLIENT_PUBLIC_KEY=$(cat "$CLIENT_PATH/${CLIENT_NAME}_public.key")
CLIENT_PSK=$(cat "$CLIENT_PATH/${CLIENT_NAME}_psk.key")

# ===== CREATE CLIENT CONFIG =====
CLIENT_CONF="$CLIENT_PATH/${CLIENT_NAME}.conf"

cat > "$CLIENT_CONF" <<EOF
[Interface]
PrivateKey = $CLIENT_PRIVATE_KEY
Address = $CLIENT_ADDRESS
DNS = $DNS
MTU = 1380

[Peer]
PublicKey = $SERVER_PUB_KEY
PresharedKey = $CLIENT_PSK
Endpoint = $SERVER_ENDPOINT
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
EOF

# ===== ADD PEER TO SERVER CONFIG =====
cat >> "$SERVER_CONF" <<EOF

# $CLIENT_NAME
[Peer]
PublicKey = $CLIENT_PUBLIC_KEY
PresharedKey = $CLIENT_PSK
AllowedIPs = $CLIENT_ADDRESS
EOF

# ===== APPLY WITHOUT RESTART =====
wg set wg0 peer "$CLIENT_PUBLIC_KEY" preshared-key "$CLIENT_PATH/${CLIENT_NAME}_psk.key" allowed-ips "$CLIENT_ADDRESS"

# ===== GENERATE QR CODE =====
QR_FILE="$CLIENT_PATH/${CLIENT_NAME}_qr.png"
qrencode -o "$QR_FILE" < "$CLIENT_CONF"

# ===== OUTPUT =====
echo "=============================="
echo "Client created: $CLIENT_NAME"
echo "IP: $CLIENT_ADDRESS"
echo "Config: $CLIENT_CONF"
echo "Private Key: $CLIENT_PATH/${CLIENT_NAME}_private.key"
echo "Public Key: $CLIENT_PATH/${CLIENT_NAME}_public.key"
echo "PSK: $CLIENT_PATH/${CLIENT_NAME}_psk.key"
echo "QR Code: $QR_FILE"
echo "=============================="