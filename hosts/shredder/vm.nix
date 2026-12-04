# Overrides that only apply to `nixos-rebuild build-vm`.
# The VM gets virtio-gpu with virgl instead of the RTX 4090.
{ lib, ... }:
{
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 8192;
      cores = 8;
      diskSize = 20480;
      # The display backend is picked by scripts/run-vm (VM_DISPLAY)
      qemu.options = [ "-device virtio-vga-gl" ];
    };

    my.hardware.nvidia.enable = lib.mkForce false;
    hardware.graphics.enable = true;

    # A desktop test VM: it must not join ripper's cluster or offload builds to ripper
    my.k8s = {
      k3s.enable = lib.mkForce false;
      nvidia.enable = lib.mkForce false;
      kata.enable = lib.mkForce false;
      cilium.enable = lib.mkForce false;
      longhorn.enable = lib.mkForce false;
      agentSandbox.enable = lib.mkForce false;
    };
    my.buildClient.enable = lib.mkForce false;

    # Hyprland reads this to use a software cursor and the VM's resolution
    environment.sessionVariables.MY_VM = "1";
    my.isVM = true;

    users.users.torkel.initialPassword = lib.mkForce "test";
    services.openssh.enable = lib.mkForce false;
  };
}
