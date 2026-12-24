#!/usr/bin/env bash
# Keeps a PCI Wi-Fi card powered during sleep by blocking D3cold (full power cut)
# on the card and on the PCI port above it. Adds one udev rule file, nothing else.
#
#   sudo ./install.sh              install (checks the logs for this bug first)
#   sudo ./install.sh --force      install even if the logs don't show this bug
#   ./install.sh status            show if the fix is active
#   sudo ./install.sh uninstall    remove the fix
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"
# shellcheck source=lib/common.sh
source lib/common.sh

die() { echo "Error: $*" >&2; exit 1; }
need_root() { [[ $EUID -eq 0 ]] || die "please run with sudo"; }

make_rule() {
  local v d
  v=$(<"$PCI/$1/vendor"); d=$(<"$PCI/$1/device")
  printf 'ACTION=="add", SUBSYSTEM=="pci", KERNEL=="%s", ATTR{vendor}=="%s", ATTR{device}=="%s", ATTR{d3cold_allowed}="0"\n' "$1" "$v" "$d"
}

set_d3cold() {   # value, address
  if [[ -e "$PCI/$2/d3cold_allowed" ]]; then echo "$1" > "$PCI/$2/d3cold_allowed"; fi
}

do_install() {
  need_root
  local cards card port dev tmp devs=()
  cards=$(wifi_cards)
  [[ -n "$cards" ]] || die "no PCI Wi-Fi card found. If it vanished after sleep, reboot and try again. USB Wi-Fi is not supported."

  load_kernel_log || true
  for card in $cards; do
    port=$(port_of "$card")
    analyze_card "$card" "$port"
    if [[ "$EVIDENCE" == strong ]]; then
      echo "Card $card: found this bug in your logs."
    elif [[ "$EVIDENCE" == weak ]]; then
      echo "Card $card: found errors after sleep that fit this bug."
    elif [[ "${1:-}" == --force ]]; then
      echo "Card $card: bug not found in the logs, installing anyway (--force)."
    else
      echo "Card $card: the logs of the last $LOG_DAYS days don't show this bug, skipping it."
      continue
    fi
    devs+=("$card"); [[ -n "$port" ]] && devs+=("$port")
  done
  [[ ${#devs[@]} -gt 0 ]] || die "nothing installed. Run ./check.sh for details, or use --force to try anyway."

  mkdir -p "$(dirname "$RULE")"
  tmp=$(mktemp)
  { echo "# wifi-suspend-fix: don't cut power (D3cold) to the Wi-Fi card during sleep"
    for dev in "${devs[@]}"; do make_rule "$dev"; done
  } > "$tmp"
  install -m 0644 "$tmp" "$RULE"; rm -f "$tmp"
  command -v restorecon >/dev/null 2>&1 && restorecon "$RULE" || true
  udevadm control --reload || echo "Note: udev reload failed, the rule will load after a reboot."
  for dev in "${devs[@]}"; do set_d3cold 0 "$dev"; done
  echo "Installed: $RULE"
  do_status
}

do_uninstall() {
  need_root
  [[ -f "$RULE" ]] || { echo "Not installed, nothing to do."; return; }
  local dev devs; devs=$(rule_devices)
  rm -f "$RULE"
  udevadm control --reload || true
  for dev in $devs; do set_d3cold 1 "$dev"; done
  echo "Removed. D3cold is allowed again, as before."
}

do_status() {
  local dev val ok=1 f="$SYS/power/suspend_stats/last_hw_sleep"
  if [[ ! -f "$RULE" ]]; then echo "Status: not installed"; return; fi
  for dev in $(rule_devices); do
    val=$(cat "$PCI/$dev/d3cold_allowed" 2>/dev/null || echo "device missing")
    echo "  $dev  d3cold_allowed: $val"
    [[ "$val" == 0 ]] || ok=0
  done
  if [[ $ok -eq 1 ]]; then echo "Status: active"; else echo "Status: installed but NOT active"; fi
  # Only yes/no: on some laptops this counter seems to wrap around after about 71 minutes.
  if [[ -r "$f" ]]; then
    if [[ "$(<"$f")" == 0 ]]; then echo "Deep sleep reached in the last sleep: no (normal if you haven't slept since boot)"
    else echo "Deep sleep reached in the last sleep: yes"; fi
  fi
  if grep -qsx Y "$SYS"/module/rtw89_pci/parameters/disable_{aspm_l1,aspm_l1ss,clkreq}; then
    echo "Note: rtw89 power saving is turned off (see /etc/modprobe.d). This may drain the battery during sleep. See docs/battery.md"
  fi
  return 0
}

case "${1:-install}" in
  install|--force) do_install "${1:-}" ;;
  uninstall) do_uninstall ;;
  status) do_status ;;
  *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
