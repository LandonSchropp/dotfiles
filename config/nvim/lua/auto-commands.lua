---@module "astrocore"

local is_lsp_client_active = require("utilities.lsp").is_lsp_client_active

---@type AstroCoreOpts["autocmds"]
return {
  -- Restart ESLint LSP when a buffer is reloaded from disk. ESLint's type-aware rules use their own
  -- internal TypeScript program, which doesn't pick up changes to files that aren't open as
  -- buffers.
  RestartEslintOnFileChange = {
    {
      event = { "FileChangedShellPost" },
      desc = "Restart ESLint LSP after external file changes",
      callback = function()
        if is_lsp_client_active("eslint") then
          vim.cmd("lsp restart eslint")
        end
      end,
    },
  },
  DisableFocusNvim = {
    {
      event = { "WinEnter" },
      desc = "Disable focus.nvim for certain filetypes",
      callback = function(_)
        vim.b.focus_disable = vim.tbl_contains({ "neo-tree" }, vim.bo.filetype)
      end,
    },
  },
}
