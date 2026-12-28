#!/usr/bin/env bash
# Prints the workspaces as one line of JSON, whenever they change.
# Besides Herdr's list command, it only runs herdr-group: to nest a dragged row, or to park one.
# Sheprd's demo hides the real Herdr and home folder, so this names them.
home="/Users/$(id -un)"
export HERDR_SOCKET_PATH="${TREE_DATA_SOCKET:-$home/.config/herdr/herdr.sock}"
herdr=/opt/homebrew/bin/herdr

# Runs what the sidebar asked for: { nest, parent }, { nest } to clear the parent, or { park, on }. It also
# answers { settled } with the same number, once a row that was let go has had time to glide into place.
settled=null
ask() {
	local command id parent args
	IFS=$'\t' read -r command id parent < <(/usr/bin/jq -r '.message |
		if .park then [(if .on then "park" else "unpark" end), .park, ""]
		elif .settled then ["settled", (.settled | tostring), ""]
		elif .nest then [(if .parent then "nest" else "unnest" end), .nest, .parent // ""]
		else empty end | @tsv' <<< "$1" 2> /dev/null)
	[[ "$id" =~ ^[A-Za-z0-9]+$ && "$parent" =~ ^[A-Za-z0-9]*$ ]] || return
	if [ "$command" = settled ]; then
		# Much longer than the glide, since nothing is waiting for it.
		{ sleep 0.6; echo "settled $id"; } >&3 &
		return
	fi
	args=("$command" --workspace "$id")
	[ "$command" = nest ] && args+=(--parent "$parent")
	env -i HOME="$home" PATH="$home/.local/bin:/opt/homebrew/bin:/usr/bin:/bin" HERDR_SOCKET_PATH="$HERDR_SOCKET_PATH" \
		${TREE_DATA_STATE:+HERDR_PLUGIN_STATE_DIR="$TREE_DATA_STATE"} "$home/.local/bin/herdr-group" "${args[@]}" >&2
}

# One stream of what to do next: "ask <message>" from the sidebar, "changed" from Herdr, and "quit"
# once Sheprd closes.
pipe="$(mktemp -u)"
mkfifo "$pipe"
exec 3<> "$pipe" 4<&0
rm "$pipe"
[ "$(ps -o pgid= -p $$ | tr -d ' ')" != $$ ] || trap 'trap - TERM; kill 0' EXIT
{
	while IFS= read -r line; do printf 'ask %s\n' "$line"; done <&4
	echo quit
} >&3 &
events='["workspace.created","workspace.updated","workspace.renamed","workspace.closed","workspace.focused","workspace.moved","workspace.reordered","workspace.metadata_updated","pane.agent_detected"]'
subscribe="$(/usr/bin/jq -nc --argjson events "$events" '{ id: "tree", method: "events.subscribe", params: { subscriptions: ($events | map({ type: . })) } }')"
while true; do
	{ echo "$subscribe"; sleep 86400; } | nc -U "$HERDR_SOCKET_PATH" 2> /dev/null | while read -r _; do echo changed; done
	sleep 2
done >&3 &

last=""
while true; do
	now="$(/usr/bin/jq -nc --argjson settled "$settled" --slurpfile spaces <("$herdr" workspace list) '
		{ settled: $settled, workspaces: [
			$spaces[0].result.workspaces | sort_by(.number)[] | (.tokens // {}) as $t |
			{
				id: .workspace_id, name: .label, focused,
				project: ($t.project // ""),
				parent: $t.parent,
				status: .agent_status, parked: $t.parked, watching: $t.watching,
				pulls: ([$t | to_entries[] | select(.key | startswith("pull_request_status_")) |
					{ key: (.key | ltrimstr("pull_request_status_")), value: (.value | [scan("[0-9]+")] | last | tonumber? // 1) }] | from_entries | if . == {} then null else . end)
			} | with_entries(select(.value != null))
		] }' 2> /dev/null)"
	if [ -n "$now" ] && [ "$now" != "$last" ]; then
		printf '%s\n' "$now"
		last="$now"
	fi
	# Waits for the next thing to do, then takes everything that came with it. Looks again every few
	# seconds anyway, for what Herdr doesn't announce.
	wait=5
	while IFS= read -r -t "$wait" line <&3; do
		case "$line" in
			quit) exit 0 ;;
			"ask "*) ask "${line#ask }"; last="" ;;
			"settled "*) settled="${line#settled }" ;;
		esac
		wait=0.03
	done
done
