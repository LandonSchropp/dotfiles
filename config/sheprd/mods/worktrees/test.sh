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
	sed -n '/^local STEP/,/^local THEME/p' "$here/main.luau" | sed '$d'
	sed -n '/^local function find/,/^-- The menu a right-click opens/p' "$here/main.luau" | sed '$d'
	sed -n '/^-- Which icon a row shows/,/^return mod/p' "$here/main.luau" | sed '$d'
	echo 'local mod = {'
	sed -n '/^	update = function/,/^	end,$/p' "$here/main.luau"
	echo '}'
	cat <<'LUAU'
local function order(rows) local ids = {} for _, r in rows do table.insert(ids, r.id) end return table.concat(ids, " ") end
local TALL = height({})
local function drop(rows, id, dx, dy) return move(rows, id, landing(rows, id, dx, dy)) end
-- Dragging. Each row is TALL and a level is STEP wide.
local rows = drop(sample(), "status", 0, 0)
assert(order(rows) == order(sample()) and find(rows, "status").parent == nil, "picking up and letting go changes nothing")
rows = drop(sample(), "status", 5, -TALL * 0.4)
assert(order(rows) == order(sample()), "nor does a small move")
rows = drop(sample(), "status", 0, -TALL * 0.6)
assert(order(rows) == "editor sheprd grouping signing rules status budget", "swaps once it's halfway past a row")
assert(find(rows, "status").parent == nil, "keeps its level where it can")
rows = drop(sample(), "status", STEP, -TALL)
assert(find(rows, "status").parent == "editor", "further in, goes under the parent above")
rows = drop(sample(), "status", STEP * 2, -TALL)
assert(find(rows, "status").parent == "rules", "and further still, under the row above")
rows = drop(sample(), "status", 0, -TALL * 2)
assert(find(rows, "status").parent == "editor" and order(rows) == "editor sheprd grouping signing status rules budget", "between children, becomes one")
rows = drop(sample(), "status", STEP, -TALL * 6)
assert(rows[1].id == "status" and find(rows, "status").parent == nil, "the first row has nothing to go under")
rows = drop(sample(), "signing", -STEP, 0)
assert(find(rows, "signing").parent == "editor" and order(rows) == order(sample()), "sideways changes only its level")
rows = drop(sample(), "rules", -STEP, 0)
assert(find(rows, "rules").parent == nil, "and out of its parent")
rows = drop(sample(), "sheprd", -STEP, TALL * 9)
assert(order(rows) == "editor rules budget status sheprd grouping signing" and find(rows, "sheprd").parent == nil, "carries what's nested under it")
assert(find(rows, "signing").parent == "sheprd", "which stays nested")
-- The same drag always lands in the same place, whatever it passed on the way.
rows = sample()
local spot = landing(rows, "rules", 0, TALL * 2)
table.remove(rows)
assert(#move(rows, "rules", spot) == 6, "survives a workspace closing during a drag")
-- A whole drag, as Sheprd reports it: moved, let go, and then settled.
state = { rows = sample(), sent = {} }
local function drag(phase, x, y) return mod.update(state, { dragged = true, phase = phase, carry = { workspace = "status" }, x = x / 300, y = y / 400, width = 300, height = 400 }) end
drag("over", 100, 260)
drag("over", 100 + STEP, 260 - TALL)
local _, sends = drag("drop", 100 + STEP, 260 - TALL)
assert(find(state.rows, "status").parent == "editor" and sends[1].msg.settled == state.settled and sends[2].msg.parent == "editor", "saves the new parent")
assert(state.carried == "status" and mod.update(state, { dropped = true }) == nil, "still gliding")
mod.update(state, { topic = "provider/tree_data", value = { settled = 5, workspaces = state.rows } })
assert(state.carried == "status", "someone else's answer doesn't end it")
mod.update(state, { topic = "provider/tree_data", value = { settled = state.settled, workspaces = state.rows } })
assert(state.carried == "status" and state.landed, "the row is back, under its copy")
mod.update(state, { topic = "provider/tree_data", value = { settled = state.settled, workspaces = state.rows } })
assert(state.carried == nil and state.spot == nil and state.settled == nil and state.landed == nil and find(state.rows, "status").parent == "editor", "back to the plain list")
state = { rows = sample(), sent = {} }
drag("over", 100, 260)
drag("over", 100, 390)
assert(state.y == TALL * 6, "stops at the last place it could land")
drag("over", 100, -300)
assert(state.y == 0, "and at the first")
drag("over", 100, 40)
mod.update(state, { dropped = true })
assert(order(state.rows) == order(sample()) and state.settled and state.spot.gap == 7, "let go outside the list, goes back")
drag("over", 100, 200)
assert(state.settled == nil and state.carried == "status", "can be picked up again right away")
state = nil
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
check() {
	env -i HOME="$home/home" XDG_CONFIG_HOME="$home/config" XDG_STATE_HOME="$home/state" XDG_CACHE_HOME="$home/cache" \
		XDG_DATA_HOME="$home/data" PATH=/usr/bin:/bin /Applications/Sheprd.app/Contents/MacOS/sheprd --check 2>&1 | cut -c1-300 | tee "$home/result"
	grep -q '^ok' "$home/result"
}
# First a copy that starts in the middle of a drag, which nothing else would draw.
cp -RL "$here/../.." "$home/config/sheprd"
awk '{ print } /^\tinit = function\(saved\)$/ { print "\t\tdo return { rows = { { id = \"a\", name = \"a\", project = \"p\", agent = \"idle\" }, { id = \"b\", name = \"b\", project = \"p\", agent = \"idle\", parent = \"a\", pulls = { ready = 1 } }, { id = \"c\", name = \"c\", project = \"p\", agent = \"idle\", parent = \"b\" } }, sent = {}, carried = \"b\", spot = { gap = 2, depth = 0 }, slid = true, y = 30 } end" }' \
	"$here/main.luau" > "$home/config/sheprd/mods/worktrees/main.luau"
grep -q 'carried = "b"' "$home/config/sheprd/mods/worktrees/main.luau"
check
# And one where it has just been let go.
sed -i '' 's/slid = true, y = 30/slid = true, y = 30, settled = 1/' "$home/config/sheprd/mods/worktrees/main.luau"
grep -q 'settled = 1 }' "$home/config/sheprd/mods/worktrees/main.luau"
check
sed -i '' 's/settled = 1 }/settled = 1, landed = true }/' "$home/config/sheprd/mods/worktrees/main.luau"
grep -q 'landed = true }' "$home/config/sheprd/mods/worktrees/main.luau"
check
rm -r "$home/config/sheprd"
ln -s "$(cd "$here/../.." && pwd)" "$home/config/sheprd"
check
