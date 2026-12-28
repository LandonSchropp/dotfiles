-- The workspace list: each workspace under its parent, with its project and pull requests. The
-- tree_data provider reads them from Herdr. Dragging or parking one saves it through herdr-group.
local pulls = use "tree-pulls"
local menu = use "menu"

local STEP = 22
-- Text sizes in pixels, since Sheprd only tells layouts the nearest named size. LINE is a name's line,
-- and SMALL the project.
local SIZE = 17
local SMALL, LINE = SIZE - 2, SIZE + 6
-- How far a row's highlight starts in, to sit midway between its parent's line and its 10px icon.
local INSET = 15 - (STEP + 5) / 2
-- Space inside a row above and below its text, and between rows.
local PAD, GAP = 8, 2
-- The same faint wash marks the hovered row, in style.luau.
local ROW = "#8088a81c"
local THEME, COLOR, AGENT = {}, {}, {}

-- Takes the colors from Sheprd's current theme.
local function follow_theme(theme)
	THEME = theme
	local text = theme.foreground or "#c0caf5"
	COLOR = {
		title = text, quiet = theme.subtext, parked = text .. "60", line = text .. "30", drop = theme.unread,
	}
	AGENT = {
		working = theme.warning, needs = theme.unread, idle = COLOR.parked,
		watching = COLOR.parked, none = COLOR.quiet, parked = COLOR.parked,
	}
end

local function find(rows, id)
	for index, row in rows do
		if row.id == id then return row, index end
	end
	return nil, nil
end

local function children(rows, id)
	local out = {}
	for _, row in rows do
		if row.parent == id then table.insert(out, row) end
	end
	return out
end

local function depth(rows, row)
	local level = 0
	while row and row.parent do
		level += 1
		row = find(rows, row.parent)
	end
	return level
end

local function under(rows, row, id)
	while row and row.parent do
		if row.parent == id then return true end
		row = find(rows, row.parent)
	end
	return false
end

-- The rows without the carried one and everything under it, and those on their own.
local function lift(rows, id)
	local rest, moving = {}, {}
	for _, row in rows do
		table.insert(if row.id == id or under(rows, row, id) then moving else rest, row)
	end
	return rest, moving
end

-- How tall a row is, with the space above it. Pull requests that wrap onto a second line make it taller
-- than this, so rows below one move a little early or late during a drag.
local function height(row) return GAP + PAD * 2 + LINE + (if row.pulls then 20 else 0) end

-- How far down the list a row starts.
local function top(rows, id)
	local y = 0
	for _, row in rows do
		if row.id == id then return y end
		y += height(row)
	end
	return nil
end

