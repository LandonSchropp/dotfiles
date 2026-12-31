-- Sheprd's own stylesheet from v20261228.525, with three additions: animation_speed, .tree-*:hover
-- and the carry opacity. Redo them on a newer copy when Sheprd's changes.
-- Rows answer the pointer as Sheprd's do. How a selected row is marked
-- depends on the sidebar layout, so `sheprd-row` draws it from
-- `app.sheprd.layout`; colors here are the toolkit's, which follow Sheprd's
-- theme: `muted` is its selection, `muted-foreground` its quiet text.
return style {
	-- Spinning icons take 1.8 seconds a turn. This is the whole window's speed.
	animation_speed = 0.555,
	rules = {
		[".worktree-tile"] = { radius = 6 },
		-- The worktrees head's fold and search, as small icon buttons are.
		[".sheprd-head-tool"] = { radius = 6 },
		[".worktree-tile:selected"] = { background = "muted" },
		[".worktree-row:hover"] = { background = "secondary" },
		[".agent-row:hover"] = { background = "secondary" },
		[".details-agent:hover"] = { background = "secondary" },
		[".activity-tile:hover"] = { background = "secondary" },
		[".details-file-row"] = { radius = 4 },
		[".details-file-row:hover"] = { background = "secondary" },
		[".details-reveal"] = { radius = 4 },
		[".details-reveal:hover"] = { background = "secondary" },
		-- The sparkles' button (the feedback mod's) as an activity tile.
		[".feedback-button"] = { width = 32, height = 32, padding = 0, radius = 8, size = "title" },
		-- The window the sparkles open ("Make it yours"). Its mod paints it
		-- `background`, which Sheprd leaves transparent on macOS for native
		-- pages; in a window of its own that shows black. Sheprd's dialog
		-- surface (`card`) keeps it on the theme in light and dark.
		[".feedback-window"] = { background = "card" },
		-- The Details title's project-weight pill.
		[".details-size"] = { background = "muted", color = "muted-foreground", radius = 999, padding = { 1, 6 }, size = "small", weight = "semibold" },
		[".status-item:hover"] = { opacity = 0.75 },
		-- The Agent View header's crumbs, their card and list (mods/crumbs).
		[".sheprd-crumb-menu"] = { padding = 0, radius = 12 },
		[".sheprd-crumb-item:hover"] = { background = "secondary" },
		[".sheprd-link:hover"] = { opacity = 0.75 },
		-- The device footer and its sheet, as Sheprd's own answer the pointer.
		[".sheprd-device-picker:hover"] = { background = "secondary" },
		[".sheprd-device-settings:hover"] = { background = "secondary" },
		[".sheprd-device-line:hover"] = { background = "secondary" },
		[".sheprd-device-chip:hover"] = { background = "secondary" },
		[".sheprd-device-trash:hover"] = { background = "secondary" },
		[".sheprd-device-activity:hover"] = { border_color = "muted-foreground" },
		-- The left pane's edge: a hairline; the shell draws its handle.
		-- An edge's handle, as Sheprd's own (src/panel_resize/grip.rs): its
		-- accent pill, 3 across, growing and easing in over 180ms.
		[".sheprd-grip"] = { background = "#78a9ff", radius = 999, opacity = 0, transition = "fade 180ms ease-out" },
		[".sheprd-grip-x"] = { width = 0, height = 3 },
		[".sheprd-grip-y"] = { width = 3, height = 0 },
		[".sheprd-grip-x:near"] = { width = 20, opacity = 0.35 },
		[".sheprd-grip-x:held"] = { width = 28, opacity = 0.6 },
		[".sheprd-grip-x:dragged"] = { width = 44, opacity = 0.9 },
		[".sheprd-grip-y:near"] = { height = 20, opacity = 0.35 },
		[".sheprd-grip-y:held"] = { height = 28, opacity = 0.6 },
		[".sheprd-grip-y:dragged"] = { height = 44, opacity = 0.9 },
		-- Live Window Layout Switcher, Cmd-drag pane moves & Moonframe Layout Mods
		-- The sidebar's rows. Selected ones get the same color in mods/worktrees.
		[".tree-row:hover"] = { background = "#8088a81c" },
		[".tree-button:hover"] = { background = "#8088a81c" },
		carry = {
			opacity = 0,
			background = "card/90",
			border = "all",
			border_color = "accent/60",
			radius = 8,
			shadow = "0 12px 28px -8px #00000047, 0 2px 6px #0000001a",
		},
		[".mf-layout-popover-shell"] = { padding = 0, radius = 12 },
		[".mf-layout-trigger:hover"] = { background = "secondary" },
		[".mf-layout-item:hover"] = { background = "secondary" },
		[".mf-spaces-popover-shell"] = { padding = 0, radius = 10, transition = "slide-fade 180ms ease-out" },
		[".mf-spaces-trigger"] = { radius = 6 },
		[".mf-spaces-trigger:hover"] = { background = "secondary" },
		[".mf-spaces-item"] = { radius = 6 },
		[".mf-spaces-item:hover"] = { background = "secondary" },
		[".mf-spaces-tool"] = { radius = 5 },
		[".mf-spaces-tool:hover"] = { background = "secondary" },
		[".mf-spaces-slot"] = { transition = "slide-fade 160ms ease-out" },
		[".mf-spaces-actions"] = { transition = "slide-fade 150ms ease-out" },
		[".mf-spaces-inline"] = { transition = "slide-fade 180ms ease-out" },
		[".mf-spaces-pane"] = { transition = "slide-fade 180ms ease-out" },
		[".mf-chip:hover"] = { opacity = 0.88 },
		-- The Agent View's rows and headings ease to their new places as
		-- the order changes, and close up as one goes.
		[".mf-stream-item"] = { transition = "slide-fade 260ms ease-in-out" },
		[".mf-stream-row:hover"] = { background = "secondary" },
		-- The agent's right-click menu; its column draws the card.
		[".mf-agent-menu"] = { padding = 0, radius = 14 },
		[".mf-agent-tile"] = { background = "secondary" },
		[".mf-agent-tile:hover"] = { background = "muted" },
		[".mf-agent-item:hover"] = { background = "secondary" },
		-- Code in a row's title and preview.
		["text-mark"] = { background = "secondary", color = "foreground" },
		[".mf-agent-card:hover"] = { background = "secondary" },
		[".mf-settled-row:hover"] = { background = "secondary" },
		-- New worktree dialog controls (mods/new_worktree).
		[".nw-host:hover"] = { background = "secondary" },
		[".nw-control:hover"] = { background = "secondary" },
		[".nw-seg:hover"] = { background = "card/50" },
		[".nw-btn-cancel:hover"] = { background = "secondary" },
		[".nw-btn-primary:hover"] = { border_color = "foreground/35" },
	},
}
