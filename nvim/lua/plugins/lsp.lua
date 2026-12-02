return {
  {
    "mason-org/mason.nvim",
    cmd = "Mason",
    build = ":MasonUpdate",
    opts = {
      ui = { border = "rounded" },
    },
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    dependencies = { "mason-org/mason.nvim" },
    cmd = { "MasonToolsInstall", "MasonToolsUpdate" },
    event = "VeryLazy",
    opts = {
      ensure_installed = {
        "eslint-lsp",
        "biome",
        "json-lsp",
        "bash-language-server",
        "marksman",
        "prisma-language-server",
        "omnisharp",
      },
      auto_update = false,
      run_on_start = true,
    },
  },
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "mason-org/mason.nvim",
      "WhoIsSethDaniel/mason-tool-installer.nvim",
      "saghen/blink.cmp",
    },
    config = function()
      local capabilities = require("blink.cmp").get_lsp_capabilities()

      vim.diagnostic.config({
        virtual_text = { prefix = "●", spacing = 2 },
        severity_sort = true,
        update_in_insert = false,
        float = { border = "rounded", source = true },
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "✘",
            [vim.diagnostic.severity.WARN] = "▲",
            [vim.diagnostic.severity.HINT] = "⚑",
            [vim.diagnostic.severity.INFO] = "»",
          },
        },
      })

      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("lsp_attach_keymaps", { clear = true }),
        callback = function(event)
          local bufnr = event.buf
          local map = function(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
          end
          map("n", "gd", vim.lsp.buf.definition, "LSP: definition")
          map("n", "gD", vim.lsp.buf.declaration, "LSP: declaration")
          map("n", "gr", vim.lsp.buf.references, "LSP: references")
          map("n", "gi", vim.lsp.buf.implementation, "LSP: implementation")
          map("n", "gy", vim.lsp.buf.type_definition, "LSP: type definition")
          map("n", "K", vim.lsp.buf.hover, "LSP: hover docs")
          map("n", "<leader>rn", vim.lsp.buf.rename, "LSP: rename symbol")
          map("n", "<leader>ca", vim.lsp.buf.code_action, "LSP: code action")
          map("x", "<leader>ca", vim.lsp.buf.code_action, "LSP: code action")
          map("n", "<leader>cd", vim.diagnostic.open_float, "LSP: diagnostic float")
          map("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, "Prev diagnostic")
          map("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, "Next diagnostic")
          map("n", "<leader>ih", function()
            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }), { bufnr = bufnr })
          end, "Toggle inlay hints")
        end,
      })

      vim.lsp.config("*", {
        capabilities = capabilities,
      })

      local inlay_hints = {
        parameterNames = { enabled = "all", suppressWhenArgumentMatchesName = true },
        parameterTypes = { enabled = true },
        variableTypes = { enabled = true },
        propertyDeclarationTypes = { enabled = true },
        functionLikeReturnTypes = { enabled = true },
        enumMemberValues = { enabled = true },
      }

      -- tsrs is not in the Mason registry: it is installed by hand, pinned, at this path.
      -- Root on the lockfile, not the nearest tsconfig, so a repo gets one server.
      vim.lsp.config("tsrs", {
        cmd = {
          vim.fs.joinpath(vim.env.HOME, ".local/share/tsrs/node_modules/@tsrs/darwin-arm64/tsrs"),
          "--lsp",
          "--stdio",
        },
        filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
        root_markers = { { "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock" }, ".git" },
        settings = {
          typescript = {
            preferences = {
              importModuleSpecifier = "non-relative",
              importModuleSpecifierEnding = "auto",
            },
            inlayHints = inlay_hints,
          },
          javascript = {
            inlayHints = inlay_hints,
          },
        },
      })

      -- ZenStack's language server ships inside the project's own `zenstack`
      -- package, not Mason, so it runs from there at the project's version.
      local zenstack_server = "zenstack/language-server/main.js"
      vim.lsp.config("zenstack", {
        cmd = function(dispatchers, config)
          return vim.lsp.rpc.start(
            { "node", vim.fs.joinpath(config.root_dir, "node_modules", zenstack_server), "--stdio" },
            dispatchers,
            { cwd = config.root_dir }
          )
        end,
        filetypes = { "zmodel" },
        -- Its formatter ignores tabSize and reindents 4-space schemas to 2,
        -- rewriting nearly every line on save.
        on_init = function(client)
          client.server_capabilities.documentFormattingProvider = false
          client.server_capabilities.documentRangeFormattingProvider = false
        end,
        root_dir = function(bufnr, on_dir)
          local root = vim.fs.root(bufnr, function(name, path)
            return name == "node_modules" and vim.uv.fs_stat(vim.fs.joinpath(path, name, zenstack_server)) ~= nil
          end)
          if root then
            on_dir(root)
          end
        end,
      })

      -- eslint and biome each attach only where their own config file exists,
      -- so enabling both keeps work (eslint) and personal (biome) repos apart.
      vim.lsp.enable({ "tsrs", "eslint", "biome", "jsonls", "bashls", "marksman", "prismals", "zenstack", "omnisharp" })
    end,
  },
}
