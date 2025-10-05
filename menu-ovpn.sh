#!/bin/bash
# menu.sh - główne menu dla OpenVPN
# Ubuntu 24.04

# Katalog w którym znajduje się ten skrypt
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

INSTALL_SCRIPT="$SCRIPT_DIR/install-openvpn.sh"
MANAGE_SCRIPT="$SCRIPT_DIR/manage-openvpn.sh"
ADDUSER_SCRIPT="$SCRIPT_DIR/add-user.sh"
FIXNAT_SCRIPT="$SCRIPT_DIR/fix-nat.sh"
FIXCONFIG_SCRIPT="$SCRIPT_DIR/fix-config.sh"
DIAGNOSE_SCRIPT="$SCRIPT_DIR/diagnose-openvpn.sh"

# Funkcja sprawdzająca czy openvpn jest zainstalowany
check_openvpn_installed() {
    if ! command -v openvpn &> /dev/null; then
        return 1
    fi
    return 0
}

# Funkcja sprawdzająca czy openvpn działa
check_openvpn_running() {
    if ! systemctl list-units --type=service | grep -q "openvpn"; then
        return 1
    fi
    return 0
}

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
            echo
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            ;;
        2)
            if ! check_openvpn_installed; then
                echo "❌ OpenVPN nie jest zainstalowany!"
                echo "Najpierw wybierz opcję 'Instalacja OpenVPN'."
                read -rp "Naciśnij Enter, aby wrócić do menu..."
                continue
            fi

            if ! check_openvpn_running; then
                echo "⚠️ OpenVPN jest zainstalowany, ale nie działa!"
                echo "Spróbuj go uruchomić: sudo systemctl start openvpn-server@server.service"
                read -rp "Naciśnij Enter, aby wrócić do menu..."
                continue
            fi

            bash "$MANAGE_SCRIPT"
            echo
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            ;;
        3)
            if ! check_openvpn_installed; then
                echo "❌ OpenVPN nie jest zainstalowany!"
                echo "Najpierw wybierz opcję 'Instalacja OpenVPN'."
                read -rp "Naciśnij Enter, aby wrócić do menu..."
                continue
            fi

            if ! check_openvpn_running; then
                echo "⚠️ OpenVPN jest zainstalowany, ale nie działa!"
                echo "Spróbuj go uruchomić: sudo systemctl start openvpn-server@server.service"
                read -rp "Naciśnij Enter, aby wrócić do menu..."
                continue
            fi

            if [[ -f "$ADDUSER_SCRIPT" ]]; then
                bash "$ADDUSER_SCRIPT"
            else
                echo "❌ Brak pliku $ADDUSER_SCRIPT"
            fi
            echo
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            ;;
        4)
            if [[ -f "$FIXNAT_SCRIPT" ]]; then
                bash "$FIXNAT_SCRIPT"
            else
                echo "❌ Brak pliku $FIXNAT_SCRIPT"
            fi
            echo
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            ;;
        5)
            if [[ -f "$FIXCONFIG_SCRIPT" ]]; then
                bash "$FIXCONFIG_SCRIPT"
            else
                echo "❌ Brak pliku $FIXCONFIG_SCRIPT"
            fi
            echo
            read -rp "Naciśnij Enter, aby wrócić do menu..."
            ;;
        6)
            if [[ -f "$DIAGNOSE_SCRIPT" ]]; then
                bash "$DIAGNOSE_SCRIPT"
            else
                echo "❌ Brak pliku $DIAGNOSE_SCRIPT"
            fi
            echo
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
