#!/bin/bash
# Skrypt konfiguracji NAT dla OpenVPN na Ubuntu 24.04
# Obsługuje nftables i iptables, włącza IPv4 forwarding
# Automatyczne wykrywanie sieci VPN z server.conf

OPENVPN_CONF="/etc/openvpn/server/server.conf"

echo "=== Konfiguracja NAT dla OpenVPN ==="

# 1. Wykryj interfejs internetowy
IFACE=$(ip route show default | awk '/default/ {print $5}')
if [ -z "$IFACE" ]; then
  echo "❌ Nie wykryto interfejsu internetowego!"
  exit 1
fi
echo "✅ Wykryto interfejs: $IFACE"

# 2. Włącz forwarding IPv4
echo "➡️  Włączanie ip_forward..."
sysctl -w net.ipv4.ip_forward=1 >/dev/null
if ! grep -q "^net.ipv4.ip_forward=1" /etc/sysctl.conf; then
    echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
    echo "✔ ip_forward dodane do sysctl.conf"
else
    echo "✔ ip_forward już ustawione w sysctl.conf"
fi

# 3. Wykryj sieć VPN z konfiguracji OpenVPN
if [ -f "$OPENVPN_CONF" ]; then
    VPN_SUBNET=$(grep -E "^server " "$OPENVPN_CONF" | awk '{print $2"/"$3}' | head -n1)
    if [ -z "$VPN_SUBNET" ]; then
        echo "⚠ Nie udało się wykryć sieci VPN w $OPENVPN_CONF"
        echo "Ustaw ręcznie zmienną VPN_SUBNET"
        exit 1
    fi
    echo "✅ Wykryto sieć VPN: $VPN_SUBNET"
else
    echo "⚠ Plik $OPENVPN_CONF nie istnieje. Ustaw ręcznie VPN_SUBNET."
    exit 1
fi

# 4. Sprawdź obecność iptables i nftables
IPTABLES=$(which iptables 2>/dev/null)
NFTABLES=$(which nft 2>/dev/null)

echo "➡️  Sprawdzanie obecności iptables i nftables..."
[ -n "$IPTABLES" ] && echo "✅ iptables zainstalowane" || echo "⚠ iptables nie jest zainstalowane"
[ -n "$NFTABLES" ] && echo "✅ nftables zainstalowane" || echo "⚠ nftables nie jest zainstalowane"

# 5. Konfiguracja nftables
if [ -n "$NFTABLES" ]; then
    echo "➡️  Konfiguracja NAT w nftables..."
    nft list table ip nat >/dev/null 2>&1 || nft add table ip nat
    nft list chain ip nat prerouting >/dev/null 2>&1 || nft add chain ip nat prerouting { type nat hook prerouting priority 0 \; }
    nft list chain ip nat postrouting >/dev/null 2>&1 || nft add chain ip nat postrouting { type nat hook postrouting priority 100 \; }

    if ! nft list chain ip nat postrouting | grep -q "$VPN_SUBNET.*oif \"$IFACE\".*masquerade"; then
        nft add rule ip nat postrouting oif "$IFACE" ip saddr $VPN_SUBNET counter masquerade
        echo "✔ Reguła NAT dla VPN dodana do nftables"
    else
        echo "✔ Reguła NAT dla VPN już istnieje w nftables"
    fi

    nft list ruleset > /etc/nftables.conf
    echo "✔ Zapisano konfigurację nftables do /etc/nftables.conf"
fi

# 6. Konfiguracja iptables (jeśli działa)
if [ -n "$IPTABLES" ]; then
    echo "➡️  Konfiguracja NAT w iptables..."
    if ! iptables -t nat -C POSTROUTING -s $VPN_SUBNET -o "$IFACE" -j MASQUERADE 2>/dev/null; then
        iptables -t nat -A POSTROUTING -s $VPN_SUBNET -o "$IFACE" -j MASQUERADE
        echo "✔ Reguła NAT dla VPN dodana do iptables"
    else
        echo "✔ Reguła NAT dla VPN już istnieje w iptables"
    fi
fi

# 7. Podsumowanie
echo "➡️  Sprawdzenie ustawień forwarding..."
sysctl net.ipv4.ip_forward

echo "✅ Konfiguracja NAT dla OpenVPN zakończona!"
