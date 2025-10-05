#!/bin/bash
# Połączony skrypt diagnostyczny OpenVPN - pełny raport dla każdego pliku konfiguracji
# Ubuntu 24.x / systemd

# Kolory ANSI
GREEN="\e[32m"
RED="\e[31m"
YELLOW="\e[33m"
BLUE="\e[34m"
RESET="\e[0m"
BOLD="\e[1m"

# Funkcja do wyświetlania w tabeli
table_row() {
    printf "%-40s | %-7b | %s\n" "$1" "$2" "$3"
}

# Funkcja statusu
status() {
    if [ "$1" -eq 0 ]; then
        echo -e "${GREEN}✅${RESET}"
    else
        echo -e "${RED}❌${RESET}"
    fi
}

echo -e "${BOLD}${BLUE}=== Diagnostyka OpenVPN (pełny raport dla każdego pliku konfiguracji) ===${RESET}\n"

# ========================
# 0. Szukanie plików konfiguracji
# ========================
CONFIG_DIRS=("/etc/openvpn" "/etc/openvpn/server" "/etc/openvpn/client")
CONFIG_FILES=()
for DIR in "${CONFIG_DIRS[@]}"; do
    if [ -d "$DIR" ]; then
        while IFS= read -r file; do
            CONFIG_FILES+=("$file")
        done < <(find "$DIR" -type f -name "*.conf" 2>/dev/null)
    fi
done

# Nagłówek tabeli
printf "%-40s | %-7s | %s\n" "Test" "Wynik" "Szczegóły"
printf -- "----------------------------------------|---------|------------------------------\n"

if [ ${#CONFIG_FILES[@]} -eq 0 ]; then
    table_row "Pliki .conf OpenVPN" "❌" "Nie znaleziono żadnych plików konfiguracji"
else
    table_row "Pliki .conf OpenVPN" "✅" "$(printf "%s, " "${CONFIG_FILES[@]}" | sed 's/, $//')"
fi

# ========================
# 1. Usługi OpenVPN
# ========================
UNIT_FILES=$(systemctl list-unit-files | grep openvpn)
if [ -n "$UNIT_FILES" ]; then
    table_row "Jednostki systemd OpenVPN" "✅" "$(echo "$UNIT_FILES" | awk '{print $1}' | tr '\n' ', ' | sed 's/, $//')"
else
    table_row "Jednostki systemd OpenVPN" "❌" "Brak"
fi

ACTIVE_SERVICES=$(systemctl list-units --type=service | grep openvpn)
if [ -n "$ACTIVE_SERVICES" ]; then
    table_row "Aktywne usługi OpenVPN" "✅" "$(echo "$ACTIVE_SERVICES" | awk '{print $1}' | tr '\n' ', ' | sed 's/, $//')"
else
    table_row "Aktywne usługi OpenVPN" "❌" "Brak działających usług"
fi

ENABLED_SERVICES=$(systemctl list-unit-files | grep openvpn | grep enabled)
if [ -n "$ENABLED_SERVICES" ]; then
    table_row "Usługi włączone przy starcie" "✅" "$(echo "$ENABLED_SERVICES" | awk '{print $1}' | tr '\n' ', ' | sed 's/, $//')"
else
    table_row "Usługi włączone przy starcie" "❌" "Brak usług włączonych"
fi

# ========================
# 2. Diagnostyka dla każdego pliku konfiguracji
# ========================
for CONF in "${CONFIG_FILES[@]}"; do
    echo -e "\n${BOLD}${BLUE}--- Diagnostyka dla $CONF ---${RESET}"

    # Tunel (interfejsy)
    TUN_IF=$(ip addr show | grep tun)
    if [ -n "$TUN_IF" ]; then
        table_row "Interfejs tunelowy" "✅" "$TUN_IF"
    else
        table_row "Interfejs tunelowy" "❌" "Brak interfejsu tun0"
    fi

    # Forwarding IPv4
    if [ "$(sysctl -n net.ipv4.ip_forward)" -eq 1 ]; then
        table_row "Forwarding IPv4" "✅" "Włączony"
    else
        table_row "Forwarding IPv4" "❌" "Wyłączony"
    fi

    # Trasa domyślna
    DEFAULT_ROUTE=$(ip route show default)
    if [ -n "$DEFAULT_ROUTE" ]; then
        table_row "Trasa domyślna" "✅" "$DEFAULT_ROUTE"
    else
        table_row "Trasa domyślna" "❌" "Brak"
    fi

    # NAT
    MASQ=$(iptables -t nat -L POSTROUTING -n -v | grep MASQUERADE)
    if [ -n "$MASQ" ]; then
        table_row "Reguły NAT (MASQUERADE)" "✅" "$MASQ"
    else
        table_row "Reguły NAT (MASQUERADE)" "❌" "Brak reguły MASQUERADE"
    fi

    VPN_NET="10.8.0.0/24"
    EXT_IF=$(ip route show default | awk '/default/ {print $5}')
    VPN_RULE=$(iptables -t nat -L POSTROUTING -v -n | grep "$VPN_NET")
    if [ -n "$VPN_RULE" ]; then
        table_row "NAT dla VPN $VPN_NET" "✅" "$VPN_RULE"
    else
        table_row "NAT dla VPN $VPN_NET" "❌" "Brak reguły NAT"
    fi

    # DNS
    if [ -f "$CONF" ]; then
        DNS_CONF=$(grep "dhcp-option DNS" "$CONF")
        if [ -n "$DNS_CONF" ]; then
            table_row "DNS push" "✅" "$DNS_CONF"
        else
            table_row "DNS push" "❌" "Brak wpisów DNS"
        fi
    else
        table_row "DNS push" "❌" "Plik nie istnieje"
    fi
done

# ========================
# 3. Dostęp do Internetu
# ========================
ping -c 3 -W 2 8.8.8.8 >/dev/null 2>&1
table_row "Dostęp do Internetu" "$(status $?)" "Ping do 8.8.8.8"

# ========================
# 4. Firewall
# ========================
if systemctl is-active --quiet ufw; then
    table_row "UFW aktywny" "⚠️" "Może blokować forwarding"
else
    table_row "UFW aktywny" "✅" "Nieaktywny lub wyłączony"
fi

echo -e "\n${BOLD}${BLUE}=== Diagnostyka zakończona ===${RESET}"
