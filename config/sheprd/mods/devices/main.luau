-- Nothing: the sidebar has no device footer. Sheprd has to think it shows one, or it draws its own sidebar.
return mod { view = function() return ui.row { height = 0, shrink = false } end }
