#!/bin/bash
# Skrypt diagnostyczny OpenVPN - usługi i konfiguracja

echo "=== Sprawdzanie usług OpenVPN ==="

# 1. Wyszukaj wszystkie jednostki systemd związane z OpenVPN
echo "[INFO] Jednostki systemd powiązane z OpenVPN:"
systemctl list-unit-files | grep openvpn

echo
echo "[INFO] Aktualnie działające usługi OpenVPN:"
systemctl list-units --type=service | grep openvpn || echo "❌ Brak działających usług"

echo
# 2. Sprawdź, które są włączone
echo "[INFO] Usługi OpenVPN włączone przy starcie:"
systemctl list-unit-files | grep openvpn | grep enabled || echo "❌ Brak usług OpenVPN włączonych na starcie"

echo
# 3. Sprawdź lokalizacje konfiguracji
echo "=== Analiza konfiguracji OpenVPN ==="

CONFIG_DIRS=("/etc/openvpn" "/etc/openvpn/server" "/etc/openvpn/client")

for DIR in "${CONFIG_DIRS[@]}"; do
    if [ -d "$DIR" ]; then
        echo "[DIR] $DIR:"
        ls -1 "$DIR"/*.conf 2>/dev/null || echo "  (brak plików .conf)"
    fi
done

echo
# 4. Sprawdź, które pliki .conf są ładowane przez systemd
echo "[INFO] Konfiguracje przypisane do usług:"
for unit in $(systemctl list-units --type=service | grep openvpn | awk '{print $1}'); do
    echo "=== $unit ==="
    systemctl status "$unit" --no-pager | grep "Loaded:"
done

echo
# 5. Sprawdź konflikty portów (czy kilka usług nie używa tego samego portu)
echo "[INFO] Porty używane przez OpenVPN:"
ss -tulnp | grep openvpn || echo "❌ Brak procesów openvpn nasłuchujących na porcie"

echo
echo "=== Diagnostyka zakończona ==="
