-- NixOS: language servers, formatters and linters come from Nix (on PATH).
-- Mason only installs debug adapters, which ship their own runtimes.
return {
  -- Without mason-lspconfig, LazyVim enables every server straight from PATH
  { "mason-org/mason-lspconfig.nvim", enabled = false },

  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      -- Nix-provided tools win over anything Mason drops in its bin dir
      opts.PATH = "append"
      -- Extras queue up lots of tools that Nix already provides; Mason only gets
      -- the debug adapters (+ hadolint, broken in nixpkgs 26.11). debugpy is
      -- listed explicitly: the python extra expects `debugpy-adapter` on PATH.
      opts.ensure_installed = { "codelldb", "debugpy", "js-debug-adapter", "hadolint" }
    end,
  },
}
