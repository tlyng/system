{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  cfg = config.my.waybar;
  # Nerd Font glyph from its code point, e.g. (i "f313")
  i = code: builtins.fromJSON "\"\\u${code}\"";

  # Headset battery. Prefers Linux Arctis Manager's D-Bus status (it owns the
  # headset's control interface while running), else headsetcontrol.
  # Prints nothing (module hidden) when the headset is off or absent.
  headsetBattery = pkgs.writeShellScript "waybar-headset" ''
    jq=${lib.getExe pkgs.jq}
    lam=$(${pkgs.systemd}/bin/busctl --user --json=short call \
      name.giacomofurlan.ArctisManager.Next \
      /name/giacomofurlan/ArctisManager/Next/Status \
      name.giacomofurlan.ArctisManager.Next.Status GetStatus 2>/dev/null)
    if [ -n "$lam" ]; then
      echo "$lam" | $jq -c '
        .data[0] | fromjson
        | [.. | objects] as $o
        | def v(k): ($o | map(select(has(k)) | .[k].value) | first);
        select(v("headset_battery_charge") != null and v("headset_power_status") != "offline")
        | v("headset_battery_charge") as $b
        | {
            text: "\($b)%",
            tooltip: ([
              "Headset: \($b)%",
              (v("charge_slot_battery_charge") | select(. != null) | "Spare battery: \(.)%"),
              (v("chat_mix") | select(. != null) | "Chat mix: \(.)"),
              (v("media_mix") | select(. != null) | "Media mix: \(.)")
            ] | join("\n")),
            class: (if $b <= 15 then "low" else "ok" end)
          }'
      exit 0
    fi
    ${lib.getExe pkgs.headsetcontrol} -b -o json 2>/dev/null | $jq -c '
      .devices[0] // empty
      | select(.battery.status == "BATTERY_AVAILABLE" or .battery.status == "BATTERY_CHARGING")
      | {
          text: "\(.battery.level)%",
          tooltip: "\(.product): \(.battery.level)% (\(.battery.status | ascii_downcase | sub("battery_"; "")))",
          class: (if .battery.level <= 15 then "low" else "ok" end)
        }'
  '';
  headset = osConfig.my.hardware.headset.enable;
in
{
  options.my.waybar.enable = lib.mkEnableOption "waybar";

  config = lib.mkIf cfg.enable {
    programs.waybar = {
      enable = true;
      systemd.enable = true;
      settings.main = {
        layer = "top";
        position = "top";
        height = 30;
        margin-top = 6;
        margin-left = 12;
        margin-right = 12;
        spacing = 4;

        modules-left = [
          "custom/launcher"
          "hyprland/workspaces"
          "hyprland/window"
        ];
        modules-center = [ "clock" ];
        modules-right = [
          "tray"
          "mpris"
          "hyprland/language"
          "cpu"
          "memory"
          "temperature"
          "network"
          "bluetooth"
          "pulseaudio"
        ]
        ++ lib.optional headset "custom/headset"
        ++ [
          "custom/notifications"
          "custom/power"
        ];

        "custom/launcher" = {
          format = i "f313";
          on-click = "walker";
          tooltip = false;
        };

        "hyprland/workspaces" = {
          format = "{icon}";
          on-click = "activate";
          format-icons = {
            default = i "f10c";
            active = i "f111";
            empty = i "f10c";
          };
          persistent-workspaces."*" = 5;
        };

        "hyprland/window" = {
          max-length = 60;
          separate-outputs = true;
        };

        "hyprland/language" = {
          format = "{short}";
        };

        clock = {
          format = "{:%a %d. %b  %H:%M}";
          tooltip-format = "<tt>{calendar}</tt>";
          calendar.mode = "month";
        };

        cpu = {
          format = "${i "f2db"}  {usage}%";
          on-click = "ghostty -e btop";
        };
        memory.format = "${i "f1c0"}  {percentage}%";
        temperature = {
          format = "${i "f2c9"} {temperatureC}°";
          critical-threshold = 85;
        };

        network = {
          format-wifi = "${i "f1eb"}  {essid}";
          format-ethernet = "󰈀";
          format-disconnected = "󰖪";
          tooltip-format = "{ifname} {ipaddr}";
          on-click = "ghostty -e nmtui";
        };

        bluetooth = {
          format = i "f293";
          format-connected = "${i "f293"} {num_connections}";
          on-click = "ghostty -e bluetui";
        };

        pulseaudio = {
          format = "{icon} {volume}%";
          format-muted = "${i "f026"} off";
          format-icons.default = [
            (i "f026")
            (i "f027")
            (i "f028")
          ];
          on-click = "pavucontrol";
          scroll-step = 5;
        };

        "custom/headset" = {
          exec = headsetBattery;
          return-type = "json";
          interval = 60;
          format = "${i "f025"} {}";
          on-click =
            if osConfig.my.hardware.headset.arctis.enable then
              "lam-gui --no-enforce-systemd"
            else
              "pavucontrol";
          on-click-right = "pavucontrol";
        };

        mpris = {
          format = "{player_icon} {title}";
          max-length = 40;
          player-icons.default = i "f001";
        };

        tray = {
          icon-size = 16;
          spacing = 8;
        };

        "custom/notifications" = {
          exec = "makoctl mode | grep -q do-not-disturb && echo '${i "f1f6"}' || echo '${i "f0f3"}'";
          interval = 2;
          on-click = "makoctl mode -t do-not-disturb";
          on-click-right = "makoctl dismiss --all";
          tooltip = false;
        };

        "custom/power" = {
          format = i "f011";
          on-click = "walker --provider menus:power || wlogout";
          tooltip = false;
        };
      };

      style = lib.mkAfter ''
        window#waybar {
          border-radius: 12px;
        }
        #workspaces button {
          padding: 0 6px;
        }
        #custom-launcher {
          padding: 0 12px 0 10px;
          font-size: 16px;
        }
        #custom-headset.low {
          color: @base0F; /* red in tokyo-night (its base08 is a pale foreground) */
        }
        #custom-power {
          padding: 0 12px 0 8px;
        }
        #cpu, #memory, #temperature, #network, #bluetooth, #pulseaudio,
        #language, #mpris, #tray, #custom-notifications, #custom-headset {
          padding: 0 8px;
        }
      '';
    };
  };
}
