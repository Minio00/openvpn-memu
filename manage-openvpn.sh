#!/bin/bash
# menu.sh - główne menu dla OpenVPN
# Ubuntu 24.04

CLIENT_FILES_DIR="/root/client-configs/files"
CCD_DIR="/etc/openvpn/server/ccd"
STATUS_LOG="/var/log/openvpn/openvpn-status.log"
PAGE_SIZE=10

# Pobranie IP z CCD (szuka w podfolderach)
get_ip() {
    local client="$1"
    local file=$(find "$CCD_DIR" -type f -name "$client" -print -quit)
    if [ -f "$file" ] && grep -q "ifconfig-push" "$file"; then
        grep "ifconfig-push" "$file" | awk '{print $2}'
    else
        echo "Brak IP"
    fi
}

# Lista klientów z uwzględnieniem wszystkich plików CCD i OVPN w podfolderach
list_clients() {
    echo -e "Lista klientów OpenVPN:"
    printf "%-20s %-15s %-50s %-10s %-20s\n" "Klient" "Przypisany IP" "Plik .ovpn" "Online" "Ostatnie połączenie"
    echo "-----------------------------------------------------------------------------------------------------------"

    # znajdź wszystkie pliki .ovpn w podfolderach
    clients=($(find "$CLIENT_FILES_DIR" -type f -name "*.ovpn"))

    count=0
    for client_file in "${clients[@]}"; do
        client=$(basename "$client_file" .ovpn)
        ip=$(get_ip "$client")
        [ "$ip" == "Brak IP" ] && ip="Brak CCD"

        # Sprawdzenie online i ostatniego połączenia
        online="Nie"
        last_conn="Brak"
        if [ -f "$STATUS_LOG" ]; then
            # Parsowanie CLIENT_LIST
            line=$(grep "^CLIENT_LIST,$client," "$STATUS_LOG")
            if [ -n "$line" ]; then
                online="Tak"
                # W openvpn-status.log pole 8 = "Connected Since" (tekst)
                last_conn=$(echo "$line" | awk -F',' '{print $8}')
            fi
        fi

        printf "%-20s %-15s %-50s %-10s %-20s\n" "$client" "$ip" "$client_file" "$online" "$last_conn"

        count=$((count+1))
        if (( count % PAGE_SIZE == 0 )); then
            read -rp "Naciśnij Enter aby kontynuować..." _
            echo
        fi
    done
}

# Przypisanie IP klientowi
assign_ip() {
    read -rp "Podaj nazwę klienta: " client
    read -rp "Podaj IP do przypisania: " ip
    mkdir -p "$CCD_DIR"
    echo "ifconfig-push $ip 255.255.255.0" > "$CCD_DIR/$client"
    echo "Przypisano $ip do klienta $client"
}

# Usuwanie klienta
delete_client() {
    read -rp "Podaj nazwę klienta do usunięcia: " client
    rm -f "$CLIENT_FILES_DIR/$client.ovpn"
    rm -f "$CCD_DIR/$client"
    echo "Usunięto klienta $client"
}

# Główne menu
while true; do
    echo "=== OpenVPN Menu ==="
    echo "1) Lista klientów"
    echo "2) Przypisz IP klientowi"
    echo "3) Usuń klienta"
    echo "4) Wyjście"
    read -rp "Wybierz opcję: " choice

    case $choice in
        1) list_clients ;;
        2) assign_ip ;;
        3) delete_client ;;
        4) exit 0 ;;
        *) echo "Nieprawidłowa opcja" ;;
    esac
done
