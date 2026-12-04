{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  cfg = config.my.editors;
in
{
  options.my.editors.enable = lib.mkEnableOption "Neovim with LazyVim";

  config = lib.mkIf cfg.enable (
    {
      # Plain package, not programs.neovim: that module writes nvim/init.lua, which
      # would clash with the LazyVim config directory linked in below.
      home.sessionVariables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      };
      home.shellAliases = {
        vi = "nvim";
        vim = "nvim";
      };

      # LazyVim lives in the repo and is symlinked in, so :LazyExtras, plugin updates
      # and lazy-lock.json land in git. The VM has no checkout, so it gets a store copy.
      xdg.configFile."nvim".source =
        if osConfig.my.isVM then
          ./nvim
        else
          config.lib.file.mkOutOfStoreSymlink "${osConfig.my.repoPath}/modules/home/dev/nvim";

      home.packages = with pkgs; [
        neovim

        # LazyVim requirements (git, gcc, rg, fd, fzf, lazygit are installed elsewhere)
        tree-sitter
        curl
        unzip
        imagemagick # snacks.image: render images in ghostty/kitty
        ghostscript # snacks.image: PDFs

        # Go
        gopls
        gofumpt
        gotools # goimports
        golangci-lint
        gomodifytags
        impl
        delve

        # Rust (rustup's rust-analyzer proxy needs a component; this one always works)
        (lib.hiPrio rust-analyzer)

        # Python
        basedpyright
        ruff

        # TypeScript / JavaScript / web
        vtsls
        vscode-langservers-extracted # eslint, json, html, css
        prettierd
        prettier

        # C / C++
        clang-tools # clangd, clang-format
        neocmakelsp
        cmake-lint
        cmake-format

        # Kubernetes, containers, config files
        yaml-language-server
        helm-ls
        dockerfile-language-server
        docker-compose-language-service
        # hadolint: broken in nixos-26.11 (Haskell deps); Mason installs the static binary
        taplo

        # Markdown
        marksman
        markdownlint-cli2
        markdown-toc

        # Nix, Lua, shell, Zig, Odin, CUE, KCL
        nil
        nixfmt
        lua-language-server
        stylua
        bash-language-server
        shellcheck
        shfmt
        zls
        ols
        cue
        kcl-language-server
      ];
    }
    # LazyVim themes itself (tokyonight in nvim/lua/plugins/colorscheme.lua).
    # stylix's home-manager options only exist on hosts where stylix is enabled.
    // lib.optionalAttrs osConfig.stylix.enable {
      stylix.targets.neovim.enable = false;
    }
  );
}
