# README.md

# OpenVPN Menu for Ubuntu 24.04

Interaktywny skrypt Bash do zarządzania serwerem OpenVPN na Ubuntu 24.04. Pozwala instalować, zarządzać użytkownikami, naprawiać konfigurację NAT i OpenVPN oraz diagnozować działanie serwera.

## Funkcje
- Instalacja OpenVPN
- Zarządzanie użytkownikami
- Dodawanie nowych użytkowników
- Naprawa wpisów NAT (iptables/nftables)
- Naprawa konfiguracji OpenVPN
- Diagnostyka działania serwera OpenVPN
- Automatyczne pobieranie i aktualizacja wymaganych skryptów z GitHub

## Wymagania
- Ubuntu 24.04
- Bash
- systemd (`systemctl`)
- Dostęp do internetu (do pobrania skryptów z GitHub)

## Instalacja i użycie
1. Pobierz skrypt `menu.sh` z repozytorium:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/Minio00/openvpn-memu/main/menu.sh -o menu.sh
   chmod +x menu.sh
   ```
2. Uruchom menu jako root lub przez sudo:
   ```bash
   sudo ./menu.sh
   ```
3. Menu automatycznie pobierze brakujące skrypty i zaktualizuje je, jeśli są nowsze wersje.

## Licencja
Projekt jest dostępny na licencji MIT. Szczegóły w pliku LICENSE.

