if true then return {} end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE

-- AI inline completion (ghost text): https://github.com/supermaven-inc/supermaven-nvim
--
-- Установка/вход:
--   :SupermavenUseFree   — free tier (создаёт ключ в ~/.supermaven/config.json)
--   :SupermavenUsePro    — ссылка на активацию Pro
-- Команды: :SupermavenStart | :SupermavenStop | :SupermavenRestart | :SupermavenToggle
--          :SupermavenStatus | :SupermavenShowLog | :SupermavenClearLog | :SupermavenLogout
--
-- NOTE: плагин рисует свой virt_text рядом с курсором, поэтому ghost text у blink.cmp
--       нужно выключить (см. plugins/user.lua), иначе будет две подсказки одновременно.

---@type LazySpec
return {
  { import = "astrocommunity.completion.supermaven-nvim" },

  {
    "supermaven-inc/supermaven-nvim",
    event = "VeryLazy",

    -- astrocommunity по умолчанию ставит accept=<C-l>, clear=<C-h>, accept_word=<C-w>;
    -- <C-h> и <C-w> в insert mode — это backspace и удаление слова, их лучше не забирать.
    -- Клавиши как у minuet, чтобы не переучиваться.
    opts = {
      keymaps = {
        accept_suggestion = "<A-w>",
        accept_word = "<A-a>",
        clear_suggestion = "<A-e>",
      },
      log_level = "warn",
      disable_inline_completion = false, -- true = только источник для cmp/blink, без ghost text
      disable_keymaps = false,

      -- плагин работает с именем файла, в спец-буферах подсказки не нужны
      ignore_filetypes = {
        "TelescopePrompt",
        "snacks_picker_input",
        "snacks_picker_list",
        "NvimTree",
        "neo-tree",
        "oil",
        "help",
        "man",
        "qf",
        "lazy",
        "mason",
        "gitcommit",
        "terminal",
        "toggleterm",
        "typst-preview",
        "checkhealth",
        "notify",
        "noice",
        "snacks_notif",
        "dap-repl",
        "dapui_scopes",
        "dapui_breakpoints",
        "dapui_stacks",
        "dapui_watches",
        "dapui_console",
      },

      -- NOTE: `condition` намеренно не используется — при каждом stop/start плагин
      -- заново регистрирует BufEnter autocmd и они копятся. Вместо этого — ignore_filetypes.

      -- чтобы подсказка не сливалась с обычным текстом; нужны ОБА поля,
      -- иначе плагин откатывается на highlight "Comment"
      color = {
        suggestion_color = "#6C7086",
        cterm = 244,
      },
    },

    config = function(_, opts)
      require("supermaven-nvim").setup(opts)

      vim.keymap.set("n", "<Leader>;", "<cmd>SupermavenToggle<CR>", { desc = "Toggle AI inline completion" })
      vim.keymap.set("n", "<Leader>;s", "<cmd>SupermavenStatus<CR>", { desc = "Supermaven status" })
      vim.keymap.set("n", "<Leader>;l", "<cmd>SupermavenShowLog<CR>", { desc = "Supermaven log" })
    end,
  },
}
