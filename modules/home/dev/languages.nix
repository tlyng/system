# Language profiles: toolchain + language server + formatter + debugger.
# Projects can still pin exact versions with flox or a devshell; these are the
# everyday defaults available in every shell.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.languages;
in
{
  options.my.languages = {
    go.enable = lib.mkEnableOption "Go";
    rust.enable = lib.mkEnableOption "Rust (via rustup)";
    zig.enable = lib.mkEnableOption "Zig";
    odin.enable = lib.mkEnableOption "Odin";
    c.enable = lib.mkEnableOption "C/C++ tooling (clangd, cmake, debuggers)";
    python.enable = lib.mkEnableOption "Python (ruff, basedpyright; uv comes with the AI module)";
    typescript.enable = lib.mkEnableOption "TypeScript/JavaScript tooling";
    lua.enable = lib.mkEnableOption "Lua (handy for the Hyprland config)";
    cue.enable = lib.mkEnableOption "CUE (+ timoni for Kubernetes packages)";
    kcl.enable = lib.mkEnableOption "KCL";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.go.enable {
      programs.go = {
        enable = true;
        env.GOPATH = "${config.home.homeDirectory}/go";
      };
      home.sessionPath = [ "${config.home.homeDirectory}/go/bin" ];
      home.packages = with pkgs; [
        gopls
        golangci-lint
        delve
        gotestsum
        gofumpt
        gotools # goimports, stringer, ...
        gomodifytags
        impl
      ];
    })

    (lib.mkIf cfg.rust.enable {
      # rustup manages toolchains; first time: `rustup default stable`
      home.packages = with pkgs; [
        rustup
        # rustup's rust-analyzer proxy needs a component; this one always works
        (lib.hiPrio rust-analyzer)
        bacon
        cargo-nextest
        cargo-watch
        cargo-edit
        cargo-expand
      ];
      home.sessionPath = [ "${config.home.homeDirectory}/.cargo/bin" ];
    })

    (lib.mkIf cfg.zig.enable {
      home.packages = with pkgs; [
        zig
        zls
      ];
    })

    (lib.mkIf cfg.odin.enable {
      home.packages = with pkgs; [
        odin
        ols
      ];
    })

    (lib.mkIf cfg.c.enable {
      # gcc comes from the system dev tools; clang-tools gives clangd/clang-format
      home.packages = with pkgs; [
        clang-tools
        gdb
        lldb
        cmake
        ninja
        meson
        pkg-config
        valgrind
        neocmakelsp
        cmake-lint
        cmake-format
      ];
    })

    (lib.mkIf cfg.python.enable {
      home.packages = with pkgs; [
        python3
        ruff
        basedpyright
      ];
    })

    (lib.mkIf cfg.typescript.enable {
      home.packages = with pkgs; [
        typescript
        typescript-language-server
        vtsls # LazyVim's TypeScript LSP
        vscode-langservers-extracted # eslint, json, html, css
        prettierd
        prettier
        biome
        pnpm
      ];
    })

    (lib.mkIf cfg.cue.enable {
      # `cue lsp` is built in
      home.packages = with pkgs; [
        cue
        timoni
      ];
    })

    (lib.mkIf cfg.kcl.enable {
      home.packages = with pkgs; [
        kcl
        kcl-language-server
      ];
    })

    (lib.mkIf cfg.lua.enable {
      home.packages = with pkgs; [
        lua-language-server
        stylua
      ];
    })
  ];
}
