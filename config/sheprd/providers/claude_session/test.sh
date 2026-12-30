#!/usr/bin/env bash
# Checks what the status bar is told, using made-up sessions in a throwaway folder.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
record="$here/../../../../local/share/sheprd-status-bar/record.sh"
SHEPRD_STATUS_BAR_DIRECTORY="$(mktemp -d)"; export SHEPRD_STATUS_BAR_DIRECTORY
now="$(date +%s)"
save() { # pane, context, 5-hour share, seconds until it resets (the cache expires in a third of that)
	printf '{"model":{"display_name":"Opus"},"effort":{"level":"high"},"context_window":{"used_percentage":%s,"total_input_tokens":124000,"context_window_size":200000},"cost":{"total_cost_usd":3.214},"prompt_cache":{"expires_at":%s},"rate_limits":{"five_hour":{"used_percentage":%s,"resets_at":%s}}}' "$2" "$((now + $4 / 3))" "$3" "$((now + $4))" |
		HERDR_PANE_ID="$1" "$record"
}
report() { sleep 1.5 | /opt/homebrew/bin/bash "$here/sessions.sh" | tail -1; }
check() { [ "$(jq -c "$2" <<< "$1")" = "$3" ] || { echo "failed: $2 isn't $3 in $1" >&2; exit 1; }; }

save old:p1 10 99 -9000
check "$(report)" .five_hour '{"used":0}'
save new:p1 62 42 9060
save idle:p1 5 40 9061
line="$(report)"
check "$line" .five_hour '{"used":42,"left":"2h 31m"}'
check "$line" '.panes["new:p1"]' '{"model":"Opus","effort":"high","context":62,"tokens":124000,"window":200000,"cost":3.214,"cache":"51m"}'
check "$line" '.panes["old:p1"].cache' '"cold"'
echo '{"model":{"display_name":"Opus"}}' | HERDR_PANE_ID="" "$record"
[ "$(find "$SHEPRD_STATUS_BAR_DIRECTORY" -name '*.json' | wc -l)" -eq 3 ] || { echo "failed: saved a session outside Herdr" >&2; exit 1; }
echo ok
