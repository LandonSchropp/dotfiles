#!/usr/bin/env bash
# Prints every Claude session's numbers and the account's limits as one line of JSON, whenever they
# change. Stops once Sheprd closes its input.
directory="${SHEPRD_STATUS_BAR_DIRECTORY:-/Users/$(id -un)/.local/state/sheprd-status-bar}"
mkdir -p "$directory"
find "$directory" -name '*.json' -mtime +7 -delete

# The limits belong to the account, so every session reports them, but an idle one's are old. The
# newest are those that reset last, then those with the most used. Their reset times can differ by a
# few seconds, so they're compared to the nearest ten minutes.
read_sessions() {
	find "$directory" -name '*.json' -exec /usr/bin/jq -c '{ pane: (input_filename | split("/") | last | rtrimstr(".json")), it: . }' {} + 2> /dev/null |
		/usr/bin/jq -sc --argjson now "$1" '
			def left: (. / 60 | ceil) as $m | ($m / 60 | floor) as $h |
				if $h >= 24 then "\($h / 24 | floor)d \($h % 24)h" elif $h > 0 then "\($h)h \($m % 60)m" else "\($m)m" end;
			def newest: map(select(.used_percentage != null and .resets_at != null)) | if . == [] then null else
				max_by([(.resets_at / 600 | round), .used_percentage]) |
				if .resets_at <= $now then { used: 0 } else { used: .used_percentage, left: (.resets_at - $now | left) } end end;
			{
				panes: (map({ key: .pane, value: (.it | if .cache_expires then .cache = (.cache_expires - $now | if . > 0 then left else "cold" end) else . end |
					del(.five_hour, .week, .cache_expires)) }) | from_entries),
				five_hour: (map(.it.five_hour // empty) | newest),
				week: (map(.it.week // empty) | newest)
			} | with_entries(select(.value != null))'
}

last="" minute="" stamp="$(mktemp)"
trap 'rm -f "$stamp"' EXIT
while true; do
	printf -v now '%(%s)T' -1
	if [ "$directory" -nt "$stamp" ] || [ "$minute" != $((now / 60)) ]; then
		touch "$stamp"
		minute=$((now / 60))
		line="$(read_sessions "$now")"
		if [ -n "$line" ] && [ "$line" != "$last" ]; then
			printf '%s\n' "$line"
			last="$line"
		fi
	fi
	# Waits a second. Input that ends means Sheprd closed.
	read -r -t 1 _
	[ $? = 1 ] && exit 0
done
