--

-- WARN: required rex/rex in system, `~/.local/share/nvim/lazy/rex-nvim/install.sh`
--
-- rex-multiplexer, можно объединять с любым cli/tui;
-- ai: opencode, pi, gemini cli, etc,
-- remote-pc: tailscale, talos, ssh;

return {
  {
    "emretuna/rex-nvim",
    opts = { prefix = "<leader>t" }, -- Terminal group shared with ToggleTerm
    specs = {
      {
        "AstroNvim/astrocore",
        opts = function(_, opts)
          -- lazygit already lives on <Leader>gg; free <Leader>tl for rex
          opts.mappings.n["<Leader>tl"] = false
        end,
      },
    },
  },
}
