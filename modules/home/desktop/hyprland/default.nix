{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  cfg = config.my.hyprland;

  toLua = lib.generators.toLua { };

  # Wider than 21:9 (e.g. the G9's 32:9): centered-master layout presets
  isUltrawide =
    m:
    let
      res = lib.splitString "x" (lib.head (lib.splitString "@" m.mode));
    in
    m.mode != "preferred"
    && lib.length res == 2
    && lib.toInt (lib.elemAt res 0) * 10 >= lib.toInt (lib.elemAt res 1) * 23;

  # Generated from host config; the hand-written .lua files `require("vars")`
  vars = ''
    return ${
      toLua {
        terminal = "ghostty";
        browser = "google-chrome-stable"; # default browser (desktop apps)
        fileManager = "nautilus";
        launcher = "walker";
        shell = osConfig.my.desktop.hyprland.shell; # caelestia | noctalia | classic (binds.lua)
        ultrawide = lib.any isUltrawide osConfig.my.monitors; # layouts.lua, settings.lua
        lightEffects = osConfig.my.desktop.hyprland.lightEffects; # settings.lua
        kbLayout = osConfig.my.locale.kbLayout;
        kbOptions = osConfig.my.locale.kbOptions;
        monitors = map (m: m // { scale = toString m.scale; }) osConfig.my.monitors;
      }
    }
  '';
in
{
  options.my.hyprland.enable = lib.mkEnableOption "Hyprland user config";

  config = lib.mkIf cfg.enable {
    wayland.windowManager.hyprland = {
      enable = true;
      # The NixOS module installs Hyprland and the portal
      package = null;
      portalPackage = null;
      configType = "lua";
      systemd.variables = [ "--all" ];

      extraLuaFiles = {
        vars = {
          content = vars;
          autoLoad = false;
        };
        # Loaded in name order
        "10-monitors" = ./monitors.lua;
        "20-settings" = ./settings.lua;
        "30-layouts" = ./layouts.lua;
        "40-binds" = ./binds.lua;
        "50-rules" = ./rules.lua;
        "60-autostart" = ./autostart.lua;
      };
    };

    # Active window: accent gradient (blue -> purple of the current scheme) instead of
    # stylix' flat border. Stylix' settings load after the Lua files, so override here.
    wayland.windowManager.hyprland.settings = lib.mkIf osConfig.stylix.enable (
      let
        c = config.lib.stylix.colors;
        # Lua config: gradients are tables, not "rgba() rgba() 45deg" strings
        gradient = lib.mkForce {
          colors = [
            "rgba(${c.base0D}ff)"
            "rgba(${c.base0E}ff)"
          ];
          angle = 45;
        };
      in
      {
        # Lua mode: every top-level key becomes an hl.<key>() call; options go
        # under `config` (-> hl.config), where stylix puts its colours too
        config = {
          general."col.active_border" = gradient;
          general."col.inactive_border" = lib.mkForce "rgba(${c.base02}cc)";
          group."col.border_active" = gradient;
        };
      }
    );

    home.packages = with pkgs; [
      hyprpicker
      hyprsunset
      hyprpolkitagent
      grim
      slurp
      satty
      wl-clipboard
      wf-recorder
    ];
  };
}
