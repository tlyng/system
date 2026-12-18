{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.dev.tools;
  sculta = pkgs.callPackage ../../../pkgs/sculta { };
in
{
  options.my.dev.tools = {
    enable = lib.mkEnableOption "development tooling";
    kubernetes = lib.mkEnableOption "kubernetes tooling" // {
      default = true;
    };
    # GUI and app SDKs: only where there's a screen (on with the desktop profile)
    appDev = lib.mkEnableOption "Godot, Flutter, Sculta and graphics debugging" // {
      default = config.my.profiles.desktop.enable;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      with pkgs;
      [
        gnumake
        gcc
        just
        gh
        forgejo-cli # `fj`: repos, PRs, issues and orgs on git.tlyng.no
        jq
        yq-go
        httpie
        curl
        wget
        unzip
        dig
      ]
      ++ lib.optionals cfg.kubernetes [
        kubectl
        kubecolor
        kubectx
        kubernetes-helm
        kustomize
        kind
        skaffold
        fluxcd
        kyverno
        k9s
      ]
      ++ lib.optionals cfg.appDev [
        godot # game engine/editor (GDScript); godot-mono for C#
        flutter # Flutter + Dart; Linux desktop and web targets (Android needs an SDK)
        renderdoc # GPU frame capture and inspection
        tracy # frame profiler (C/C++/Zig/Odin clients)
        sculta # headless 3D modeling for agents: `sculta` CLI, `sculta-mcp`
      ];

    # Godot finds export templates only in ~/.local/share/godot/export_templates/<version>,
    # never in the system profile, so link them there for every user. `recursive` keeps the
    # directories writable for templates the editor downloads itself; the passthru ties the
    # template version to the editor's.
    home-manager.sharedModules = lib.optionals cfg.appDev [
      {
        xdg.dataFile."godot/export_templates" = {
          source = "${pkgs.godot.export-templates-bin}/share/godot/export_templates";
          recursive = true;
        };
        # Claude learns Sculta-Pipe from the release's own skill
        home.file.".claude/skills/sculta/SKILL.md".source = "${sculta}/share/sculta/SKILL.md";
      }
    ];
  };
}
