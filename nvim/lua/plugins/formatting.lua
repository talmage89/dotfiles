-- Personal repos use biome; others use some mix of eslint, oxlint, oxfmt
-- and prettier. Resolve per buffer from each tool's own config file so the
-- same config serves them all with no manual switch.
local function uses_biome(bufnr)
  local cached = vim.b[bufnr].uses_biome
  if cached ~= nil then
    return cached
  end
  local found = vim.fs.root(bufnr, { "biome.json", "biome.jsonc" }) ~= nil
  vim.b[bufnr].uses_biome = found
  return found
end

---@param fallback string[] formatters to use when the project has no biome config
local function biome_or(fallback)
  return function(bufnr)
    return uses_biome(bufnr) and { "biome-check" } or fallback
  end
end

-- Paramify replaced prettier with oxfmt; worktrees not yet rebased past that
-- still carry .prettierrc.json and must keep prettier. Exactly one of oxfmt
-- and prettierd runs per buffer. conform's builtin oxfmt root detection also
-- matches vite.config.ts, which would catch repos that never adopted oxfmt.
local function uses_oxfmt(ctx)
  return vim.fs.root(ctx.dirname, { ".oxfmtrc.json", ".oxfmtrc.jsonc" }) ~= nil
end

-- conform's builtin eslint_d runs from any package.json and errors on every
-- save where no eslint config exists, as in Paramify since it moved to oxlint.
---@param config_files string[]
local function config_root(config_files)
  return function(_, ctx)
    return vim.fs.root(ctx.dirname, config_files)
  end
end

-- prettierd detaches a daemon per working directory and never idles out,
-- so record each directory it ran in and stop those daemons on exit.
local prettierd_dirs = {}

local function prettierd_cwd(self, ctx)
  local dir = require("conform.formatters.prettierd").cwd(self, ctx) or vim.fn.getcwd()
  prettierd_dirs[dir] = true
  return dir
end

local function stop_prettierd_daemons()
  for dir in pairs(prettierd_dirs) do
    vim.system({ "prettierd", "stop" }, { cwd = dir, detach = true })
  end
end

return {
  "stevearc/conform.nvim",
  event = { "BufWritePre" },
  cmd = { "ConformInfo" },
  keys = {
    {
      "<leader>cf",
      function()
        require("conform").format({ async = true, lsp_format = "fallback" })
      end,
      mode = { "n", "v" },
      desc = "Format buffer or selection",
    },
    {
      "<leader>cF",
      function()
        vim.g.disable_autoformat = not vim.g.disable_autoformat
        vim.notify("Format on save " .. (vim.g.disable_autoformat and "disabled" or "enabled"))
      end,
      desc = "Toggle format on save (global)",
    },
  },
  opts = {
    formatters_by_ft = {
      typescript = biome_or({ "eslint_d", "oxlint", "oxfmt", "prettierd" }),
      typescriptreact = biome_or({ "eslint_d", "oxlint", "oxfmt", "prettierd" }),
      javascript = biome_or({ "eslint_d", "oxlint", "oxfmt", "prettierd" }),
      javascriptreact = biome_or({ "eslint_d", "oxlint", "oxfmt", "prettierd" }),
      json = biome_or({ "oxfmt", "prettierd" }),
      jsonc = biome_or({ "oxfmt", "prettierd" }),
      css = biome_or({ "oxfmt", "prettierd" }),
      -- biome handles neither markdown nor yaml
      markdown = { "oxfmt", "prettierd" },
      yaml = { "oxfmt", "prettierd" },
      html = { "oxfmt", "prettierd" },
      lua = { "stylua" },
      cs = { "csharpier" },
    },
    formatters = {
      eslint_d = {
        cwd = config_root({
          "eslint.config.js",
          "eslint.config.mjs",
          "eslint.config.cjs",
          "eslint.config.ts",
          "eslint.config.mts",
          "eslint.config.cts",
          ".eslintrc.js",
          ".eslintrc.cjs",
          ".eslintrc.json",
          ".eslintrc.yaml",
          ".eslintrc.yml",
          ".eslintrc",
        }),
        require_cwd = true,
      },
      oxlint = {
        cwd = config_root({ ".oxlintrc.json", ".oxlintrc.jsonc", "oxlint.config.ts" }),
        require_cwd = true,
      },
      oxfmt = {
        condition = function(_, ctx)
          return uses_oxfmt(ctx)
        end,
      },
      prettierd = {
        cwd = prettierd_cwd,
        condition = function(_, ctx)
          return not uses_oxfmt(ctx)
        end,
      },
      -- conform's builtin targets the csharpier >= 0.30 CLI
      -- (`format --stdin-path`); projects pinning 0.28.x in
      -- .config/dotnet-tools.json need `--write-stdout` instead.
      csharpier = {
        command = "dotnet",
        args = { "csharpier", "--write-stdout" },
        stdin = true,
        cwd = function(_, ctx)
          return vim.fs.root(ctx.dirname, function(name)
            return name == "global.json" or name:match("%.sln$") ~= nil
          end)
        end,
      },
    },
    format_on_save = function(bufnr)
      if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
        return
      end
      local name = vim.api.nvim_buf_get_name(bufnr)
      local basename = vim.fs.basename(name)
      if basename:match("%.lock$") or basename:match("^.+%-lock%.json$") then
        return
      end
      return { timeout_ms = 1500, lsp_format = "fallback" }
    end,
  },
  init = function()
    vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"
    vim.api.nvim_create_autocmd("VimLeavePre", {
      group = vim.api.nvim_create_augroup("stop_prettierd", { clear = true }),
      callback = stop_prettierd_daemons,
    })
  end,
}
