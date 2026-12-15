# AI coding agents, IDEs and a local LLM stack.
#
# CLIs come from numtide/llm-agents.nix: updated daily and served from
# cache.numtide.com. nixpkgs stable trails these by a release or two.
{
  config,
  options,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.dev.ai;
  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

  # Electron picks its password store from XDG_CURRENT_DESKTOP and doesn't know
  # Hyprland, so it falls back to none: no saved logins ("safeStorage not available").
  # Point it at the gnome keyring.
  withKeyring =
    pkg:
    pkgs.symlinkJoin {
      inherit (pkg) name meta;
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        for b in $out/bin/*; do
          wrapProgram "$b" --add-flags --password-store=gnome-libsecret
        done
      '';
    };
in
{
  options.my.dev.ai = {
    enable = lib.mkEnableOption "AI coding agents (claude-code, codex, omp, gemini, opencode) and herdr";

    extraAgents.enable = lib.mkEnableOption "more agent CLIs to try (amp, crush, goose, qwen, cursor-agent, copilot)";

    ides.enable = lib.mkEnableOption "agentic IDEs (antigravity, cursor, zed) and the Claude, Codex and Antigravity desktop apps";

    local = {
      enable = lib.mkEnableOption "a local LLM stack: ollama (CUDA) + open-webui";
      models = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "qwen3-coder:30b"
          "gpt-oss:20b"
        ];
        description = "Ollama models to pull on startup.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      nix.settings = {
        extra-substituters = [ "https://cache.numtide.com" ];
        extra-trusted-public-keys = [
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
        ];
      };

      environment.systemPackages =
        (with agents; [
          herdr # tmux-like multiplexer that tracks agent state (working/idle/blocked)
          herdr-app # desktop app for the same thing; bundles the herdr-core runtime
          claude-code
          codex
          omp # oh-my-pi: LSP + DAP aware agent, any model
          gemini-cli
          opencode
          ccusage # token/cost usage for claude-code and codex
          claude-code-router # route claude-code to other providers/local models
          agent-browser # headless browser CLI agents can drive
          openspec # spec-driven development: specs and change proposals agents implement
        ])
        ++ (with pkgs; [
          # Runtimes MCP servers and agent plugins expect (npx, bunx, uvx)
          # Agents' toolbox
          ast-grep # structural code search and rewrite (sg)
          mergiraf # syntax-aware merges, git's merge driver (modules/home/dev/git.nix)
          mitmproxy # see what agents and MCP servers send
          nodejs
          bun
          uv
          python3
        ]);
    })

    (lib.mkIf cfg.extraAgents.enable {
      environment.systemPackages = with agents; [
        amp
        crush
        goose-cli
        qwen-code
        cursor-agent
        copilot-cli
      ];
    })

    (lib.mkIf cfg.ides.enable {
      environment.systemPackages =
        (with pkgs; [
          antigravity-ide
          code-cursor
          zed-editor
        ])
        ++ (with agents; [
          (withKeyring claude-desktop) # Claude app (chat, Cowork, Claude Code)
          chatgpt # OpenAI's desktop app: ChatGPT and Codex
          antigravity-hub # Antigravity's agent manager (the IDE is antigravity-ide)
        ]);
    })

    (lib.mkIf cfg.local.enable {
      # The 4090 has 24GB VRAM: enough for ~30B coding models at Q4
      services.ollama = {
        enable = true;
        package = pkgs.ollama-cuda;
        loadModels = cfg.local.models;
      };

      services.open-webui = {
        enable = true;
        port = 8090;
        # Setting this replaces the module default, which holds the telemetry opt-outs
        environment = options.services.open-webui.environment.default // {
          OLLAMA_API_BASE_URL = "http://127.0.0.1:11434";
          WEBUI_AUTH = "False";
        };
      };

      # CUDA builds aren't on cache.nixos.org (unfree)
      nix.settings = {
        extra-substituters = [ "https://cache.nixos-cuda.org" ];
        extra-trusted-public-keys = [
          "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
        ];
      };
    })
  ];
}
