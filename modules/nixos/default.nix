# Every module is imported; hosts switch features on with `my.*.enable`.
{
  imports = [
    ./core/boot.nix
    ./core/nix.nix
    ./core/build-server.nix
    ./core/locale.nix
    ./core/fonts.nix
    ./core/networking.nix
    ./core/user.nix
    ./core/home-manager.nix
    ./core/meta.nix

    ./hardware/nvidia.nix
    ./hardware/audio.nix
    ./hardware/bluetooth.nix
    ./hardware/zsa.nix
    ./hardware/headset.nix
    ./hardware/yubikey.nix

    ./desktop/hyprland.nix
    ./desktop/sddm.nix
    ./desktop/theme.nix
    ./desktop/apps.nix

    ./dev/virtualisation.nix
    ./dev/flox.nix
    ./dev/tools.nix
    ./dev/ai.nix
    ./dev/rex.nix

    ./k8s/k3s.nix
    ./k8s/cilium.nix
    ./k8s/gateway.nix
    ./k8s/forgejo.nix
    ./k8s/forgejo-runner.nix
    ./k8s/forgejo-provision.nix
    ./k8s/zot.nix
    ./k8s/nvidia.nix
    ./k8s/kata.nix
    ./k8s/longhorn.nix
    ./k8s/agent-sandbox

    ./profiles/common.nix
    ./profiles/desktop.nix
    ./profiles/development.nix
    ./profiles/media.nix
    ./profiles/games.nix
    ./profiles/education.nix
    ./profiles/server.nix
  ];
}
