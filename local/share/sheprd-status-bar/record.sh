#!/usr/bin/env bash
# Saves a Claude session's model, context and limits for Sheprd's status bar, in a file named after its
# Herdr pane. Reads them as JSON, in the shape Claude Code gives a status line.
set -euo pipefail
[[ "${HERDR_PANE_ID:-}" =~ ^[A-Za-z0-9:_-]+$ ]] || exit 0
directory="${SHEPRD_STATUS_BAR_DIRECTORY:-$HOME/.local/state/sheprd-status-bar}"
mkdir -p "$directory"
temporary="$(mktemp "$directory/.XXXXXX")"
trap 'rm -f "$temporary"' EXIT
/usr/bin/jq -c '{
	model: .model.display_name, effort: .effort.level, context: .context_window.used_percentage,
	tokens: .context_window.total_input_tokens, window: .context_window.context_window_size,
	cost: .cost.total_cost_usd, cache_expires: .prompt_cache.expires_at,
	five_hour: .rate_limits.five_hour, week: .rate_limits.seven_day
} | with_entries(select(.value != null))' > "$temporary"
mv "$temporary" "$directory/$HERDR_PANE_ID.json"
