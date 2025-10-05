--- README.md ---

# OpenVPN Menu for Ubuntu 24.04

Interaktywny skrypt Bash do zarządzania serwerem OpenVPN na Ubuntu 24.04.  
Pozwala instalować, zarządzać użytkownikami, naprawiać konfigurację NAT i OpenVPN oraz diagnozować działanie serwera.

## Funkcje
- Instalacja OpenVPN
- Zarządzanie użytkownikami
- Dodawanie nowych użytkowników
- Naprawa wpisów NAT (iptables/nftables)
- Naprawa konfiguracji OpenVPN
- Diagnostyka działania serwera OpenVPN

## Wymagania
- Ubuntu 24.04
- Bash
- systemd (`systemctl`)
- Skrypty w tym samym katalogu:
  - `install-openvpn.sh`
  - `manage-openvpn.sh`
  - `add-user.sh`
  - `fix-nat.sh`
  - `fix-config.sh`
  - `diagnose-openvpn.sh`

## Instalacja
1. Sklonuj repozytorium:
   ```bash
   git clone https://github.com/Minio00/openvpn-memu
   cd openvpn-memu
   ```
2. Upewnij się, że wszystkie skrypty mają prawa do wykonywania:
   ```bash
   chmod +x *.sh
   ```
3. Uruchom menu:
   ```bash
   bash menu.sh
   ```

## Użytkowanie
Po uruchomieniu `menu.sh` wybierz odpowiednią opcję, wpisując numer i zatwierdzając Enter.  
Menu automatycznie sprawdza, czy OpenVPN jest zainstalowany i uruchomiony.

## Licencja
Ten projekt jest dostępny na licencji MIT. Szczegóły w pliku [LICENSE](LICENSE).

--- LICENSE ---

MIT License

Copyright (c) 2025 Dominik Pomykała

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.

