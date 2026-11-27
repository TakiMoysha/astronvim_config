-- if true then return {} end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE

-- hybrid mode: vtsls (script) + vue_ls (template/css)
-- NOTE: исторический комментарий "single LSP mode: only vtsls (no volar)" был неверен —
-- см. config.vtsls.before_init ниже, там подключается @vue/typescript-plugin для .vue.

---@type LazySpec
return {
  -- =========================================================================================
  -- https://github.com/vuejs/language-tools/wiki/Neovim
  { import = "astrocommunity.pack.typescript" },
  -- =========================================================================================

  {
    "AstroNvim/astrocore",
    optional = true,
    opts = {
      treesitter = { ensure_installed = { "vue" } },
    },
  },

  -- picker (snacks.nvim): не показываем артефакты сборки Nuxt в поиске файлов/grep.
  -- NOTE: telescope в этой конфигурации не установлен — используется snacks.picker.
  {
    "folke/snacks.nvim",
    optional = true,
    opts = function(_, opts)
      local astrocore = require "astrocore"
      opts.picker = opts.picker or {}
      opts.picker.sources = opts.picker.sources or {}
      -- files — <Leader>ff, grep — <Leader>fw, grep_word — <Leader>fc
      for _, source in ipairs { "files", "grep", "grep_word" } do
        local cfg = opts.picker.sources[source] or {}
        cfg.exclude = astrocore.list_insert_unique(cfg.exclude or {}, { ".nuxt" })
        opts.picker.sources[source] = cfg
      end
    end,
  },

  {
    "AstroNvim/astrolsp",
    optional = true,
    ---@param opts AstroLSPOpts
    opts = function(_, opts)
      local astrocore = require "astrocore"
      local vtsls_ft = astrocore.list_insert_unique(vim.tbl_get(opts, "config", "vtsls", "filetypes") or {
        "javascript",
        "javascriptreact",
        "javascript.jsx",
        "typescript",
        "typescriptreact",
        "typescript.tsx",
      }, { "vue" })
      ---@diagnostic disable: missing-fields
      -- gs занят switch.vim (см. plugins/user.lua), поэтому goto source definition переезжает
      -- на gS. Родной маппинг astrocommunity pack.typescript.s версия на gs перетираем в false,
      -- иначе в .ts/.tsx/.js/.vue он буферным маппингом перекрывал switch.
      opts.mappings = opts.mappings or {}
      opts.mappings.n = opts.mappings.n or {}
      opts.mappings.n.gS = {
        function() require("vtsls").commands.goto_source_definition() end,
        desc = "Goto Source Definition (vtsls)",
        cond = function(client) return client.name == "vtsls" end,
      }
      opts.mappings.n.gs = false
      return astrocore.extend_tbl(opts, {
        -- отключаем форматеры кроме oxfmt
        formatting = {
          disabled = {
            "vtsls",
            "vue_ls",
            "volar",
            "emmet_ls",
            "emmet_language_server",
            "html",
            "cssls",
            "jsonls",
          },
        },
        config = {
          -- hybrid mode: vue_ls отвечает за template/css, vtsls (с @vue/typescript-plugin) — за script.
          -- NOTE: on_init-форвардинг tsserver/request НЕ переопределяем: стоковый nvim-lspconfig/lsp/vue_ls.lua
          -- уже содержит его, причем с retry (10x100мс пока vtsls аттачится) и nil-safe `r and r.body`.
          -- Кастомный on_init без retry ломал подсказки в .vue, если vue_ls стартовал раньше vtsls.
          vtsls = {
            filetypes = vtsls_ft,
            settings = {
              vtsls = {
                tsserver = {
                  globalPlugins = {},
                },
                experimental = {
                  maxInlayHintLength = 60,
                },
              },
              typescript = {
                -- для типов оставляем имена параметров и значения enum. Полный тип виден в hover (K).
                inlayHints = {
                  enumMemberValues = { enabled = true },
                  functionLikeReturnTypes = { enabled = true },
                  parameterNames = { enabled = "literals" },
                  parameterTypes = { enabled = false },
                  propertyDeclarationTypes = { enabled = false },
                  variableTypes = { enabled = true },
                },
                suggest = {
                  autoImports = true,
                  completeFunctionCalls = false,
                },
                preferences = {
                  -- "off" убивает подсказки символов из node_modules (watch, defineModel из 'vue',
                  -- Nuxt-автоимпорты) пока нет ручного import. Для perf не отключать, дефолт tsserver — "auto".
                  includePackageJsonAutoImports = "auto",
                },
              },
              javascript = {
                inlayHints = {
                  enumMemberValues = { enabled = true },
                  functionLikeReturnTypes = { enabled = false },
                  parameterNames = { enabled = "literals" },
                  parameterTypes = { enabled = false },
                  propertyDeclarationTypes = { enabled = false },
                  variableTypes = { enabled = false },
                },
                suggest = {
                  autoImports = true,
                  completeFunctionCalls = false,
                },
                preferences = {
                  -- см. коммент выше: "off" ломает auto-import подсказки из node_modules
                  includePackageJsonAutoImports = "auto",
                },
              },
            },
            before_init = function(_, config)
              local registry_ok, registry = pcall(require, "mason-registry")
              if not registry_ok then return end

              if registry.is_installed "vue-language-server" then
                config.settings = config.settings or {}
                config.settings.vtsls = config.settings.vtsls or {}
                config.settings.vtsls.tsserver = config.settings.vtsls.tsserver or {}
                config.settings.vtsls.tsserver.globalPlugins = config.settings.vtsls.tsserver.globalPlugins or {}
                for _, p in ipairs(config.settings.vtsls.tsserver.globalPlugins) do
                  if p.name == "@vue/typescript-plugin" then return end
                end
                table.insert(config.settings.vtsls.tsserver.globalPlugins, {
                  name = "@vue/typescript-plugin",
                  -- путь через mason-registry уважает кастомный install_root_dir,
                  -- в отличие от vim.fn.expand "$MASON/..." (зависит от порядка mason.setup())
                  location = registry.get_package("vue-language-server"):get_install_path()
                    .. "/node_modules/@vue/language-server",
                  languages = { "vue" },
                  configNamespace = "typescript",
                  enableForWorkspaceTypeScriptVersions = true,
                })
              end
            end,
          },
        },
      })
      ---@diagnostic enable: missing-fields
    end,
  },
  -- formatter: только oxfmt, без fallback на LSP (vtsls/vue_ls)
  {
    "stevearc/conform.nvim",
    optional = true,
    event = "User AstroFile",
    cmd = "ConformInfo",
    opts = function(_, opts)
      opts.formatters_by_ft = opts.formatters_by_ft or {}
      -- NOTE: astrolsp.formatting.disabled действует только на vim.lsp.buf.format
      -- (он выставляет свой filter для astrolsp). Conform форматирует через
      -- conform.lsp_format.get_format_clients и про этот список не знает,
      -- поэтому при падении/отсутствии oxfmt в .vue в форматирование шли
      -- и vtsls, и vue_ls. Отсекаем LSP-клиентов именно в conform: filter —
      -- единственная из опций filetype-уровня, которую conform пробрасывает в LSP-путь.
      local no_lsp = function() return false end
      for _, ft in ipairs {
        "javascript",
        "javascriptreact",
        "typescript",
        "typescriptreact",
        "vue",
        "css",
        "scss",
        "less",
        "html",
        "json",
        "jsonc",
      } do
        opts.formatters_by_ft[ft] = { "oxfmt", filter = no_lsp }
      end
      opts.default_format_opts = vim.tbl_deep_extend("force", opts.default_format_opts or {}, {
        -- "fallback", а не "never": oxfmt покрывает только перечисленные выше frontend-ft
        -- (для них conform возьмёт внешний форматтер и в LSP не пойдёт), а rust/python и прочие
        -- без conform-форматтера должны форматироваться штатным LSP (rust-analyzer/rustfmt, ruff).
        lsp_format = "fallback",
        timeout_ms = 1500,
      })
      -- Автоформат на :w для frontend выключен (для остальных форматтеров на :w тоже ничего
      -- не настроено — conform-пак из community ставит свою функцию, которая читает
      -- vim.b.autoformat/vim.g.autoformat). Здесь оставляем именно функцию, а не `false`:
      -- с `false` маппинги <Leader>uf / <Leader>uF остаются, но переключают флаг, который
      -- больше никто не читает ("Buffer autoformatting on" и ничего не происходит).
      -- Форматируешь вручную: <Leader>lf / :Format (conform → oxfmt для frontend, LSP для прочих).
      opts.format_on_save = function(bufnr)
        if vim.F.if_nil(vim.b[bufnr].autoformat, vim.g.autoformat, false) then return { lsp_format = "fallback" } end
      end
    end,
  },
  -- -- testing: TODO: find out how use
  -- {
  --   "nvim-neotest/neotest",
  --   optional = true,
  --   dependencies = {
  --     { "nvim-neotest/neotest-jest" },
  --   },
  --   opts = function(_, opts)
  --     opts.adapters = opts.adapters or {}
  --     table.insert(
  --       opts.adapters,
  --       require "neotest-jest" {
  --         jestCommand = "bun test --",
  --         env = { CI = true },
  --         cwd = function() return vim.fn.getcwd() end,
  --       }
  --     )
  --   end,
  -- },
  -- {
  --   "vuki656/package-info.nvim",
  --   dependencies = { "MunifTanjim/nui.nvim" },
  --   opts = {},
  --   event = "BufRead package.json",
  -- },
  -- exclude noisy LSPs from auto-start (mason-lspconfig Neovim 0.11+)
  {
    "mason-org/mason-lspconfig.nvim",
    optional = true,
    opts = function(_, opts)
      -- vue_ls — актуальное имя (volar — legacy). oxfmt/oxlint — LSP, тоже отсюда.
      opts.ensure_installed =
        require("astrocore").list_insert_unique(opts.ensure_installed or {}, { "vue_ls", "oxfmt", "oxlint" })
    end,
  },
  -- no-lsp tools installer
  -- имена здесь — Mason-имена (registry), не lspconfig-имена:
  -- "vue-language-server" (Mason) == "vue_ls" (lspconfig/mason-lspconfig)
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    optional = true,
    opts = function(_, opts)
      -- only ensure if it installed (not setup)
      opts.ensure_installed = require("astrocore").list_insert_unique(opts.ensure_installed or {}, {
        "vtsls",
        "js-debug-adapter",
        "vue-language-server",
        "oxlint",
        "oxfmt",
      })
    end,
  },
  -- {
  --   "jay-babu/mason-nvim-dap.nvim",
  --   optional = true,
  --   opts = function(_, opts)
  --     opts.ensure_installed = require("astrocore").list_insert_unique(opts.ensure_installed or {}, { "js" })
  --   end,
  -- },
  -- NOTE: mason-null-ls удален: none-ls.nvim отключен (lua/plugins/none-ls.lua),
  -- oxlint работает как нативный LSP (см. mason-lspconfig выше).
}
