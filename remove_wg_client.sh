#!/bin/bash

# Secure permissions
umask 077

WG_DIR="/etc/wireguard"
CLIENT_DIR="$WG_DIR/Client"
SERVER_CONF="$WG_DIR/wg0.conf"

USERNAME="$1"

if [ -z "$USERNAME" ]; then
  echo "Usage: $0 telegram_username (without @)"
  exit 1
fi

CLIENT_NAME="@${USERNAME}"
CLIENT_PATH="$CLIENT_DIR/$CLIENT_NAME"

# ===== CHECK CLIENT EXISTS =====
if [ ! -d "$CLIENT_PATH" ]; then
  echo "Client $CLIENT_NAME does not exist"
  exit 1
fi

# ===== READ KEYS =====
CLIENT_PUBLIC_KEY=$(cat "$CLIENT_PATH/${CLIENT_NAME}_public.key" 2>/dev/null)

if [ -z "$CLIENT_PUBLIC_KEY" ]; then
  echo "Public key not found. Cannot proceed."
  exit 1
fi

# ===== REMOVE FROM LIVE WG =====
wg set wg0 peer "$CLIENT_PUBLIC_KEY" remove

# ===== REMOVE FROM wg0.conf =====
# This removes the block starting with "# @username" until next blank line
sed -i "/# $CLIENT_NAME/,/^$/d" "$SERVER_CONF"

# ===== DELETE CLIENT FILES =====
rm -rf "$CLIENT_PATH"

# ===== OPTIONAL: RELOAD WG CONFIG (safe) =====
wg syncconf wg0 <(wg-quick strip wg0)

# ===== OUTPUT =====
echo "=============================="
echo "Client removed: $CLIENT_NAME"
echo "Keys + config deleted"
echo "Peer removed from wg0"
echo "=============================="