# Shared home-manager modules. Each one is switched on from home/<user>.nix (the
# desktop shell follows my.desktop.hyprland.shell on its own).
{
  imports = [
    ./shell/zsh.nix
    ./shell/cli.nix
    ./terminal/ghostty.nix
    ./dev/git.nix
    ./dev/editors.nix
    ./dev/languages.nix
    ./desktop/hyprland
    ./desktop/caelestia.nix
    ./desktop/noctalia.nix
    ./desktop/extras.nix
  ];
}
