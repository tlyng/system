# Andrea: Plymouth boot theme (Dell XPS 15 9500, 16:10)

A pink building-block boot splash with a built-in LUKS password prompt.

- The heart is built from blocks that drop in one by one, bottom row first, and then it beats.
- The cubes float and the sparkles twinkle.
- "andrea" rises in once the heart is complete.
- When the disk asks for its passphrase, the name fades out and the unlock box fades in, with one dot per typed character.

The design space is 1920×1200. Every image except the background is drawn at 2× and scaled once at start-up, so the theme stays sharp on both the 1920×1200 and the 3840×2400 XPS 15 9500 panels.

## Install

Put this folder in your flake, for example at `pkgs/plymouth-andrea/`. Then add this to her host:

```nix
{ pkgs, ... }:
{
  boot.plymouth = {
    enable = true;
    theme = "andrea";
    themePackages = [ (pkgs.callPackage ../pkgs/plymouth-andrea { }) ];
  };

  # Show the splash early (the initrd is systemd-based, which keeps the LUKS prompt inside Plymouth)
  boot.initrd.kernelModules = [ "i915" ];   # the XPS's internal panel is driven by the Intel GPU
  boot.initrd.verbose = false;
  boot.consoleLogLevel = 3;
  boot.kernelParams = [ "quiet" "splash" "udev.log_level=3" "systemd.show_status=auto" ];

  # systemd-boot: no menu unless Space is held during boot
  boot.loader.timeout = 0;
}
```

## Test without rebooting

On a text console (Ctrl+Alt+F3):

```bash
sudo plymouthd --debug --tty=/dev/tty3
sudo plymouth show-splash; sleep 10
sudo plymouth ask-for-password --prompt "Unlock"   # check the LUKS screen
sudo plymouth quit
```

If something is wrong, `/var/log/plymouth-debug.log` names the script line that failed.

## Files

| File | What it is |
|---|---|
| `andrea.plymouth` | Theme metadata. The package fills in the store path. |
| `andrea.script` | Animation and password logic (Plymouth script). |
| `background.png` | Sky, glow and clouds (1920×1200, stretched to the screen). |
| `block.png`, `block-shadow.png` | One heart block and its shadow. |
| `heart-0…3.png` | The finished heart at four sizes, for the heartbeat. |
| `cube.png`, `spark.png` | Floating cube and sparkle. |
| `wordmark.png` | "andrea" with "build · play · create". |
| `label.png`, `box.png`, `hint.png`, `bullet.png` | The LUKS unlock prompt. |

The Fredoka typeface (SIL Open Font License) is used only inside the images. No font is installed.
