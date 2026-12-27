-- A workspace's pull requests: each group's symbol, count and name.
-- In the order they are listed, each with its color's name in Sheprd's theme. The theme has no orange,
-- cyan or purple, so those are Tokyo Night's, for a dark and a light background.
local GROUPS = {
	{ "broken", "danger" }, { "cancelled", "danger" }, { "feedback", { "#ff9e64", "#b15c00" } }, { "bot", "warning" },
	{ "running", "unread" }, { "waiting", { "#7dcfff", "#007197" } }, { "draft", "subtext" }, { "ready", "success" },
	{ "merged", { "#bb9af7", "#7847bd" } }, { "closed", "danger" },
}

local function dark(theme)
	return (tonumber(string.sub(theme.background or "#24283b", 4, 5), 16) or 0) < 128
end

return component {
	title = "Tree Pull Requests",
	category = "Sheprd",
	icon = "git-pull-request",
	description = "A workspace's pull requests by status, each with its symbol, count and name.",
	when = "Under a workspace's name.",
	props = {
		["theme"] = "Sheprd's theme, as `app.sheprd_theme` has it",
		["counts"] = "how many pull requests each status has, as `{ broken = 1, running = 2 }`",
		["size"] = "the text's size in pixels",
		["color"] = "one color for everything, as a parked row has",
		["indent"] = "the space before it",
	},
	example = { counts = { broken = 1, running = 2 }, size = 14 },
	build = function(props)
		local theme = props.theme or {}
		local parts = {}
		for _, group in GROUPS do
			local name, named = group[1], group[2]
			local color = props.color or (if type(named) == "table" then named[if dark(theme) then 1 else 2] else theme[named])
			local count = props.counts and props.counts[name]
			if count then
				if #parts > 0 then table.insert(parts, ui.text { "·", size = props.size, style = { line_height = 1.3, color = (theme.foreground or "#c0caf5") .. "30" } }) end
				table.insert(parts, ui.row {
					align = "center", shrink = false, style = { gap = 5 },
					-- These have blank space around them: at 12 they look as big as the 10px status icons.
					ui.row { shrink = false, style = { padding = { top = 2 } }, ui.icon { `app-pr-{name}`, size = 12, spin = name == "running" and not props.color, style = { color = color } } },
					ui.text { `{count} {name}`, size = props.size, style = { color = color, line_height = 1.3 } },
				})
			end
		end
		return ui.row {
			hug = true, align = "center", wrap = true,
			style = { gap = 6, margin = { left = props.indent or 0 } },
			table.unpack(parts),
		}
	end,
}
