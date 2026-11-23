-- if true then return {} end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE

---@type LazySpec
return {
  {
    "AstroNvim/astrocore",
    optional = true,
    ---@type AstroCoreOpts
    opts = {
      treesitter = { ensure_installed = { "markdown", "markdown_inline" } },
      filetypes = {
        extension = {
          mdx = "markdown.mdx",
        },
      },
      autocmds = {
        markdown_wrap = {
          {
            event = "FileType",
            pattern = { "markdown", "markdown.mdx" },
            desc = "Enable wrap for markdown",
            callback = function() vim.opt_local.wrap = true end,
          },
        },
      },
    },
  },
  {
    "mason-org/mason.nvim",
    optional = true,
    opts = function(_, opts)
      opts.registries = opts.registries or {
        "github:mason-org/mason-registry",
      }
      opts.registries = require("astrocore").list_insert_unique(opts.registries, {
        "lua:mason-custom-registry",
      })
    end,
  },
  {
    "mason-org/mason-lspconfig.nvim",
    optional = true,
    opts = function(_, opts)
      opts.ensure_installed =
        require("astrocore").list_insert_unique(opts.ensure_installed, { "iwes", "marksman", "mdx_analyzer" })
    end,
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    optional = true,
    opts = function(_, opts)
      opts.ensure_installed = require("astrocore").list_insert_unique(opts.ensure_installed, {  "iwe", "marksman" })
    end,
  },
  -- iwes (IWE language server) ставится не из Mason, а отдельно:
  --   cargo install iwes   (или: npm i -g @iwe-org/iwe)
  -- поэтому регистрируем его руками через astrolsp (он делает vim.lsp.config + vim.lsp.enable).
  {
    "AstroNvim/astrolsp",
    optional = true,
    opts = function(_, opts)
      opts.servers = require("astrocore").list_insert_unique(opts.servers or {}, { })
      opts.config = vim.tbl_deep_extend("force", opts.config or {}, {
        iwes = {
          cmd = { "iwes" },
          filetypes = { "markdown" },
          -- официальный конфиг из iwe.nvim: только .iwe
          -- (.git отсюда убран — иначе сервер поднимался бы в любом git-репозитории)
          -- root_markers = { ".iwe" },
          -- workspace_required = true,
        },
      })
    end,
  },
}
