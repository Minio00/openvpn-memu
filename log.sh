#!/usr/bin/env bash
# /root/ovpn/log.sh
# Skrypt do Ubuntu 24.04
# - przeszukuje pliki .conf i logi OpenVPN
# - wypisuje zalogowanych użytkowników w tabelach

set -euo pipefail
IFS=$'\n\t'

ROOTS=(/etc /var/log /etc/openvpn /etc/openvpn/server /root/ovpn /var/log/openvpn /home)
CONF_FILES=()
LOG_PATHS=()
CANDIDATES=()
TMPFILES=()

cleanup() {
    for f in "${TMPFILES[@]:-}"; do [[ -f "$f" ]] && rm -f "$f"; done
}
trap cleanup EXIT

# ---------------------------------------
# Funkcja: znajdź pliki .conf
# ---------------------------------------
discover_confs() {
    for root in "${ROOTS[@]}"; do
        [ -d "$root" ] || continue
        while IFS= read -r f; do
            CONF_FILES+=("$f")
        done < <(find "$root" -type f -name '*.conf' -readable 2>/dev/null || true)
    done

    # Typowe pliki konfiguracyjne
    for p in /etc/openvpn/server.conf /etc/openvpn/server/server.conf; do
        [ -f "$p" ] && [ -r "$p" ] && CONF_FILES+=("$p")
    done

    # Usuń duplikaty
    declare -A seen
    TMP=()
    for c in "${CONF_FILES[@]}"; do
        if [ -n "$c" ] && [ -r "$c" ] && [ -z "${seen[$c]:-}" ]; then
            TMP+=("$c")
            seen[$c]=1
        fi
    done
    CONF_FILES=("${TMP[@]}")
}

# ---------------------------------------
# Funkcja: wyciągnij ścieżki logów z pliku .conf
# ---------------------------------------
extract_log_paths_from_conf() {
    local conf="$1"
    local paths=()

    while IFS= read -r line || [ -n "$line" ]; do
        line="${line#"${line%%[![:space:]]*}"}"
        [[ -z "$line" ]] && continue
        case "$line" in
            \#*|;*) continue 
        esac

        if [[ "$line" =~ ^([[:alnum:]-_]+)[[:space:]]+(.+)$ ]]; then
            local directive="${BASH_REMATCH[1]}"
            local rest="${BASH_REMATCH[2]}"
            local directive_lc
            directive_lc="$(echo "$directive" | tr '[:upper:]' '[:lower:]')"

            case "$directive_lc" in
                status|log|log-append)
                    local token=""
                    if [[ "$rest" =~ ^\"([^\"]+)\" ]]; then
                        token="${BASH_REMATCH[1]}"
                    elif [[ "$rest" =~ ^\'([^\']+)\' ]]; then
                        token="${BASH_REMATCH[1]}"
                    else
                        token="$(echo "$rest" | awk '{print $1}')"
                    fi
                    [[ "$token" == /* ]] && paths+=("$token")
                    ;;
            esac
        fi
    done < "$conf"

    for p in "${paths[@]}"; do LOG_PATHS+=("$p"); done
}

# ---------------------------------------
# Funkcja: nagłówek tabeli użytkowników
# ---------------------------------------
print_table_header() {
    printf "%-30s | %-20s | %-20s | %s\n" "USER" "REAL_ADDR" "CONNECTED_SINCE" "EXTRA"
    printf -- '%.0s-' {1..100}
    printf "\n"
}

# ---------------------------------------
# Przetwarzanie plików .conf
# ---------------------------------------
discover_confs

if [ ${#CONF_FILES[@]} -eq 0 ]; then
    echo "Nie znaleziono plików konfiguracyjnych OpenVPN."
else
    echo "Znalezione pliki konfiguracyjne (${#CONF_FILES[@]}):"
    for conf in "${CONF_FILES[@]}"; do
        echo
        echo "-> $conf"
        grep -Ei '^\s*(status|log|log-append)\b' "$conf" 2>/dev/null || echo "  (brak dyrektyw status/log/log-append)"
        extract_log_paths_from_conf "$conf"
    done
fi

# ---------------------------------------
# Dodaj logi z konfiguracji do kandydatów
# ---------------------------------------
for p in "${LOG_PATHS[@]:-}"; do
    if [ -f "$p" ] && [ -r "$p" ]; then
        CANDIDATES+=("$p")
    else
        shopt -s nullglob
        for m in $p; do
            [ -f "$m" ] && [ -r "$m" ] && CANDIDATES+=("$m")
        done
        shopt -u nullglob
    fi
done

# ---------------------------------------
# Heurystyka: dodatkowe logi przez zawartość
# ---------------------------------------
while IFS= read -r f; do
    CANDIDATES+=("$f")
done < <(find "${ROOTS[@]}" -type f -readable 2>/dev/null \
    -exec grep -IlE "OpenVPN|CLIENT_LIST|Peer Connection Initiated with|AUTH:|VERIFY OK|TLS" {} + 2>/dev/null || true)

# Usuń duplikaty
declare -A seen2
TMP=()
for c in "${CANDIDATES[@]}"; do
    if [ -n "$c" ] && [ -z "${seen2[$c]:-}" ]; then
        TMP+=("$c")
        seen2[$c]=1
    fi
done
CANDIDATES=("${TMP[@]}")

[ ${#CANDIDATES[@]} -gt 0 ] || { echo "Nie znaleziono plików logów."; exit 0; }

# ---------------------------------------
# Parsowanie logów i wypisanie tabeli
# ---------------------------------------
for f in "${CANDIDATES[@]}"; do
    echo
    echo "== Plik: $f =="
    [ -s "$f" ] || { echo "  (plik pusty lub nieczytelny)"; continue; }

    # status file
    if grep -q "^CLIENT_LIST," "$f"; then
        print_table_header
        awk -F',' '/^CLIENT_LIST,/ { name=$2; addr=$3; since=$6; if(since=="") since="-"; printf "%-30s | %-20s | %-20s | %s\n", name, addr, since, "CLIENT_LIST"}' "$f" \
            | column -t -s "|" || true
        continue
    fi

    # inne heurystyki
    TMP="$(mktemp)"
    TMPFILES+=("$TMP")
    {
        grep -oE "CN=[A-Za-z0-9._-]+" "$f" 2>/dev/null | sed 's/CN=//' | awk '{print $0 " | - | - | CN"}'
        grep -iE "Common Name[:=]" "$f" 2>/dev/null | sed -E 's/.*[Cc]ommon [Nn]ame[:=] *//' | awk '{print $0 " | - | - | CommonName"}'
        grep -E "Peer Connection Initiated with" "$f" 2>/dev/null | sed -nE 's/.*\[(.*)\].*/- | \1 | - | PeerConnection/p'
        grep -oEi "username[: ]*'?[A-Za-z0-9._-]+'?|user[: ]*[A-Za-z0-9._-]+" "$f" 2>/dev/null \
            | sed -E "s/.*[':]?([A-Za-z0-9._-]+)[' ]?/\1/" \
            | awk '{print $0 " | - | - | username"}'
    } > "$TMP"

    if [ -s "$TMP" ]; then
        print_table_header
        awk 'NF' "$TMP" | awk '!seen[$0]++' | sed '1d' | column -t -s "|" || true
    else
        echo "  Brak wykrywalnych wzorców w tym pliku."
    fi
    rm -f "$TMP"
done

echo
echo "Koniec. Sprawdzono confy: ${#CONF_FILES[@]}, plików logów: ${#CANDIDATES[@]}"
