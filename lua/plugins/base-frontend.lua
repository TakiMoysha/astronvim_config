-- if true then return {} end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE

---@type LazySpec
return {
  { import = "astrocommunity.pack.html-css" },

  {
    "mason-org/mason-lspconfig.nvim",
    optional = true,
    opts = function(_, opts)
      -- здесь имена lspconfig (не Mason): "html" (Mason: html-lsp), "cssls" (Mason: css-lsp)
      -- NOTE: tailwindcss сюда НЕ добавляем: AstroNvim обнуляет ensure_installed у mason-lspconfig,
      -- когда установлен mason-tool-installer (astronvim/plugins/configs/mason-lspconfig.lua:4),
      -- поэтому бинарь ставится в mason-tool-installer под Mason-именем "tailwindcss-language-server".
      opts.ensure_installed = require("astrocore").list_insert_unique(opts.ensure_installed or {}, { "html", "cssls" })
      -- исключаем emmet (оба имени: старое emmet_ls и новое emmet_language_server).
      -- фильтр ensure_installed не запрещает запуск уже установленного сервера,
      -- реальное отключение — через handlers в astrolsp ниже.
      local disabled = { emmet_ls = true, emmet_language_server = true }
      opts.ensure_installed = vim.tbl_filter(function(server) return not disabled[server] end, opts.ensure_installed)
    end,
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    optional = true,
    -- исключаем emmet (оба Mason-имени: старое emmet-ls и новое emmet-language-server)
    opts = function(_, opts)
      -- только Mason-имена: "tailwindcss-language-server" ставит бинарь для lspconfig "tailwindcss"
      opts.ensure_installed = require("astrocore").list_insert_unique(opts.ensure_installed or {}, {
        "tailwindcss-language-server",
      })
      local disabled = { ["emmet-ls"] = true, ["emmet-language-server"] = true }
      opts.ensure_installed = vim.tbl_filter(function(tool) return not disabled[tool] end, opts.ensure_installed or {})
    end,
  },
  -- NOTE: оставлен только nvim-highlight-colors (с tailwind-поддержкой).
  -- NvChad/nvim-colorizer.lua отключен во избежание двойной подсветки и просадок perf.
  -- {
  --   "NvChad/nvim-colorizer.lua",
  --   optional = true,
  --   opts = {
  --     user_default_options = {
  --       names = true,
  --       tailwind = true,
  --     },
  --   },
  -- },
  {
    "AstroNvim/astrolsp",
    optional = true,
    ---@param opts AstroLSPOpts
    opts = function(_, opts)
      opts.handlers = vim.tbl_deep_extend("force", opts.handlers or {}, {
        emmet_ls = false,
        emmet_language_server = false,
      })
      opts.config = vim.tbl_deep_extend("force", opts.config or {}, {
        html = { init_options = { provideFormatter = false } },
        cssls = {
          -- NOTE: nvim-lspconfig уже даёт filetypes = { "css", "scss", "less" }, дублировать не нужно.
          init_options = {
            provideFormatter = false, -- using lsp (prettier, biome, ox)
          },
          -- NOTE: сервер делает settings[document.languageId], поэтому один блок settings.css
          -- не действует на .scss/.less (там остаются Unknown at rule @apply и т.п.).
          settings = (function()
            local lang = {
              validate = true,
              lint = {
                unknownAtRules = "ignore", -- @apply, @reference, @tailwind и прочие tailwind-атрибуты
              },
              completion = {
                triggerPropertyValueCompletion = true,
                completePropertyWithSemicolon = true,
              },
              hover = {
                documentation = true,
                references = true,
              },
            }
            return { css = lang, scss = vim.deepcopy(lang), less = vim.deepcopy(lang) }
          end)(),
        },
        tailwindcss = {
          -- NOTE: filetypes специально НЕ переопределяем: nvim-lspconfig даёт широкий список
          -- (html, css/scss/less, js/ts, vue, svelte, astro, markdown/mdx, php, heex...).
          -- Свой короткий список его бы обрезал.
          settings = {
            -- ВАЖНО: секция именно "tailwindCSS" — сервер запрашивает
            -- workspace/configuration{ section = "tailwindCSS" }, ключ "tailwindcss" он не читает.
            tailwindCSS = {
              -- NOTE: init_options.userLanguages объявлен deprecated самим сервером
              -- ("Please use the tailwindCSS.includeLanguages setting instead").
              includeLanguages = {
                rust = "html",
                vue = "html",
              },
              validate = true,
              classAttributes = { "class", "className", "class:list", "classList", "ngClass" },
              lint = {
                cssConflict = "warning",
                invalidApply = "error",
                invalidScreen = "error",
                invalidVariant = "error",
                invalidConfigPath = "error",
                invalidTailwindDirective = "error",
                recommendedVariantOrder = "warning",
              },
              experimental = {
                -- только tw()-паттерны: generic class=["']... уже покрыт classAttributes выше,
                -- а его включение сюда включает tailwind на любом проекте (шум + perf)
                classRegex = {
                  "tw`([^`]*)",
                  'tw="([^"]*)"',
                  'tw={"([^"}]*)',
                  "tw\\.\\w+`([^`]*)",
                  "tw\\(.*?\\)`([^`]*)",
                },
              },
            },
          },
        },
      })
      -- NOTE: schemastore для jsonls. Пак json (import через html-css) настраивает схемы через
      -- on_new_config — это lspconfig-легаси, vim.lsp.config его не вызывает (проверено: поле
      -- сохраняется в конфиге, но никогда не исполняется), поэтому схемы до сервера не доезжали.
      -- README b0o/SchemaStore.nvim для Neovim 0.11+ требует настраивать это напрямую в settings.
      opts.config = vim.tbl_deep_extend("force", opts.config or {}, {
        jsonls = {
          settings = {
            json = {
              schemas = require("schemastore").json.schemas(),
              validate = { enable = true },
            },
          },
        },
      })
    end,
  },

  {
    "brenoprata10/nvim-highlight-colors",
    optional = true,
    opts = {
      render = "background",
      enable_named_colors = true,
      enable_tailwind = true,
    },
  },
}
