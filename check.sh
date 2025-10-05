#!/bin/bash
set -e


CA_DIR=~/openvpn-ca
CCD_DIR=/etc/openvpn/server/ccd
STATUS_LOG=/etc/openvpn/openvpn-status.log

printf "=== Raport klientów OpenVPN ===\n\n"

# Nagłówek tabeli
printf "%-20s %-15s %-15s %-25s\n" "Klient" "Przypisany IP" "Aktualny IP" "Ostatnie logowanie"
printf "%-20s %-15s %-15s %-25s\n" "------" "------------" "-----------" "----------------"

# --- Lista wszystkich klientów (certyfikaty) ---
CLIENTS=$(ls "$CA_DIR/pki/issued" 2>/dev/null | grep '.crt' | sed 's/\.crt//')

if [ -z "$CLIENTS" ]; then
    echo "❌ Brak klientów!"
    exit 0
fi

for CLIENT in $CLIENTS; do
    # Przypisany IP
    if [ -f "$CCD_DIR/$CLIENT" ]; then
        ASSIGNED_IP=$(grep -oE "([0-9]{1,3}\.){3}[0-9]{1,3}" "$CCD_DIR/$CLIENT")
    else
        ASSIGNED_IP="Brak"
    fi

    # Aktualny IP i ostatnie logowanie
    if [ -f "$STATUS_LOG" ] && grep -q "$CLIENT" "$STATUS_LOG"; then
        CONNECTED_LINE=$(grep "$CLIENT" "$STATUS_LOG" | grep '^CLIENT_LIST' | tail -n1)
        CURRENT_IP=$(echo "$CONNECTED_LINE" | awk -F, '{print $4}')
        LAST_SEEN=$(echo "$CONNECTED_LINE" | awk -F, '{print $8}')
    else
        CURRENT_IP="Nieaktywny"
        LAST_SEEN="-"
    fi

    # Wypisanie w tabeli
    printf "%-20s %-15s %-15s %-25s\n" "$CLIENT" "$ASSIGNED_IP" "$CURRENT_IP" "$LAST_SEEN"
done
