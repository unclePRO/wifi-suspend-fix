#!/usr/bin/env bash
# Collects Wi-Fi / Bluetooth suspend info. Read-only: changes no settings, needs no sudo.
# Usage: bash collect-logs.sh before   (while Wi-Fi works)
#        bash collect-logs.sh after    (after waking, BEFORE rebooting)
set -u

SYS="${SYS_ROOT:-/sys}"
OUT="${OUT_DIR:-$HOME/wifi-suspend-logs}"
STATE="$OUT/.state"
mode="${1:-}"

case "$mode" in
  before|after) ;;
  *) echo "Usage: bash $0 before|after" >&2; exit 2 ;;
esac

read_file() { cat "$1" 2>/dev/null || echo "n/a"; }
title() { printf '\n===== %s =====\n' "$1"; }
run() { title "$*"; if command -v "$1" >/dev/null 2>&1; then "$@" 2>&1; else echo "$1 is not installed"; fi; }

# Hide MAC addresses, UUIDs, USB serial numbers and the hostname.
redact() {
  local h; h=$(uname -n)
  sed -E \
    -e 's/\b([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}\b/<mac>/g' \
    -e 's/\bwlx[0-9a-f]{12}\b/<wlx-mac>/g' \
    -e 's/\b[0-9A-Fa-f]{8}-([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}\b/<uuid>/g' \
    -e 's/(SerialNumber: ).*/\1<serial>/' |
  if [[ "$h" =~ ^[A-Za-z0-9.-]{4,}$ && "$h" != localhost* && "$h" != fedora ]]; then
    sed "s/${h//./\\.}/<host>/g"
  else cat; fi
}

find_wifi() {   # PCI class 0x0280xx = wireless network card
  local d
  for d in "$SYS"/bus/pci/devices/*; do
    [[ "$(read_file "$d/class")" == 0x0280* ]] && { basename "$d"; return 0; }
  done
  return 1
}

find_bt() {     # USB interface class e0/01/01 = Bluetooth; prints the USB device name
  local i n
  for i in "$SYS"/bus/usb/devices/*:*; do
    [[ "$(read_file "$i/bInterfaceClass")" == e0 &&
       "$(read_file "$i/bInterfaceSubClass")" == 01 &&
       "$(read_file "$i/bInterfaceProtocol")" == 01 ]] || continue
    n=$(basename "$i"); echo "${n%%:*}"; return 0
  done
  return 1
}

show_pci() {
  local d="$SYS/bus/pci/devices/$1" f r
  title "$2: $1"
  [[ -e "$d" ]] || { echo "NOT ON THE PCI BUS"; return; }
  for f in power_state d3cold_allowed vendor device subsystem_vendor subsystem_device enable \
           current_link_speed current_link_width power/control power/runtime_status power/wakeup \
           firmware_node/path firmware_node/power_state firmware_node/real_power_state; do
    printf '%-34s %s\n' "$f" "$(read_file "$d/$f")"
  done
  for r in "$d"/firmware_node/power_resources_*/*; do
    [[ -e "$r/path" ]] && printf '%-34s %s\n' "$(basename "$(dirname "$r")")" "$(read_file "$r/path")"
  done
}

show_usb() {
  local d="$SYS/bus/usb/devices/$1" f
  title "Bluetooth USB device: $1"
  [[ -e "$d" ]] || { echo "NOT ON THE USB BUS"; return; }
  for f in idVendor idProduct product power/control power/runtime_status power/persist power/wakeup; do
    printf '%-34s %s\n' "$f" "$(read_file "$d/$f")"
  done
}

mkdir -p "$OUT" || exit 1
boot=$(read_file /proc/sys/kernel/random/boot_id)
wifi=$(find_wifi) || wifi=""
bt=$(find_bt) || bt=""
port="" old_boot="" old_wifi="" old_bt=""

if [[ "$mode" == before ]]; then
  if [[ -n "$wifi" ]]; then
    port=$(basename "$(dirname "$(readlink -f "$SYS/bus/pci/devices/$wifi")")")
  fi
  if [[ -z "$wifi" ]]; then
    echo "No PCI Wi-Fi card found. If it already vanished, reboot and run 'before' again." >&2
  fi
  printf '%s\n%s\n%s\n%s\n' "$boot" "$wifi" "$port" "$bt" > "$STATE"
else
  if [[ -f "$STATE" ]]; then
    { read -r old_boot; read -r old_wifi; read -r port; read -r old_bt; } < "$STATE"
  else
    echo "Note: no 'before' data found, collecting what is possible." >&2
  fi
  if [[ -n "$old_boot" && "$old_boot" != "$boot" ]]; then
    echo "WARNING: you rebooted since 'before'. Please run before -> sleep -> after without a reboot." >&2
  fi
fi

report="$OUT/$mode.txt"
{
  echo "mode: $mode"
  date
  [[ -n "$old_boot" && "$old_boot" != "$boot" ]] && echo "WARNING: rebooted since 'before'"
  title "System"
  echo "laptop:    $(read_file "$SYS/class/dmi/id/product_name")"
  echo "bios:      $(read_file "$SYS/class/dmi/id/bios_version")"
  echo "kernel:    $(uname -r)"
  echo "mem_sleep: $(read_file "$SYS/power/mem_sleep")"
  echo "cmdline:   $(read_file /proc/cmdline)"

  # power state is read first, because lspci itself may wake a sleeping card
  show_pci "${wifi:-${old_wifi:-none}}" "Wi-Fi card"
  show_pci "${port:-none}" "PCI port above the Wi-Fi card"
  show_usb "${bt:-${old_bt:-none}}"

  run lspci -nnk
  run lsusb
  run rfkill list
  run ip -br link
  run rpm -q linux-firmware realtek-firmware

  title "Loaded modules"
  grep -E '^(rtw|btusb|btrtl|bluetooth|mac80211|cfg80211)' /proc/modules 2>/dev/null | cut -d' ' -f1-4
  title "rtw89 options in use"
  grep -H . "$SYS"/module/rtw89*/parameters/* 2>/dev/null || echo "none"

  title "Old fixes still on this system"
  grep -rHiE 'rtw|btusb|d3cold|aspm' /etc/modprobe.d /etc/udev/rules.d /etc/tmpfiles.d 2>/dev/null
  ls -l /etc/systemd/system-sleep /usr/lib/systemd/system-sleep 2>/dev/null
  grep -lsiE 'rtw|btusb|d3cold|pci/rescan' /etc/systemd/system/*.service

  title "Kernel log of this boot"
  journalctl -k -b --no-hostname --no-pager -o short-precise 2>&1
} | redact > "$report"
sync

echo "Saved: $report"
[[ -n "$wifi" ]] && echo "Wi-Fi card on PCI bus:   yes ($wifi)" || echo "Wi-Fi card on PCI bus:   NO"
[[ -n "$bt" ]] && echo "Bluetooth on USB bus:    yes ($bt)" || echo "Bluetooth on USB bus:    NO"
if [[ $(grep -c . <(sed -n '/Kernel log of this boot/,$p' "$report")) -lt 50 ]]; then
  echo "Note: the kernel log looks very short. Your user may not be allowed to read it."
fi
exit 0
