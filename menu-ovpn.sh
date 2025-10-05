#!/bin/bash

menu.sh - główne menu dla OpenVPN

Ubuntu 24.04

--- SPRAWDZENIE ROOT ---

if [[ $EUID -ne 0 ]]; then
echo "❌ Ten skrypt musi być uruchomiony jako root lub przez sudo!"
exit 1
fi

--- KATALOG SKRYPTÓW ---

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

--- POBIERANIE I AKTUALIZACJA PLIKÓW Z GIT ---

REPO_URL="https://github.com/Minio00/openvpn-memu"
FILES=("install-openvpn.sh" "manage-openvpn.sh" "add-user.sh" "fix-nat.sh" "fix-config.sh" "diagnose-openvpn.sh")

echo "⬇️ Sprawdzanie i pobieranie/aktualizacja skryptów z GitHub..."
for file in "${FILES[@]}"; do
TMP_FILE="$(mktemp)"
curl -fsSL "$REPO_URL/raw/main/$file" -o "$TMP_FILE"
if [[ $? -ne 0 ]]; then
echo "❌ Nie udało się pobrać $file"
rm -f "$TMP_FILE"
exit 1
fi

if [[ -f "$SCRIPT_DIR/$file" ]]; then
    if cmp -s "$TMP_FILE" "$SCRIPT_DIR/$file"; then
        echo "ℹ️ $file jest aktualny, pomijam nadpisanie."
        rm -f "$TMP_FILE"
    else
        mv "$TMP_FILE" "$SCRIPT_DIR/$file"
        chmod +x "$SCRIPT_DIR/$file"
        echo "🔄 Zaktualizowano $file"
    fi
else
    mv "$TMP_FILE" "$SCRIPT_DIR/$file"
    chmod +x "$SCRIPT_DIR/$file"
    echo "✅ Pobranie i nadanie uprawnień: $file"
fi

done

INSTALL_SCRIPT="$SCRIPT_DIR/install-openvpn.sh"
MANAGE_SCRIPT="$SCRIPT_DIR/manage-openvpn.sh"
ADDUSER_SCRIPT="$SCRIPT_DIR/add-user.sh"
FIXNAT_SCRIPT="$SCRIPT_DIR/fix-nat.sh"
FIXCONFIG_SCRIPT="$SCRIPT_DIR/fix-config.sh"
DIAGNOSE_SCRIPT="$SCRIPT_DIR/diagnose-openvpn.sh"

--- FUNKCJE SPRAWDZAJĄCE ---

check_openvpn_installed() {
if ! command -v openvpn &> /dev/null; then
return 1
fi
return 0
}

check_openvpn_running() {
if ! systemctl list-units --type=service | grep -q "openvpn"; then
return 1
fi
return 0
}

--- MENU GŁÓWNE ---

while true; do
clear
echo "=== MENU GŁÓWNE OPENVPN ==="
echo "1) Instalacja OpenVPN"
echo "2) Zarządzanie użytkownikami OpenVPN"
echo "3) Dodaj użytkownika OpenVPN"
echo "4) Naprawa wpisów NAT iptables/nftables"
echo "5) Naprawa konfiguracji OpenVPN"
echo "6) Diagnostyka OpenVPN"
echo "7) Wyjście"
echo "=========================="
read -rp "Wybierz opcję: " choice

case $choice in
    1)
        if check_openvpn_installed; then
            echo "✅ OpenVPN jest już zainstalowany."
            read -rp "Czy chcesz zainstalować ponownie? (t/n): " reinstall
            if [[ "$reinstall" != "t" ]]; then
                echo "Pomijam reinstalację."
                read -rp "Naciśnij Enter, aby wrócić do menu..."
                continue
            fi
        fi
        bash "$INSTALL_SCRIPT"
        read -rp "Naciśnij Enter, aby wrócić do menu..."
        ;;
    2)
        if ! check_openvpn_installed; then
            echo "❌ OpenVPN nie jest zainstalowany!"
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            continue
        fi
        if ! check_openvpn_running; then
            echo "⚠️ OpenVPN jest zainstalowany, ale nie działa!"
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            continue
        fi
        bash "$MANAGE_SCRIPT"
        read -rp "Naciśnij Enter, aby wrócić do menu..."
        ;;
    3)
        if ! check_openvpn_installed; then
            echo "❌ OpenVPN nie jest zainstalowany!"
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            continue
        fi
        if ! check_openvpn_running; then
            echo "⚠️ OpenVPN jest zainstalowany, ale nie działa!"
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            continue
        fi
        bash "$ADDUSER_SCRIPT"
        read -rp "Naciśnij Enter, aby wrócić do menu..."
        ;;
    4)
        bash "$FIXNAT_SCRIPT"
        read -rp "Naciśnij Enter, aby wrócić do menu..."
        ;;
    5)
        bash "$FIXCONFIG_SCRIPT"
        read -rp "Naciśnij Enter, aby wrócić do menu..."
        ;;
    6)
        bash "$DIAGNOSE_SCRIPT"
        read -rp "Naciśnij Enter, aby wrócić do menu..."
        ;;
    7)
        echo "Zamykam menu..."
        exit 0
        ;;
    *)
        echo "Nieprawidłowa opcja!"
        sleep 1
        ;;
esac

done

