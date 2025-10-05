#!/bin/bash
echo "? Skrypt startuje..."

# Automatyczna instalacja OpenVPN na Ubuntu 20.04/22.04
# Uruchamiaj jako root: sudo bash openvpn-install.sh

# --- Pobranie danych u?ytkownika do certyfikat車w ---
read -p "Podaj kraj (np. US) [domy?lnie: US]: " COUNTRY
COUNTRY=${COUNTRY:-US}

read -p "Podaj wojew車dztwo/prowincj? (np. California) [domy?lnie: California]: " PROVINCE
PROVINCE=${PROVINCE:-California}

read -p "Podaj miasto (np. SanFrancisco) [domy?lnie: SanFrancisco]: " CITY
CITY=${CITY:-SanFrancisco}

read -p "Podaj nazw? organizacji (np. ExampleCorp) [domy?lnie: ExampleCorp]: " ORG
ORG=${ORG:-ExampleCorp}

read -p "Podaj adres e-mail (np. admin@example.com) [domy?lnie: admin@example.com]: " EMAIL
EMAIL=${EMAIL:-admin@example.com}

read -p "Podaj jednostk? organizacyjn? (np. IT) [domy?lnie: IT]: " OU
OU=${OU:-IT}

read -p "Podaj nazw? klienta (np. exampleclient) [domy?lnie: exampleclient]: " CLIENT
CLIENT=${CLIENT:-exampleclient}

echo "? U?ywane dane certyfikatu:"
echo "   Kraj: $COUNTRY"
echo "   Wojew車dztwo: $PROVINCE"
echo "   Miasto: $CITY"
echo "   Organizacja: $ORG"
echo "   E-mail: $EMAIL"
echo "   Jednostka: $OU"
echo "   Klient: $CLIENT"

# --- Aktualizacja systemu ---
echo "?? Aktualizacja systemu..."
apt-get update && apt-get upgrade -y

# --- Instalacja pakiet車w ---
echo "?? Instalacja pakiet車w OpenVPN, Easy-RSA i UFW..."
apt-get install -y openvpn easy-rsa ufw curl

# --- Tworzenie katalogu PKI ---
echo "?? Tworzenie katalogu PKI..."
make-cadir ~/openvpn-ca
cd ~/openvpn-ca

# --- Konfiguracja vars ---
echo "?? Konfiguracja Easy-RSA..."
cat > vars <<EOF
set_var EASYRSA_REQ_COUNTRY    "$COUNTRY"
set_var EASYRSA_REQ_PROVINCE   "$PROVINCE"
set_var EASYRSA_REQ_CITY       "$CITY"
set_var EASYRSA_REQ_ORG        "$ORG"
set_var EASYRSA_REQ_EMAIL      "$EMAIL"
set_var EASYRSA_REQ_OU         "$OU"
EOF

# --- Inicjalizacja PKI ---
echo "?? Inicjalizacja PKI..."
./easyrsa init-pki
echo -ne "\n" | ./easyrsa build-ca nopass

# --- Certyfikat serwera ---
echo "?? Generowanie certyfikatu serwera..."
./easyrsa gen-req server nopass
echo "yes" | ./easyrsa sign-req server server

# --- Diffie-Hellman i HMAC ---
echo "?? Generowanie Diffie-Hellman i HMAC..."
./easyrsa gen-dh
openvpn --genkey secret ta.key

# --- Kopiowanie certyfikat車w ---
echo "?? Kopiowanie certyfikat車w i kluczy do /etc/openvpn..."
cp pki/ca.crt pki/private/server.key pki/issued/server.crt pki/dh.pem ta.key /etc/openvpn/

# --- Konfiguracja serwera ---
echo "?? Tworzenie pliku konfiguracyjnego serwera..."
if [ -f /usr/share/doc/openvpn/examples/sample-config-files/server.conf.gz ]; then
    gunzip -c /usr/share/doc/openvpn/examples/sample-config-files/server.conf.gz > /etc/openvpn/server.conf
elif [ -f /usr/share/doc/openvpn/examples/sample-config-files/server.conf ]; then
    cp /usr/share/doc/openvpn/examples/sample-config-files/server.conf /etc/openvpn/server.conf
else
    echo "?? Brak przyk?adowego pliku server.conf. Tworzenie minimalnego..."
    cat > /etc/openvpn/server/server.conf <<EOF
port 1194
proto udp
dev tun
ca ca.crt
cert server.crt
key server.key
dh dh.pem
tls-auth ta.key 0
cipher AES-256-CBC
auth SHA256
server 10.8.0.0 255.255.255.0
ifconfig-pool-persist ipp.txt
keepalive 10 120
persist-key
persist-tun
user nobody
group nogroup
status openvpn-status.log
verb 3
EOF
fi

# --- W??czenie routingu IP ---
echo "?? W??czanie routingu IP..."
sed -i 's/#net.ipv4.ip_forward=1/net.ipv4.ip_forward=1/' /etc/sysctl.conf
sysctl -p

# --- Konfiguracja UFW ---
echo "?? Konfiguracja zapory UFW..."
ufw allow 1194/udp
ufw allow OpenSSH

IFACE=$(ip route | grep '^default' | awk '{print $5}')
cat <<EOF >> /etc/ufw/before.rules
*nat
:POSTROUTING ACCEPT [0:0]
-A POSTROUTING -s 10.8.0.0/8 -o $IFACE -j MASQUERADE
COMMIT
EOF

ufw disable || true
ufw enable || true

# --- Odmaskowanie i start serwera ---
echo "?? Odmaskowywanie i uruchamianie serwera OpenVPN..."
systemctl unmask openvpn@server
systemctl enable openvpn@server
systemctl start openvpn@server

# --- Sprawdzenie stanu us?ugi ---
echo "?? Sprawdzanie stanu us?ugi OpenVPN..."
if systemctl is-active --quiet openvpn@server; then
    echo "? Serwis OpenVPN dzia?a poprawnie"
else
    echo "?? Serwis OpenVPN nie dzia?a. Sprawd? logi: journalctl -u openvpn@server"
fi

# --- Tworzenie klienta ---
echo "?? Tworzenie certyfikatu klienta $CLIENT..."
./easyrsa gen-req $CLIENT nopass
echo "yes" | ./easyrsa sign-req client $CLIENT

# --- Przygotowanie katalogu klienta ---
if [ ! -d ~/client-configs/files ]; then
    echo "?? Tworzenie katalogu klienta..."
    mkdir -p ~/client-configs/files
fi

cp pki/ca.crt pki/issued/$CLIENT.crt pki/private/$CLIENT.key ta.key ~/client-configs/

# --- Generowanie pliku OVPN klienta ---
echo "?? Generowanie pliku OVPN dla $CLIENT..."
SERVER_IP=$(curl -s ifconfig.me)

cat > ~/client-configs/files/$CLIENT.ovpn <<'EOF'
client
dev tun
proto udp
remote '"$SERVER_IP"' 1194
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
'"$(cat ~/client-configs/ca.crt)"'
</ca>

<cert>
'"$(cat ~/client-configs/$CLIENT.crt)"'
</cert>

<key>
'"$(cat ~/client-configs/$CLIENT.key)"'
</key>

<tls-auth>
'"$(cat ~/client-configs/ta.key)"'
</tls-auth>
EOF

echo "? Instalacja zako里czona!"
echo "?? Plik klienta znajduje si? tutaj: ~/client-configs/files/$CLIENT.ovpn"
