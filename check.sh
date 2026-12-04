#!/usr/bin/env bash
set -euo pipefail

now=$(TZ=Europe/Berlin date +%H%M)
[[ ${TEST:-} == true ]] || sleep $((RANDOM % 180))

resp=$(curl -fsS --max-time 20 -A 'appointment-check' \
  "$API_URL&startDate=$(date +%F)&endDate=$(date -d '+6 months' +%F)")
first=$(jq -r '.availableDays[0].date // empty' <<<"$resp")
times=$(jq -r '[.availableDays[0].offices[]?.appointments[]?] | sort | .[]' <<<"$resp" \
  | while read -r t; do TZ=Europe/Berlin date -d "@$t" +%H:%M; done | paste -sd, -)
slot="${first:-none}${times:+ $times}"
echo "earliest: $slot"

if [[ -n $first ]]; then
  curl -fsS --max-time 20 -X POST "$PUBLISH_URL/ingest" \
    -H "Authorization: Bearer $PUBLISH_TOKEN" \
    -d "[[\"$(date -u +%FT%TZ)\",\"$first\",\"$times\"]]" >/dev/null || true
fi

if [[ ${TEST:-} == true ]]; then
  msg="Test OK, earliest: $slot"
elif [[ -n $first && $first < ${TARGET:-2027-01-20} ]]; then
  msg="Earlier slot: $slot"
elif [[ $now > 0659 && $now < 0715 ]]; then
  msg="Alive, earliest: $slot"
else
  exit 0
fi

curl -fsS -d "$msg" "https://ntfy.sh/$NTFY_TOPIC" >/dev/null
