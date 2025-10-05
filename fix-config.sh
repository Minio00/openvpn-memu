#!/bin/bash
set -e

echo "=== OpenVPN Configuration Fixer ==="

# Szukanie plików konfiguracyjnych
CONFIG_FILES=()
for f in /etc/openvpn/*.conf /etc/openvpn/server/*.conf; do
    [ -f "$f" ] && CONFIG_FILES+=("$f")
done

if [ ${#CONFIG_FILES[@]} -eq 0 ]; then
    echo "❌ Nie znaleziono żadnych plików konfiguracyjnych OpenVPN."
    exit 1
else
    echo "[INFO] Znaleziono pliki konfiguracyjne:"
    for f in "${CONFIG_FILES[@]}"; do
        echo "  - $f"
    done
fi

# Pytanie czy naprawiać konfigurację
read -rp "Czy chcesz dokonać naprawy konfiguracji? [t/N]: " REPAIR
REPAIR=${REPAIR,,}  # zamiana na małe litery

if [[ "$REPAIR" != "t" ]]; then
    echo "[INFO] Naprawa konfiguracji anulowana."
    exit 0
fi

BACKUPDIR="/root/openvpn-backup-$(date +%F-%H%M)"
mkdir -p "$BACKUPDIR"
echo "[INFO] Kopia zapasowa do: $BACKUPDIR"

# Backup plików
for f in "${CONFIG_FILES[@]}"; do
    cp "$f" "$BACKUPDIR/"
    echo "[INFO] Zbackupowano $f"
done

# Przeniesienie konfiguracji do właściwej lokalizacji
if [ -f /etc/openvpn/server.conf ]; then
    echo "[INFO] Przenoszę konfigurację do /etc/openvpn/server/server.conf"
    mv /etc/openvpn/server.conf /etc/openvpn/server/server.conf
fi

# Wyłączenie starej jednostki
if systemctl list-unit-files | grep -q "openvpn@server.service"; then
    echo "[INFO] Wyłączam starą usługę openvpn@server.service"
    systemctl stop openvpn@server.service || true
    systemctl disable openvpn@server.service || true
fi

# Włączenie nowej jednostki
echo "[INFO] Włączam nową usługę openvpn-server@server.service"
systemctl enable openvpn-server@server.service
systemctl restart openvpn-server@server.service

sleep 3

# Sprawdzenie statusu
if ! systemctl is-active --quiet openvpn-server@server.service; then
    echo "❌ [ERROR] Usługa openvpn-server@server.service nie uruchomiła się poprawnie!"
    echo "=== STATUS ==="
    systemctl status openvpn-server@server.service --no-pager
    echo
    echo "=== OSTATNIE LOGI (20 linii) ==="
    journalctl -u openvpn-server@server.service -n 20 --no-pager
    echo
    echo "=== Analiza możliwych problemów ==="
    journalctl -u openvpn-server@server.service -n 50 --no-pager | grep -E "ERROR|error|FAILED|failed|Address already in use|Options error|TLS|VERIFY|Permission denied" || echo "[INFO] Nie znaleziono oczywistych błędów"
    exit 1
else
    echo "✅ [OK] Usługa działa poprawnie"
    systemctl status openvpn-server@server.service --no-pager | head -n 5
fi
