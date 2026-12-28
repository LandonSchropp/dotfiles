#!/usr/bin/env bash
# Checks the sidebar's rules for moving, ordering and switching, and that Sheprd accepts how it's
# drawn, without opening a window.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dir="$(mktemp -d)/tree-logic"; mkdir -p "$dir"
printf 'name = "tree-logic"\napi = 1\nplaces = ["sidebar"]\n' > "$dir/mod.toml"
{
	cat <<'LUAU'
local function sample()
	return {
		{ id = "editor" }, { id = "sheprd", parent = "editor" }, { id = "grouping", parent = "sheprd" },
		{ id = "signing", parent = "sheprd" }, { id = "rules", parent = "editor" }, { id = "budget", agent = "parked" },
		{ id = "status" },
	}
end
LUAU
	sed -n '/^local function find/,/^local function guide/p' "$here/main.luau" | sed '$d'
	sed -n '/^-- Which icon a row shows/,/^return mod/p' "$here/main.luau" | sed '$d'
	cat <<'LUAU'
local function order(rows) local ids = {} for _, r in rows do table.insert(ids, r.id) end return table.concat(ids, " ") end
local function drop(rows, id, target, y, shift)
	local spot = landing(rows, find(rows, id), find(rows, target), y, shift)
	return spot and move(rows, id, spot)
end
-- Dragging.
local rows = drop(sample(), "status", "rules", 0.9, 0)
assert(find(rows, "status").parent == "editor", "drops beside a row")
rows = drop(sample(), "status", "rules", 0.9, 1)
assert(find(rows, "status").parent == "rules", "further in, drops under it")
rows = drop(sample(), "status", "signing", 0.9, -1)
assert(find(rows, "status").parent == "editor" and order(rows) == "editor sheprd grouping signing status rules budget", "further out, drops beside its parent")
rows = drop(sample(), "status", "signing", 0.9, -5)
assert(find(rows, "status").parent == "editor", "can't split the rows below from their parent")
rows = drop(sample(), "status", "sheprd", 0.9, 0)
assert(find(rows, "status").parent == "sheprd" and rows[3].id == "status", "just below a parent, comes first under it")
rows = drop(sample(), "status", "editor", 0.1, 3)
assert(rows[1].id == "status" and find(rows, "status").parent == nil, "the first row has nothing to go under")
rows = drop(sample(), "rules", "rules", 0.5, 1)
assert(find(rows, "rules").parent == "sheprd" and order(rows) == order(sample()), "changes level in place")
rows = drop(sample(), "rules", "rules", 0.5, -1)
assert(find(rows, "rules").parent == nil, "and out of its parent")
rows = drop(sample(), "sheprd", "status", 0.9, 0)
assert(order(rows) == "editor rules budget status sheprd grouping signing", "carries what's nested under it")
assert(find(rows, "sheprd").parent == nil, "can lose its parent")
assert(drop(sample(), "sheprd", "signing", 0.9, 0) == nil, "not under itself")
rows = sample()
local spot = landing(rows, find(rows, "rules"), find(rows, "status"), 0.9, 0)
table.remove(rows)
assert(#move(rows, "rules", spot) == 6, "survives a workspace closing during a drag")
-- What Herdr reports.
rows = refresh({ { id = "b" }, { id = "a" } }, { { id = "a" }, { id = "b" }, { id = "c", parent = "b" }, { id = "d", parent = "gone" } })
assert(order(rows) == "b c a d", "keeps the order, with new rows last or under their parent")
assert(find(rows, "d").parent == nil, "ignores a parent that isn't open")
assert(#refresh({}, { { id = "a", parent = "b" }, { id = "b", parent = "a" } }) == 2, "a loop still shows")
-- Icons.
assert(mark({ status = "idle", watching = "1" }) == "watching" and mark({ status = "working" }, "done") == "needs", "Sheprd's status wins")
assert(mark({ status = "working", parked = "1" }) == "parked", "parked hides the status")
-- Switching.
assert(neighbor(sample(), "rules", 1) == "status" and neighbor(sample(), "editor", -1) == "status", "skips parked and wraps")
-- Two quick presses: Sheprd reports where it was, then each stop, and the selection never goes back.
local state = { rows = sample(), focused = "editor", seen = "editor", sent = {} }
focus(state, neighbor(state.rows, state.focused, 1))
focus(state, neighbor(state.rows, state.focused, 1))
for _, id in { "editor", "sheprd" } do follow(state, id) end
assert(state.focused == "grouping", "a late report doesn't move it back")
follow(state, "grouping")
follow(state, "rules")
assert(state.focused == "rules", "follows Sheprd elsewhere")
-- The right-click menu. Rename and Close act on the workspace Sheprd is on, so they wait for it.
local function choose(state, id, choice)
	state.menu = id
	local _, sends = pick(state, choice)
	return sends[1].msg
end
local function menu_state() return { rows = sample(), focused = "editor", seen = "editor", sent = {} } end
state = menu_state()
assert(choose(state, "status", "close_workspace").focus_workspace == "status", "goes there first")
assert(arrived(state, "editor") == nil, "a late report doesn't close the wrong one")
assert(arrived(state, "status") == "close_workspace" and arrived(state, "status") == nil, "closes it once there")
state = menu_state()
assert(choose(state, "editor", "close_workspace").command == "close_workspace", "closes the one it's on right away")
state = menu_state()
focus(state, "rules")
assert(choose(state, "editor", "close_workspace").focus_workspace == "editor", "waits while Sheprd is on its way elsewhere")
state = menu_state()
choose(state, "status", "close_workspace")
focus(state, "rules")
assert(arrived(state, "status") == nil, "moving on cancels it")
state = menu_state()
choose(state, "status", "close_workspace")
follow(state, "rules")
assert(arrived(state, "rules") == nil and arrived(state, "status") == nil, "ending up elsewhere cancels it")
state = menu_state()
assert(choose(state, "rules", "park").on == true and choose(state, "rules", "park").on == false, "parks and unparks")
local ui = require("@sheprd/ui")
return sheprd.mod({ watch = {}, init = function() return {} end, view = function() return ui.text("ok") end })
LUAU
} > "$dir/main.luau"
/Applications/Sheprd.app/Contents/MacOS/sheprd mod check "$dir"
# Everything Sheprd would write goes to a throwaway home.
home="$(mktemp -d)"; mkdir -p "$home"/{home,config,state,cache,data}
ln -s "$(cd "$here/../.." && pwd)" "$home/config/sheprd"
env -i HOME="$home/home" XDG_CONFIG_HOME="$home/config" XDG_STATE_HOME="$home/state" XDG_CACHE_HOME="$home/cache" \
	XDG_DATA_HOME="$home/data" PATH=/usr/bin:/bin /Applications/Sheprd.app/Contents/MacOS/sheprd --check | cut -c1-120
