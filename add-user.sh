#!/bin/bash
set -e

# --- Konfiguracja ---
SERVER_IP="147.79.104.90"
CLIENT_DIR=~/client-configs/files
CCD_DIR=/etc/openvpn/server/ccd
OPENVPN_CA_DIR=~/openvpn-ca
ASSIGNED_IPS_FILE=~/openvpn-ca/assigned_ips.txt

mkdir -p "$CLIENT_DIR" "$CCD_DIR"
touch "$ASSIGNED_IPS_FILE"

# --- Funkcja wysyłki maila ---
send_email() {
    local OVPN_FILE="$1"
    local CLIENT="$2"
    local RECIPIENT="$3"

    [ -z "$RECIPIENT" ] && { echo "⚠️ Adres email nie podany."; return; }

    echo "Wysyłam plik $OVPN_FILE do $RECIPIENT..."

    BOUNDARY="====OVPNFILE===="
    EMAIL_BODY="Witaj,

W załączniku znajdziesz plik konfiguracyjny OpenVPN dla klienta: $CLIENT

Pozdrawiam,
Admin serwera VPN"

    (
    echo "From: admin@vilapolska.pl"
    echo "To: $RECIPIENT"
    echo "Subject: Twój plik OpenVPN dla $CLIENT"
    echo "MIME-Version: 1.0"
    echo "Content-Type: multipart/mixed; boundary=\"$BOUNDARY\""
    echo
    echo "--$BOUNDARY"
    echo "Content-Type: text/plain; charset=UTF-8"
    echo "Content-Transfer-Encoding: 7bit"
    echo
    echo "$EMAIL_BODY"
    echo
    echo "--$BOUNDARY"
    echo "Content-Type: application/octet-stream; name=\"$CLIENT.ovpn\""
    echo "Content-Transfer-Encoding: base64"
    echo "Content-Disposition: attachment; filename=\"$CLIENT.ovpn\""
    echo
    base64 "$OVPN_FILE"
    echo "--$BOUNDARY--"
    ) | sendmail -t

    echo "✅ Email wysłany!"
}

# --- Funkcja wyświetlania klientów w tabeli ---
check_clients() {
    echo "=== Lista klientów OpenVPN ==="

    CLIENT_FILES=()
    for f in "$CLIENT_DIR"/*.ovpn; do
        [ -f "$f" ] && CLIENT_FILES+=("$f")
    done

    [ ${#CLIENT_FILES[@]} -eq 0 ] && { echo "Brak klientów."; return; }

    # Wyświetlenie tabeli
    printf "%-5s %-30s\n" "Nr" "Klient"
    echo "----------------------------------------"
    for i in "${!CLIENT_FILES[@]}"; do
        CLIENT_NAME=$(basename "${CLIENT_FILES[$i]}" .ovpn)
        printf "%-5s %-30s\n" "$((i+1))" "$CLIENT_NAME"
    done
    echo "----------------------------------------"

    # Opcje wysyłki
    echo
    echo "Opcje:"
    echo "- Wpisz numer klienta aby wysłać jego plik"
    echo "- Wpisz 'A' aby wysłać pliki do wszystkich klientów"
    echo "- Wpisz 'Q' aby wyjść"

    read -rp "Twój wybór: " CHOICE || { echo "Błąd odczytu wejścia."; return; }

    if [[ "$CHOICE" =~ ^[0-9]+$ ]]; then
        if (( CHOICE >= 1 && CHOICE <= ${#CLIENT_FILES[@]} )); then
            FILE="${CLIENT_FILES[$((CHOICE-1))]}"
            CLIENT_NAME=$(basename "$FILE" .ovpn)
            read -rp "Podaj adres email odbiorcy: " RECIPIENT
            [ -n "$RECIPIENT" ] && send_email "$FILE" "$CLIENT_NAME" "$RECIPIENT"
        else
            echo "❌ Nieprawidłowy numer klienta."
        fi
    elif [[ "$CHOICE" =~ ^[Aa]$ ]]; then
        read -rp "Podaj adres email odbiorcy dla wszystkich klientów: " RECIPIENT
        if [ -n "$RECIPIENT" ]; then
            for FILE in "${CLIENT_FILES[@]}"; do
                CLIENT_NAME=$(basename "$FILE" .ovpn)
                send_email "$FILE" "$CLIENT_NAME" "$RECIPIENT"
            done
        else
            echo "⚠️ Brak adresu e-mail, pomijam wysyłkę."
        fi
    elif [[ "$CHOICE" =~ ^[Qq]$ ]]; then
        return
    else
        echo "❌ Nieprawidłowa opcja."
    fi
}

# --- Funkcja tworzenia nowego klienta ---
create_client() {
    echo "=== Tworzenie nowego klienta OpenVPN ==="
    read -rp "Podaj nazwę klienta: " CLIENT
    [ -z "$CLIENT" ] && { echo "❌ Nazwa klienta nie może być pusta!"; return; }
    [ -f "$CLIENT_DIR/$CLIENT.ovpn" ] && { echo "❌ Klient już istnieje!"; return; }

    # Przydzielanie IP
    CLIENT_IP=""
    for i in $(seq 2 254); do
        CANDIDATE="10.8.0.$i"
        if ! grep -qw "$CANDIDATE" "$ASSIGNED_IPS_FILE"; then
            CLIENT_IP="$CANDIDATE"
            echo "$CLIENT_IP" >> "$ASSIGNED_IPS_FILE"
            break
        fi
    done
    [ -z "$CLIENT_IP" ] && { echo "❌ Brak wolnych adresów IP!"; return; }

    # Generowanie certyfikatu
    cd "$OPENVPN_CA_DIR"
    ./easyrsa --batch build-client-full "$CLIENT" nopass

    # Tworzenie CCD
    echo "ifconfig-push $CLIENT_IP 255.255.255.0" > "$CCD_DIR/$CLIENT"

    # Tworzenie pliku .ovpn
    OVPN_FILE="$CLIENT_DIR/$CLIENT.ovpn"
    cat > "$OVPN_FILE" <<EOF
client
dev tun
proto udp
remote $SERVER_IP 1194
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
cipher AES-256-CBC
auth SHA256
key-direction 1
verb 3

<ca>
$(cat $OPENVPN_CA_DIR/pki/ca.crt)
</ca>

<cert>
$(cat $OPENVPN_CA_DIR/pki/issued/$CLIENT.crt)
</cert>

<key>
$(cat $OPENVPN_CA_DIR/pki/private/$CLIENT.key)
</key>

<tls-auth>
$(cat $OPENVPN_CA_DIR/ta.key)
</tls-auth>
EOF

    echo "✅ Plik klienta utworzony: $OVPN_FILE"

    read -rp "Podaj adres email odbiorcy: " RECIPIENT
    [ -n "$RECIPIENT" ] && send_email "$OVPN_FILE" "$CLIENT" "$RECIPIENT"
}

# --- Menu główne ---
while true; do
    clear
    echo "=== MENU OpenVPN ==="
    echo "1. Wyświetl klientów / wyślij pliki"
    echo "2. Utwórz klienta"
    echo "3. Wyjście"
    read -rp "Wybierz opcję: " OPTION

    case "$OPTION" in
        1) check_clients ;;
        2) create_client ;;
        3) exit 0 ;;
        *) echo "❌ Nieprawidłowa opcja" ;;
    esac

    read -rp "Naciśnij Enter aby wrócić do menu..."
done
