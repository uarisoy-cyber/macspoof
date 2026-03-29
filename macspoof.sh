#!/usr/bin/env bash
set -euo pipefail

# Linux MAC changer for eth0 and/or en0
# Requires root privileges.

readonly SUPPORTED_INTERFACES=("eth0" "en0")

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    echo "[HATA] Bu script root olarak calismalidir."
    echo "Ornek: sudo ./mac_tool.sh"
    exit 1
  fi
}

require_ip_tool() {
  if ! command -v ip >/dev/null 2>&1; then
    echo "[HATA] 'ip' komutu bulunamadi. (iproute2 gerekli)"
    exit 1
  fi
}

iface_exists() {
  local iface="$1"
  ip link show "$iface" >/dev/null 2>&1
}

validate_mac() {
  local mac="$1"
  [[ "$mac" =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ ]]
}

# Locally administered + unicast MAC uretir.
generate_random_mac() {
  local first
  first=$(printf '%02x' $(( (RANDOM % 256 & 0xFC) | 0x02 )))
  printf '%s:%02x:%02x:%02x:%02x:%02x\n' \
    "$first" $((RANDOM % 256)) $((RANDOM % 256)) $((RANDOM % 256)) $((RANDOM % 256)) $((RANDOM % 256))
}

set_mac() {
  local iface="$1"
  local mac="$2"

  if ! iface_exists "$iface"; then
    echo "[UYARI] $iface bulunamadi, atlandi."
    return 0
  fi

  echo "[*] $iface kapatiliyor..."
  ip link set dev "$iface" down

  echo "[*] $iface MAC adresi $mac olarak ayarlaniyor..."
  ip link set dev "$iface" address "$mac"

  echo "[*] $iface aciliyor..."
  ip link set dev "$iface" up

  local current
  current=$(ip link show "$iface" | awk '/link\/ether/ {print $2}')
  echo "[OK] $iface guncel MAC: $current"
}

select_interfaces() {
  echo
  echo "Interface secimi:"
  echo "1) eth0"
  echo "2) en0"
  echo "3) eth0 ve en0"
  read -r -p "Secim (1/2/3): " choice

  case "$choice" in
    1) SELECTED_INTERFACES=("eth0") ;;
    2) SELECTED_INTERFACES=("en0") ;;
    3) SELECTED_INTERFACES=("eth0" "en0") ;;
    *)
      echo "[HATA] Gecersiz secim."
      exit 1
      ;;
  esac
}

run_custom_mode() {
  echo
  echo "[MODE] custom"
  for iface in "${SELECTED_INTERFACES[@]}"; do
    local new_mac
    new_mac=$(generate_random_mac)
    set_mac "$iface" "$new_mac"
  done
}

run_static_mode() {
  echo
  echo "[MODE] static"
  local static_mac
  read -r -p "Yazmak istedigin MAC adresi (xx:xx:xx:xx:xx:xx): " static_mac

  if ! validate_mac "$static_mac"; then
    echo "[HATA] Gecersiz MAC formati."
    exit 1
  fi

  for iface in "${SELECTED_INTERFACES[@]}"; do
    set_mac "$iface" "$static_mac"
  done
}

main() {
  require_root
  require_ip_tool

  echo "=== Linux MAC Tool ==="
  echo "1) custom (rastgele MAC uret ve ata)"
  echo "2) static (verdigim MAC'i ata)"
  read -r -p "Mod sec (1/2): " mode

  select_interfaces

  case "$mode" in
    1) run_custom_mode ;;
    2) run_static_mode ;;
    *)
      echo "[HATA] Gecersiz mod secimi."
      exit 1
      ;;
  esac

  echo
  echo "Islem tamamlandi."
}

main "$@"
