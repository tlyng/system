# Shared home-manager modules. Each one is switched on from home/<user>.nix.
{
  imports = [
    ./shell/zsh.nix
    ./shell/cli.nix
    ./terminal/ghostty.nix
    ./dev/git.nix
    ./dev/editors.nix
    ./dev/languages.nix
    ./desktop/hyprland
    ./desktop/waybar.nix
    ./desktop/walker.nix
    ./desktop/notifications.nix
    ./desktop/lock.nix
    ./desktop/caelestia.nix
    ./desktop/noctalia.nix
    ./desktop/extras.nix
  ];
}
