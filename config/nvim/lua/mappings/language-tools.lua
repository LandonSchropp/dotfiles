local function next_choice()
  local luasnip = require("luasnip")

  if luasnip.choice_active() then
    luasnip.change_choice(1)
  end
end

local function previous_choice()
  local luasnip = require("luasnip")

  if luasnip.choice_active() then
    luasnip.change_choice(-1)
  end
end

local function select_choice()
  local luasnip = require("luasnip")

  if luasnip.choice_active() then
    require("luasnip.extras.select_choice")()
  end
end

local function open_diagnostic_float(_, bufnr)
  vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
end

local function next_diagnostic()
  vim.diagnostic.jump({ count = 1, on_jump = open_diagnostic_float })
end

local function previous_diagnostic()
  vim.diagnostic.jump({ count = -1, on_jump = open_diagnostic_float })
end

return function(_)
  return {
    n = {
      ["]]"] = { next_diagnostic, desc = "Next diagnostic" },
      ["[["] = { previous_diagnostic, desc = "Previous diagnostic" },
    },
    i = {
      ["<C-e>"] = { next_choice, desc = "Next choice" },
      ["<C-n>"] = { next_choice, desc = "Next choice" },
      ["<C-p>"] = { previous_choice, desc = "Previous choice" },
      ["<C-s>"] = { select_choice, desc = "Select choice" },
    },
  }
end
