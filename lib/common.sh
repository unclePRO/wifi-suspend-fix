# shellcheck shell=bash
# Shared by check.sh and install.sh. Not meant to be run directly.

SYS="${SYS_ROOT:-/sys}"
RULE="${RULE_FILE:-/etc/udev/rules.d/99-wifi-suspend-fix.rules}"
PCI="$SYS/bus/pci/devices"
LOG_DAYS=30
ADDR_RE='^[0-9a-f]{4,}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$'

wifi_cards() {   # PCI class 0x0280xx = wireless card
  local d
  for d in "$PCI"/*; do
    [[ -r "$d/class" && "$(<"$d/class")" == 0x0280* ]] && basename "$d"
  done
  return 0
}

port_of() {      # prints the PCI port above a card, or nothing
  local p; p=$(basename "$(dirname "$(readlink -f "$PCI/$1")")")
  [[ "$p" =~ $ADDR_RE ]] && echo "$p"
  return 0
}

d3cold_of() { cat "$PCI/$1/d3cold_allowed" 2>/dev/null || echo "missing"; }

rule_devices() { sed -nE 's/.*KERNEL=="([^"]+)".*/\1/p' "$RULE" 2>/dev/null || true; }

load_kernel_log() {   # saves the kernel log to $KLOG; fails if it can't be read
  KLOG=$(mktemp)
  trap 'rm -f "$KLOG"' EXIT
  journalctl _TRANSPORT=kernel --since "-${LOG_DAYS}days" --no-pager -q -o cat > "$KLOG" 2>/dev/null || true
  [[ -s "$KLOG" ]]
}

# Looks for failed wake-ups of one card. Arguments: card address, port address (may be empty).
# Sets: SLEEPS (sleeps found), FAILED (sleeps with card errors), LAST_BAD (1 if the last one failed),
#       EVIDENCE (strong, weak or none), SAMPLE (one matching log line)
analyze_card() {
  local out
  out=$(awk -v card="$1: " -v port="${2:-none}: " '
    function hit(level) {
      if (slept && !counted) { failed++; counted = 1; last_bad = 1 }
      if (level > best) { best = level; sample = $0 }
    }
    /^Linux version /  { slept = 0; next }
    /PM: suspend entry/ { slept = 1; counted = 0; last_bad = 0; sleeps++; next }
    index($0, card) {
      if ($0 ~ /not ready [0-9]+ms after resume; giving up/ ||
          $0 ~ /Unable to change power state from D3cold/) hit(2)
      else if (slept && $0 ~ /mac preinit fail|failed to write DBI register|xtal si not ready|driver own failed|device inaccessible/) hit(1)
    }
    slept && index($0, "pcieport " port) && /retraining non-functional|Link Active not set/ { hit(1) }
    END { printf "%d\n%d\n%d\n%d\n%s\n", sleeps, failed, last_bad, best, sample }
  ' "$KLOG")
  { read -r SLEEPS; read -r FAILED; read -r LAST_BAD; read -r EVIDENCE; IFS= read -r SAMPLE || true; } <<< "$out"
  case "$EVIDENCE" in 2) EVIDENCE=strong ;; 1) EVIDENCE=weak ;; *) EVIDENCE=none ;; esac
}

# Prints "address vendor:device" of Wi-Fi cards that were there at boot but are gone now.
vanished_cards() {
  local addr id
  awk '/^Linux version / { n = 0 }
       /^pci / && / class 0x0280/ { a = $2; sub(/:$/, "", a); id = $3; gsub(/[][]/, "", id); list[++n] = a " " id }
       END { for (i = 1; i <= n; i++) print list[i] }' "$KLOG" |
  while read -r addr id; do [[ -e "$PCI/$addr" ]] || echo "$addr $id"; done
}
