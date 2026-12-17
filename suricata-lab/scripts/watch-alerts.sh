#!/usr/bin/env bash
#
# Перегляд алертів Suricata у реальному часі (виконувати на ЦІЛІ).
#   sudo watch-alerts            -> fast.log + розбірливі алерти з eve.json
#   sudo watch-alerts raw        -> лише fast.log
#
set -euo pipefail
FAST=/var/log/suricata/fast.log
EVE=/var/log/suricata/eve.json

if [ "${1:-}" = "raw" ]; then
  exec tail -f "$FAST"
fi

echo "[*] fast.log + eve.json (Ctrl-C щоб вийти)"
echo "---------------------------------------------"
# Паралельно: сирий fast.log і красиві алерти з eve.json.
tail -n0 -f "$EVE" \
  | jq -r 'select(.event_type=="alert")
           | "\(.timestamp)  \(.src_ip):\(.src_port) -> \(.dest_ip):\(.dest_port)  [sid \(.alert.signature_id)]  \(.alert.signature)"'
