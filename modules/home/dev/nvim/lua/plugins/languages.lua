-- Languages without a LazyVim extra
vim.filetype.add({ extension = { k = "kcl" } }) -- vim maps .k to "kwt" by default

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        bashls = {}, -- also runs shellcheck
        ols = {}, -- Odin
        cue = {}, -- `cue lsp`
        kcl = {}, -- kcl-language-server
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "odin", "cue", "kcl", "hyprlang", "lua", "bash", "just" } },
  },
  {
    "stevearc/conform.nvim",
    opts = { formatters_by_ft = { sh = { "shfmt" }, bash = { "shfmt" } } },
  },
}