-- Where the row being dragged would land once it has moved `dx` and `dy` pixels. Only those decide it, never
-- which row is under the pointer, since the rows slide around during a drag. It takes the gap whose place is
-- nearest, counted without the carried rows, and the level nearest that the rows around that gap allow.
local function landing(rows, id, dx, dy)
	local rest, carried = lift(rows, id), find(rows, id)
	local y, gap, nearest, start = 0, 1, math.huge, top(rows, id) + dy
	for index = 1, #rest + 1 do
		local far = math.abs(y - start)
		if far < nearest then gap, nearest = index, far end
		if rest[index] then y += height(rest[index]) end
	end
	-- A drag can wander 16 pixels before the level changes.
	local shift = math.sign(dx) * ((math.abs(dx) + STEP - 16) // STEP)
	local above, below = rest[gap - 1], rest[gap]
	local level = math.max(math.min(depth(rows, carried) + shift, if above then depth(rows, above) + 1 else 0), if below then depth(rows, below) else 0)
	local parent = above
	while parent and depth(rows, parent) >= level do parent = if parent.parent then find(rows, parent.parent) else nil end
	return { gap = gap, parent = parent and parent.id, depth = level }
end

local function move(rows, carried, spot)
	local rest, moving = lift(rows, carried)
	moving[1].parent = spot.parent
	-- A workspace may have closed since `spot` was worked out.
	local gap = math.min(spot.gap, #rest + 1)
	for index, row in moving do table.insert(rest, gap + index - 1, row) end
	return rest
end

-- Ends a drag. The carried rows glide into place, and the list stays as it is during a drag until that's
-- over. Nothing here can tell when, so tree_data answers with the same number a moment later.
local function release(state)
	state.from, state.settled, state.slid, state.raised, state.y = nil, math.random(1e9), true, false, top(state.rows, state.carried)
	return { to = "provider:tree_data", msg = { settled = state.settled } }
end

-- The menu a right-click opens, in place of Sheprd's own.
local function actions(row)
	local parked = row.agent == "parked"
	return ui.row {
		float = { left = 0, right = 0, bottom = 0 }, height = 1,
		ui.popover {
			open = true, dismiss = "close-menu", side = "bottom", align = "start", gap = 4, width = 180,
			style = { padding = 0, radius = 10 },
			content = menu { items = {
				{ id = "park", label = if parked then "Unpark" else "Park", icon = if parked then "play" else "circle-parking" },
				{ id = "rename_workspace", label = "Rename", icon = "pencil" },
				{ id = "close_workspace", label = "Close", icon = "x" },
			} },
			ui.row { width = 1, height = 1, shrink = false },
		},
	}
end

local function draw(state, row)
	local rows = state.rows
	-- A dragged row is drawn from its own level.
	local level, base = depth(rows, row), state.base or 0
	local parked = row.agent == "parked"
	local item: any = {
		key = row.id,
		class = "tree-row",
		selected = state.focused == row.id,
		shrink = false, cursor = "pointer",
		msg = { focus = row.id },
		context = { open_menu = row.id },
		style = {
			gap = 2, radius = 8,
			background = if state.focused == row.id or state.held == row.id then ROW else nil,
			padding = { left = 8 - INSET, right = 10, top = PAD, bottom = PAD },
			margin = { left = (level - base) * STEP + INSET, top = GAP },
		},
	}
	-- What's picked up to drag the row. Moonframe dims that, so it's an empty layer and not the row itself.
	table.insert(item, ui.row { float = "fill", carry = { workspace = row.id }, carry_end = { dropped = true } })
	table.insert(item, ui.row {
		-- The gap lines the name up with the icons nested under it.
		align = "center", height = LINE, style = { gap = 9.5 },
		ui.row {
			width = 14, height = LINE, shrink = false, align = "center", justify = "center", style = { padding = { top = 2 } },
			ui.icon { `app-agent-{row.agent}`, size = 10, spin = row.agent == "working", style = { color = AGENT[row.agent] } },
		},
		ui.row { grow = true, ui.text { row.name, size = SIZE, weight = "medium", truncate = true, style = { color = if parked then COLOR.parked else COLOR.title } } },
		-- With the row's own gap, a long name stops 24px short of the project.
		ui.row { shrink = false, style = { padding = { left = 14.5 } }, ui.text { row.project, size = SMALL, style = { color = if parked then COLOR.parked else COLOR.quiet } } },
	})
	if row.pulls then table.insert(item, pulls { theme = THEME, counts = row.pulls, size = SIZE - 3, color = if parked then COLOR.parked else nil, indent = 22.5 }) end
	if state.menu == row.id then table.insert(item, actions(row)) end
	return ui.column(item)
end

-- An empty space whose size eases to its next one when its state, `name`, changes. The key is on a box around it:
-- Moonframe also plays keyed things with a transition in and out, which these must not do.
local function space(key, name, size, transition)
	size.transition = transition
	return ui.column { key = key, shrink = false, gap = "none", ui.column { state = name, shrink = false, style = size } }
end

-- Adds a parent's children to `items`, or the top level's when there's no parent. There's a gap before each one
-- and after the last. During a drag, the one where the carried rows would land is open. As it closes and the
-- next opens, the rows between them slide past.
local family
local function nest(items, state, parent)
	local last = ""
	local function gap()
		local spot = state.landing
		local open = spot and spot.parent == parent and spot.after == last
		-- Picking a row up and letting it go swap it for a gap of the same height, so those don't animate.
		table.insert(items, space("gap-" .. last, if open then "open" else "closed", { height = if open then spot.height else 0 }, if spot and spot.slid then "fade 90ms ease-out" else nil))
	end
	for _, row in state.rows do
		if row.parent == parent then
			gap()
			table.insert(items, family(state, row))
			last = row.id
		end
	end
	gap()
	return items
end

-- A row and everything nested under it, with one line down to the last of them.
family = function(state, row)
	local items: any = { key = row.id, shrink = false, gap = "none" }
	if #children(state.rows, row.id) > 0 or (state.landing and state.landing.parent == row.id) then
		table.insert(items, ui.row {
			-- It starts 8px below the icon.
			float = { left = 15 + (depth(state.rows, row) - (state.base or 0)) * STEP, top = GAP + PAD + LINE + 2.5, bottom = PAD },
			width = 1, style = { background = COLOR.line },
		})
	end
	table.insert(items, draw(state, row))
	return ui.column(nest(items, state, row.id))
end

-- The list. During a drag, the carried rows follow the pointer over the others.
local function list(state)
	local spot, carried = state.spot, find(state.rows, state.carried)
	if not spot or not carried then return nest({}, state, nil) end
	local rest, moving = lift(state.rows, state.carried)
	local landing = { parent = spot.parent, after = "", height = 0, slid = state.slid }
	for index, row in rest do
		if index < spot.gap and row.parent == spot.parent then landing.after = row.id end
	end
	for _, row in moving do landing.height += height(row) end
	-- Once they've landed, the real rows are there too, underneath.
	local items = nest({}, if state.landed then state else { rows = rest, focused = state.focused, landing = landing }, nil)
	table.insert(items, ui.column {
		key = "held", gap = "none", float = { top = 0, left = 0, right = 0 },
		-- What holds them up, since a height can animate and a position can't.
		space("height", if state.settled then "settled" else "held", { height = state.y }, if state.settled then "fade 50ms ease-out" else nil),
		ui.row {
			key = "rows", gap = "none", align = "start",
			space("level", tostring(spot.depth), { width = spot.depth * STEP }, "fade 90ms ease-out"),
			ui.column {
				key = "copies", grow = true, gap = "none",
				-- The shadow is a layer of its own behind them, since opacity can animate and a shadow can't.
				ui.row {
					float = "fill", state = if state.raised then "raised" else "flat",
					style = { radius = 8, shadow = "0 6px 20px #00000059", opacity = if state.raised then 1 else 0, transition = "fade 50ms ease-out" },
				},
				ui.column {
					gap = "none", style = { background = THEME.sidebar, radius = 8 },
					family({ rows = state.rows, focused = state.focused, held = if state.settled then nil else state.carried, base = depth(state.rows, carried) }, carried),
				},
			},
		},
	})
	return items
end

-- Which icon a row shows. `live` is the agent's status as Sheprd last told it, which comes sooner
-- than the script's.
local function mark(row, live)
	local status = live or row.status
	if row.parked then return "parked"
	elseif status == "done" or status == "blocked" then return "needs"
	elseif status == "working" then return "working"
	elseif status == "idle" then return if row.watching then "watching" else "idle"
	else return "none" end
end

-- Brings the rows up to date with what Herdr reports. A row keeps its place, and new ones go last.
local function refresh(rows, workspaces, live)
	local fresh, flat, out = {}, {}, {}
	for _, row in workspaces do fresh[row.id] = table.clone(row) end
	local function add(row)
		if row.parent and not fresh[row.parent] then row.parent = nil end
		row.agent = mark(row, live and live[row.id])
		table.insert(flat, row)
	end
	for _, old in rows do
		if fresh[old.id] then add(fresh[old.id]) end
	end
	for _, row in workspaces do
		if not find(flat, row.id) then add(fresh[row.id]) end
	end
	-- Each parent, then everything under it.
	local function place(parent)
		for _, row in flat do
			if row.parent == parent then
				table.insert(out, row)
				place(row.id)
			end
		end
	end
	place(nil)
	-- Rows that ended up under each other would never be placed: show them at the top level.
	for _, row in flat do
		if not find(out, row.id) then
			row.parent = nil
			table.insert(out, row)
			place(row.id)
		end
	end
	return out
end

-- The message that saves a moved row's parent in Herdr.
local function saved_parent(row)
	return { { to = "provider:tree_data", msg = { nest = row.id, parent = row.parent } } }
end

-- The next or previous row as shown, skipping parked ones and wrapping around.
local function neighbor(rows, id, step)
	local _, at = find(rows, id)
	at = at or (if step == 1 then 0 else 1)
	for _ = 1, #rows do
		at = (at - 1 + step) % #rows + 1
		if rows[at].agent ~= "parked" then return rows[at].id end
	end
	return nil
end

-- Selects a row, and has Sheprd go to that workspace. `sent` holds where it was asked to go and
-- hasn't said it is yet.
local function focus(state, id)
	if not id then return end
	state.focused, state.after = id, nil
	table.insert(state.sent, id)
	return state, { { to = "provider:sheprd", msg = { focus_workspace = id } } }
end

local function park(state, row)
	if not row then return end
	local on = row.agent ~= "parked"
	row.parked = if on then "1" else nil
	row.agent = mark(row, state.live and state.live[row.id])
	return state, { { to = "provider:tree_data", msg = { park = row.id, on = on } } }
end

-- Does what was picked in a row's menu. Sheprd renames and closes the workspace it's on, so those
-- wait in `after` until Sheprd says it has gone there.
local function pick(state, choice)
	local id = state.menu
	state.menu = nil
	if not find(state.rows, id) then return state end
	if choice == "park" then return park(state, find(state.rows, id)) end
	local there = state.seen == id
	for _, sent in state.sent do there = there and sent == id end
	if there then return state, { { to = "provider:sheprd", msg = { command = choice } } } end
	local _, sends = focus(state, id)
	state.after = { id = id, command = choice }
	return state, sends
end

-- What was waiting for Sheprd to reach workspace `id`. Going anywhere else first drops it.
local function arrived(state, id)
	local after = state.after
	if not after or (id ~= after.id and table.find(state.sent, after.id)) then return nil end
	state.after = nil
	return if id == after.id then after.command else nil
end

-- Takes in where Sheprd says it is. Until it has caught up with the last row chosen here, it still
-- names earlier ones, which must not move the selection back.
local function follow(state, id)
	if id == state.seen or not find(state.rows, id) then return end
	state.seen = id
	local at = table.find(state.sent, id)
	if at then
		for _ = 1, at do table.remove(state.sent, 1) end
		if #state.sent > 0 then return end
	end
	state.sent, state.focused = {}, id
end

return mod {
	keys = { ["cmd-j"] = "next", ["cmd-k"] = "previous", ["cmd-p"] = "park" },
	subscribe = { "provider/tree_data", "provider/sheprd" },
	-- What was saved may be from Sheprd's own list, which runs when this one can't.
	init = function(saved)
		return { rows = saved and saved.rows or {}, focused = saved and saved.focused, sent = {} }
	end,
	update = function(state, msg)
		if msg == "next" or msg == "previous" then
			return focus(state, neighbor(state.rows, state.focused, if msg == "next" then 1 else -1))
		elseif msg == "park" then
			return park(state, find(state.rows, state.focused))
		elseif msg == "close-menu" then
			state.menu = nil
			return state
		end
		if type(msg) ~= "table" then return end
		if msg.topic == "provider/tree_data" then
			if not msg.value then return end
			local sends = {}
			if state.settled and msg.value.settled == state.settled then
				if state.landed then
					state.carried, state.spot, state.settled, state.slid, state.landed = nil, nil, nil, nil, nil
				else
					-- The copies that glided here stay a moment longer, so the rows never blink.
					state.landed, state.settled = true, state.settled + 1
					sends = { { to = "provider:tree_data", msg = { settled = state.settled } } }
				end
			end
			state.rows = refresh(state.rows, msg.value.workspaces, state.live)
			if not find(state.rows, state.focused) then
				state.focused = nil
				for _, row in state.rows do
					if row.focused then state.focused = row.id end
				end
			end
			return state, sends
		elseif msg.topic == "provider/sheprd" then
			-- Follows Sheprd wherever it goes, such as from a shortcut or the palette, and shows each
			-- agent's status as soon as it changes.
			local command
			state.live = {}
			for _, workspace in (msg.value and msg.value.workspaces) or {} do
				local row = find(state.rows, workspace.id)
				state.live[workspace.id] = workspace.agent_status
				if row then row.agent = mark(row, workspace.agent_status) end
				if workspace.focused then
					command = arrived(state, workspace.id)
					follow(state, workspace.id)
				end
			end
			return state, if command then { { to = "provider:sheprd", msg = { command = command } } } else nil
		elseif msg.open_menu then
			state.menu = msg.open_menu
			return state
		elseif msg.pick then
			return pick(state, msg.pick)
		elseif msg.focus then
			return focus(state, msg.focus)
		elseif msg.dropped then
			-- Let go outside the list, or cancelled, so it goes back.
			if not state.spot or state.settled or not find(state.rows, state.carried) then return end
			state.spot = landing(state.rows, state.carried, 0, 0)
			return state, { release(state) }
		elseif msg.dragged then
			local id = msg.carry and msg.carry.workspace
			local carried = id and find(state.rows, id)
			if not carried or msg.phase == "leave" then return end
			if msg.phase == "drop" then
				if not state.spot or state.settled then return end
				local before = carried.parent
				state.rows = move(state.rows, id, state.spot)
				local sends = if carried.parent ~= before then saved_parent(carried) else {}
				table.insert(sends, 1, release(state))
				return state, sends
			end
			-- Picked up again before the last one was tidied away.
			if state.settled then state.spot, state.settled, state.slid, state.landed = nil, nil, nil, nil end
			local x, y = msg.x * msg.width, msg.y * msg.height
			state.carried, state.from = id, state.from or { x = x, y = y }
			local spot = landing(state.rows, id, x - state.from.x, y - state.from.y)
			-- Flat when it's first drawn, so that there's something for the shadow to fade in from.
			state.raised = state.spot ~= nil
			state.slid = state.slid or (state.spot ~= nil and state.spot.gap ~= spot.gap)
			-- It only goes where it could land: from the top of the list to just below the other rows.
			local lowest = 0
			for _, row in lift(state.rows, id) do lowest += height(row) end
			state.spot, state.y = spot, math.clamp(top(state.rows, id) + y - state.from.y, 0, lowest)
			return state
		end
	end,
	view = function(state, app)
		follow_theme(app.sheprd_theme or {})
		return ui.column {
			grow = true, gap = "none",
			-- Titled as Sheprd's own list is, and lined up with the icons.
			ui.row {
				height = 34, shrink = false, align = "center",
				style = { gap = 8, padding = { left = 18, right = 14 }, border = "bottom", border_color = THEME.active },
				ui.icon { "layout-grid", size = 16, style = { color = COLOR.quiet } },
				ui.row { grow = true, ui.text { "Workspaces", size = SMALL - 1, weight = "bold", style = { color = COLOR.title } } },
				ui.row {
					class = "tree-button", width = 24, height = 24, shrink = false, align = "center", justify = "center",
					style = { radius = 5 }, cursor = "pointer", tooltip = "Hide the sidebar",
					msg = { command = "toggle_sidebar" }, to = "provider:sheprd",
					ui.icon { "app-panel-left", size = 16, style = { color = COLOR.quiet } },
				},
			},
			ui.column {
				grow = true, scroll = true, gap = "none", style = { padding = { left = 8, right = 8, top = 8, bottom = 4 } },
				-- Inside the part that scrolls, so a drag's position is its place in the list.
				ui.column { grow = true, shrink = false, gap = "none", accept = { dragged = true }, table.unpack(list(state)) },
			},
		}
	end,
}
