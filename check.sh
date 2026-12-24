#!/usr/bin/env bash
# Checks if your Wi-Fi problem after sleep is one that install.sh can fix.
# Read-only: it changes nothing. Run it after waking up, before you reboot.
#
#   ./check.sh
#
# Exit codes: 0 = likely or maybe fixable, or the fix is already working
#             1 = this fix won't help, or this bug was not found
#             3 = can't tell yet
set -uo pipefail
cd "$(dirname "$(readlink -f "$0")")" || exit 3
# shellcheck source=lib/common.sh
source lib/common.sh

case "${1:-}" in
  "") ;;
  *) sed -n '2,9s/^# \{0,1\}//p' "$0"; [[ "$1" == -h || "$1" == --help ]] && exit 0; exit 2 ;;
esac

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  B=$'\e[1m' D=$'\e[2m' G=$'\e[32m' Y=$'\e[33m' R=$'\e[31m' N=$'\e[0m'
else B='' D='' G='' Y='' R='' N=''; fi

row()     { printf '  %s  %-14s %s\n' "$1" "$2" "$3"; }
good()    { row "${G}ok${N}" "$1" "$2"; }
bad()     { row "${R}!!${N}" "$1" "$2"; }
unsure()  { row "${Y}??${N}" "$1" "$2"; }
verdict() { printf '\n  %s%s%s\n' "$B$1" "$2" "$N"; shift 2; printf '  %s\n' "$@"; echo; }

card_name() {
  local name="" drv
  command -v lspci >/dev/null 2>&1 && name=$(lspci -s "$1" 2>/dev/null | sed -E 's/^[^ ]+ [^:]+: //; s/ \(rev .*//')
  [[ -n "$name" ]] || name="card $(<"$PCI/$1/vendor"):$(<"$PCI/$1/device")"
  drv=$(basename "$(readlink "$PCI/$1/driver" 2>/dev/null)" 2>/dev/null)
  echo "$name${drv:+, driver $drv}"
}

printf '\n  %swifi-suspend-fix check%s\n\n' "$B" "$N"

if ! load_kernel_log; then
  unsure "Logs" "can't read the kernel log"
  verdict "$Y" "CAN'T TELL YET" "Run it again with sudo:  sudo ./check.sh"
  exit 3
fi

cards=$(wifi_cards)
gone=$(vanished_cards)

if [[ -z "$cards" ]]; then
  if [[ -n "$gone" ]]; then
    bad "Wi-Fi card" "was there at boot, now gone from the PCI bus (${gone//$'\n'/, })"
    if awk '/^Linux version / { s = 0 } /PM: suspend entry/ { s = 1 } END { exit !s }' "$KLOG"; then
      verdict "$Y" "MAYBE FIXABLE" "The card vanished after sleep. That fits this bug, but other causes are possible." \
        "Next: reboot so the card comes back, then run  sudo ./install.sh --force"
      exit 0
    fi
    verdict "$Y" "NOT THIS BUG, AS FAR AS I CAN SEE" "The card vanished without a sleep. This fix is only for sleep problems."
    exit 1
  fi
  bad "Wi-Fi card" "no PCI Wi-Fi card found"
  verdict "$R" "THIS FIX WON'T HELP" "It only works for PCI Wi-Fi cards. USB Wi-Fi is not supported." \
    "If your card vanished in an earlier session, reboot and follow the check steps in the README."
  exit 1
fi

# With more than one card, the best result wins.
result=1
for card in $cards; do
  port=$(port_of "$card")
  cold="$(d3cold_of "$card")"
  analyze_card "$card" "$port"
  good "Wi-Fi card" "$(card_name "$card")"

  active=0
  if grep -qxF "$card" <<< "$(rule_devices)"; then
    active=1
    for dev in $(rule_devices); do [[ "$(d3cold_of "$dev")" == 0 ]] || active=0; done
  fi

  case "$cold" in
    1) unsure "D3cold" "allowed, so its power can be cut during sleep" ;;
    0) good "D3cold" "blocked, so its power stays on during sleep" ;;
    *) bad "D3cold" "this card has no D3cold setting" ;;
  esac
  if [[ $SLEEPS -eq 0 ]]; then unsure "Sleep" "no sleep found in the last $LOG_DAYS days"
  else good "Sleep" "$SLEEPS found in the last $LOG_DAYS days"; fi
  if [[ "$EVIDENCE" != none ]]; then
    if [[ $FAILED -gt 0 ]]; then bad "Wake-up" "card errors after $FAILED of $SLEEPS sleeps"
    else bad "Wake-up" "the card had trouble powering up"; fi
    printf '      %s%s%s\n' "$D" "${SAMPLE:0:110}" "$N"
  elif [[ $SLEEPS -gt 0 ]]; then good "Wake-up" "no card errors found"; fi

  if [[ $active -eq 1 && $SLEEPS -gt 0 && $LAST_BAD -eq 1 ]]; then
    verdict "$Y" "INSTALLED, NOW TEST IT" "The last sleep had errors. If that was before you installed the fix, that's normal:" \
      "sleep once more and run this again. If the errors come back, see docs/troubleshooting.md"
    [[ $result -eq 1 ]] && result=3
  elif [[ $active -eq 1 ]]; then
    verdict "$G" "THE FIX IS ACTIVE" "Nothing to do. Errors shown above, if any, are from earlier sleeps."; result=0
  elif [[ "$cold" == missing ]]; then
    verdict "$R" "THIS FIX WON'T HELP" "There is no D3cold setting to change for this card."
  elif [[ "$cold" == 0 ]]; then
    verdict "$Y" "D3COLD IS ALREADY BLOCKED" "Something else on your system already does what this fix does." \
      "If Wi-Fi still disappears after sleep, the cause is something else."
  elif [[ "$EVIDENCE" == strong ]]; then
    verdict "$G" "LIKELY FIXABLE" "Your card failed to power up again. This is the bug that this fix is made for." "Next:  sudo ./install.sh"; result=0
  elif [[ "$EVIDENCE" == weak ]]; then
    verdict "$Y" "MAYBE FIXABLE" "Your card had errors after sleep. They fit this bug, but other causes are possible." \
      "Next:  sudo ./install.sh   (undo it with  sudo ./install.sh uninstall)"; result=0
  elif [[ $SLEEPS -eq 0 ]]; then
    verdict "$Y" "CAN'T TELL YET" "Sleep the laptop for about 3 minutes, wake it, and run this again before you reboot."
    [[ $result -eq 1 ]] && result=3
  else
    verdict "$Y" "NOT THIS BUG, AS FAR AS I CAN SEE" "The card shows no errors after sleep." \
      "If Wi-Fi is gone right now, see docs/troubleshooting.md"
  fi
done
exit "$result"
