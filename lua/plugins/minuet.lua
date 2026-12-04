if true then return {} end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE

-- AI autocomplete: https://github.com/milanglacier/minuet-ai.nvim
--
-- По умолчанию выключен: ничего не запрашивается и ghost text не появляется,
-- пока не включишь вручную:
--   :MinuetEnable | :MinuetDisable | :MinuetToggle  (или <Leader>;)
-- Ручной вызов при этом работает всегда:
--   <C-Space> — открыть меню blink (в т.ч. с minuet), <A-]> — запросить ghost text.
--
-- Для пресета lmstudio раз в минуту пингуем локальный сервер. Если он не
-- отвечает — авто-дополнение уходит в кулдаун на минуту, затем пробуем снова.

local augroup = vim.api.nvim_create_augroup("UserMinuet", { clear = true })
local uv = vim.uv or vim.loop

---@class MinuetHealth
local health = {
  preset = "lmstudio",
  interval = 60 * 1000, -- пинг раз в минуту, когда всё хорошо
  cooldown = 60 * 1000, -- пауза после неудачного пинга
  timeout = 2000, -- таймаут самого curl, мс
  active = false, -- выставлен ли пресет lmstudio
  down = false,
  down_until = 0,
  pending = false,
  timer = nil,
  epoch = 0, -- инвалидирует результаты старых пингов
}

local function minuet_instance()
  local ok, minuet = pcall(require, "minuet")
  if ok and minuet.config then return minuet end
end

---Сервер доступен: либо это не lmstudio, либо кулдаун уже прошёл
local function healthy() return not health.active or uv.now() >= health.down_until end

local function sync_buffers(on)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) then vim.b[buf].minuet_virtual_text_auto_trigger = on end
  end
end

local function apply_state()
  local on = vim.g.minuet_enabled and healthy()
  sync_buffers(on)

  local minuet = minuet_instance()
  if minuet then minuet.config.blink.enable_auto_complete = on end
end

-- vim.defer_fn returns a uv timer handle on newer Neovim, a numeric id on older ones
local function cancel_timer()
  if not health.timer then return end

  if type(health.timer) == "number" then
    vim.fn.timer_stop(health.timer)
  else
    pcall(function()
      health.timer:stop()
      health.timer:close()
    end)
  end
  health.timer = nil
end

local function stop_cycle()
  cancel_timer()
  health.epoch = health.epoch + 1
  health.pending = false
  health.down = false
  health.down_until = 0
end

local ping

local function schedule_ping(delay)
  cancel_timer()
  if not (health.active and vim.g.minuet_enabled) then return end

  health.timer = vim.defer_fn(function()
    health.timer = nil
    ping()
  end, delay)
end

local function ping_url()
  local minuet = minuet_instance()
  local fim = minuet and minuet.config.provider_options.openai_fim_compatible or {}
  local endpoint = fim.end_point or "http://localhost:1234/v1/completions"
  -- /v1/models — дешёвая проверка того, что сервер (и модели) отвечают
  local url = endpoint:gsub("/v1/completions%s*$", "/v1/models")
  return url == endpoint and endpoint or url
end

ping = function(force)
  if not (health.active and vim.g.minuet_enabled) then return end
  if health.pending and not force then return end

  local epoch = health.epoch
  health.pending = true

  vim.system({
    "curl",
    "-sS",
    "-o",
    "/dev/null",
    "-w",
    "%{http_code}",
    "--max-time",
    tostring(health.timeout / 1000),
    ping_url(),
  }, { text = true, timeout = health.timeout + 500 }, function(result)
    vim.schedule(function()
      if epoch ~= health.epoch or not (health.active and vim.g.minuet_enabled) then
        health.pending = false
        return
      end
      health.pending = false

      local code = tonumber(result.stdout or "")
      local ok = result.code == 0 and code and code >= 200 and code < 300

      if ok then
        local was_down = health.down
        health.down = false
        health.down_until = 0
        apply_state()
        if was_down then
          vim.notify(
            "Minuet: lmstudio доступен — автодополнение возобновлено",
            vim.log.levels.INFO
          )
        end
        schedule_ping(health.interval)
      else
        if not health.down then
          vim.notify(
            ("Minuet: lmstudio не отвечает — пауза %d c"):format(health.cooldown / 1000),
            vim.log.levels.WARN
          )
        end
        health.down = true
        health.down_until = uv.now() + health.cooldown
        apply_state()
        pcall(function() require("minuet.virtualtext").action.dismiss() end)
        schedule_ping(health.cooldown) -- повтор сразу после окончания кулдауна
      end
    end)
  end)
end

local function set_enabled(on)
  vim.g.minuet_enabled = on
  apply_state()

  if not on then
    pcall(function() require("minuet.virtualtext").action.dismiss() end)
    stop_cycle()
  elseif health.active then
    schedule_ping(0)
  end

  vim.notify("Minuet: completions " .. (on and "enabled" or "disabled"), vim.log.levels.INFO)
