-- The status bar: the focused Claude session's model and context, the account's 5-hour limit, and
-- then Sheprd's own bar, which keeps its version, update button and messages. Its other items are
-- hidden in Sheprd's settings. The numbers come from providers/claude_session.
local SIZE, POPUP = 14, 220
local ORANGE = "#d97757"

local function heat(theme, used)
	return if used >= 85 then theme.danger elseif used >= 65 then theme.warning else (theme.unread or "#7aa2f7") .. "99" -- The theme's blue, dimmed.
end

local function percent(used) return `{math.floor(used + 0.5)}%` end

local function meter(theme, used, width)
	return ui.row {
		width = width, height = 5, shrink = false, gap = "none", style = { background = theme.active, radius = 3 },
		ui.row { width = width * math.min(used, 100) / 100, height = 5, style = { background = heat(theme, used), radius = 3 } },
	}
end

-- 124000 as "124k", and 1000000 as "1M".
local function short(tokens)
	return if tokens >= 1e6 then `{math.floor(tokens / 1e5 + 0.5) / 10}M` else `{math.floor(tokens / 1000 + 0.5)}k`
end

local function share(theme, name, used, note)
	local inner = POPUP - 30
	return ui.column {
		style = { gap = 6 },
		ui.row {
			ui.row { grow = true, ui.text { name, size = SIZE, style = { color = theme.foreground } } },
			ui.text { percent(used), size = SIZE, style = { color = if used >= 65 then heat(theme, used) else theme.foreground } },
		},
		meter(theme, used, inner),
		if note then ui.text { note, size = SIZE - 2, style = { color = theme.subtext } } else false,
	}
end

local function limit(theme, name, it)
	return share(theme, name, it.used, if it.left then `Resets in {it.left}` else nil)
end

local function box(theme, rows)
	local function arrow(bottom, color)
		return ui.row {
			float = { left = 0, right = 0, bottom = bottom }, justify = "center",
			ui.icon { "app-popup-arrow", size = 14, style = { color = color } },
		}
	end
	return ui.column {
		width = POPUP, gap = "none", style = { padding = { bottom = 7 } },
		ui.column {
			style = { gap = 12, padding = { x = 14, y = 12 }, radius = 8, border = "all", border_color = theme.active, background = theme.surface, shadow = "0 8px 24px #00000026" },
			table.unpack(rows),
		},
		-- The first is the arrow's border. The second fills it, and hides the box's border above it.
		arrow(0, theme.active),
		arrow(1.5, theme.surface),
	}
end

-- One item of the bar, with its popup centered above it.
local function item(state, theme, name, rows, content)
	return ui.row {
		align = "center", shrink = false, style = { gap = 8 },
		pointer = { popup = name }, hover = true,
		-- As wide as the popup and centered here, so the popup is centered too.
		ui.row {
			float = { top = 0, left = 0, right = 0 }, height = 1, justify = "center",
			ui.popover {
				open = state.hovered == name, side = "top", align = "start", gap = 0, width = POPUP,
				-- The popup draws its own box, so its arrow can hang below it. It stops at the item's top:
				-- covering any of the item would end the hover.
				style = { padding = 0, border = "none", background = "#00000000", shadow = "0 0 0 #00000000", transition = "none" },
				content = box(theme, rows),
				ui.row { width = POPUP, height = 1, shrink = false },
			},
		},
		table.unpack(content),
	}
end

local function metered(theme, label, used)
	return {
		ui.text { label, size = SIZE, style = { color = theme.subtext } },
		meter(theme, used, 48),
		ui.text { percent(used), size = SIZE, style = { color = theme.foreground } },
	}
end

local function title(theme, text)
	return ui.row {
		align = "center", style = { gap = 6 },
		ui.icon { "asterisk", size = SIZE, style = { color = ORANGE } },
		ui.text { text, size = SIZE, weight = "bold", style = { color = theme.foreground } },
	}
end

local function fact(theme, name, value)
	return ui.row {
		ui.row { grow = true, ui.text { name, size = SIZE, style = { color = theme.subtext } } },
		ui.text { value, size = SIZE, style = { color = theme.foreground } },
	}
end

return mod {
	subscribe = { "provider/claude_session" },
	init = function(saved) return { sessions = saved and saved.sessions or {} } end,
	update = function(state, msg)
		if type(msg) ~= "table" then return end
		if msg.topic == "provider/claude_session" then
			if not msg.value then return end
			state.sessions = msg.value
			return state
		elseif msg.popup then
			if msg.phase == "leave" then
				if state.hovered == msg.popup then state.hovered = nil end
			elseif msg.phase == "hover" and state.hovered ~= msg.popup then
				state.hovered = msg.popup
			else
				return
			end
			return state
		end
	end,
	view = function(state, app)
		local theme = app.sheprd_theme or {}
		local session
		for _, agent in (app.sheprd and app.sheprd.agents) or {} do
			if agent.focused and agent.kind == "claude" then session = (state.sessions.panes or {})[agent.pane] end
		end
		local now = state.sessions.five_hour
		return ui.row {
			grow = true, align = "stretch", gap = "none", style = { background = theme.surface },
			ui.row {
				shrink = false, align = "center", style = { gap = 26, padding = { left = 14 } },
				if session and session.model then item(state, theme, "model", {
					title(theme, session.model),
					if session.cache then fact(theme, "Cache", if session.cache == "cold" then "Cold" else `Warm for {session.cache}`) else false,
					if session.cost then fact(theme, "Session cost", string.format("$%.2f", session.cost)) else false,
				}, {
					ui.icon { "asterisk", size = SIZE, style = { color = ORANGE } },
					ui.text { session.model, size = SIZE, style = { color = theme.foreground } },
					if session.effort then ui.text { session.effort, size = SIZE, style = { color = theme.subtext } } else false,
				}) else false,
				if session and session.context then item(state, theme, "context", {
					share(theme, "Context", session.context, if session.tokens and session.window then `{short(session.tokens)} of {short(session.window)} tokens` else nil),
				}, metered(theme, "Context", session.context)) else false,
				if now then item(state, theme, "limit", {
					title(theme, "Claude"),
					limit(theme, "5 hours", now),
					if state.sessions.week then limit(theme, "Week", state.sessions.week) else false,
				}, metered(theme, "Usage", now.used)) else false,
			},
			ui.column { grow = true, gap = "none", ui.view { name = "sheprd", id = "status", props = { region = "status" } } },
		}
	end,
}