end

---@type LazySpec
return {
  { import = "astrocommunity.ai.minuet-ai-nvim" },

  {
    "milanglacier/minuet-ai.nvim",
    main = "minuet",
    -- plugin is tiny and needs to be set up to own its keymaps/commands,
    -- so loading it eagerly keeps :Minuet* always available
    lazy = false,

    opts = {
      provider = "gemini",
      request_timeout = 2.5,
      throttle = 1000,
      debounce = 400,
      notify = "warn",

      -- авто-запросы (blink/lsp/ghost text) не стартуют во время кулдауна;
      -- ручные вызовы (<A-]>, <C-Space>) predicates не проверяют
      enable_predicates = { function() return healthy() end },

      -- inline ghost text (windsurf-like), gated by :MinuetEnable
      virtualtext = {
        auto_trigger_ft = {}, -- * we manage the trigger ourselves in `init`
        auto_trigger_ignore_ft = { "TelescopePrompt", "snacks_picker_input", "NvimTree", "oil" },
        show_on_completion_menu = false,
        keymap = {
          accept = "<A-w>", -- whole suggestion
          accept_line = "<A-a>", -- one line
          next = "<A-]>", -- also asks for a suggestion manually
          prev = "<A-[>",
          dismiss = "<A-e>",
        },
      },

      -- minuet inside blink menu: manual (<C-Space>) only until enabled
      blink = { enable_auto_complete = false },

      provider_options = {
        gemini = {
          model = "gemini-2.5-flash",
          api_key = "GEMINI_API_KEY", -- имя переменной окружения, не сам ключ
          stream = true,
          optional = {
            generationConfig = {
              maxOutputTokens = 256,
              thinkingConfig = { thinkingBudget = 0 }, -- no thinking = lower latency
            },
          },
        },
      },

      -- :Minuet change_preset ollama   -- local model
      -- :Minuet change_preset original -- back to the config above
      presets = {
        lmstudio = {
          provider = "openai_fim_compatible",
          n_completions = 1,
          context_window = 1024,
          request_timeout = 3,
          provider_options = {
            openai_fim_compatible = {
              api_key = "TERM", -- placeholder, local server ignores it
              name = "lmstudio",
              end_point = "http://localhost:1234/v1/completions",
              -- model = "qwen2.5-coder-7b-instruct",
              model = "prism-ml/bonsai-27b",
              optional = { max_tokens = 524, top_p = 0.3 },
            },
          },
        },
      },
    },

    init = function()
      vim.g.minuet_enabled = false

      -- buffers opened while enabled must keep triggering
      vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
        group = augroup,
        callback = function(args)
          if vim.g.minuet_enabled and healthy() then vim.b[args.buf].minuet_virtual_text_auto_trigger = true end
        end,
        desc = "minuet: auto trigger only when enabled",
      })
    end,

    config = function(_, opts)
      local minuet = require "minuet"
      minuet.setup(opts)

      -- переключение пресета управляет пингом: проверяем только lmstudio
      local change_preset = minuet.change_preset
      minuet.change_preset = function(preset)
        change_preset(preset)
        stop_cycle()
        health.active = preset == health.preset
        apply_state()
        if health.active and vim.g.minuet_enabled then schedule_ping(0) end
      end

      vim.api.nvim_create_user_command(
        "MinuetEnable",
        function() set_enabled(true) end,
        { desc = "Enable minuet completions" }
      )
      vim.api.nvim_create_user_command(
        "MinuetDisable",
        function() set_enabled(false) end,
        { desc = "Disable minuet completions" }
      )
      vim.api.nvim_create_user_command(
        "MinuetToggle",
        function() set_enabled(not vim.g.minuet_enabled) end,
        { desc = "Toggle minuet completions" }
      )
      vim.api.nvim_create_user_command("MinuetPing", function()
        if not health.active then
          vim.notify("Minuet: ping доступен только для пресета lmstudio", vim.log.levels.WARN)
          return
        end
        ping(true)
      end, { desc = "Ping lmstudio and refresh minuet completions" })

      -- vim.keymap.set("n", "<Leader>;", "<cmd>MinuetToggle<CR>", { desc = "Toggle AI completions" })
      -- vim.keymap.set("n", "<Leader>;b", "<cmd>Minuet blink toggle<CR>", { desc = "Toggle AI in blink menu" })
      -- vim.keymap.set("n", "<Leader>;o", "<cmd>Minuet change_preset lmstudio<CR>", { desc = "AI: local model (lmstudio)" })
      -- vim.keymap.set("n", "<Leader>;g", "<cmd>Minuet change_preset original<CR>", { desc = "AI: cloud model (gemini)" })
    end,
  },
}
