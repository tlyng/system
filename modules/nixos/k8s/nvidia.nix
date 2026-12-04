# NVIDIA GPUs in Kubernetes (nvidia.com/gpu), the NixOS way: the host already has
# the driver (my.hardware.nvidia), so instead of NVIDIA's GPU Operator (which
# installs driver + toolkit into the host) this sets up
#   - hardware.nvidia-container-toolkit: CDI spec in /run/cdi, regenerated with the driver
#   - nvidia-container-runtime in CDI mode on k3s' PATH: k3s registers it as the
#     `nvidia` runtime (RuntimeClass `nvidia` ships with k3s)
#   - the NVIDIA device plugin (chart on the server), which advertises the GPUs
#
# A GPU pod:
#   spec:
#     runtimeClassName: nvidia
#     containers:
#       - resources:
#           limits:
#             nvidia.com/gpu: 1
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.k8s.nvidia;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  toolkit = config.hardware.nvidia-container-toolkit.package;
  tools = lib.getOutput "tools" toolkit;
in
{
  options.my.k8s.nvidia = {
    enable = lib.mkEnableOption "this node's NVIDIA GPU in Kubernetes";
    devicePlugin = lib.mkOption {
      type = lib.types.bool;
      # Off on a server without a GPU of its own; a CPU-only server that should still
      # serve the plugin to GPU agents sets this explicitly.
      default = cfg.enable && isServer;
      defaultText = lib.literalExpression "config.my.k8s.nvidia.enable && role == server";
      description = "Deploy the NVIDIA device plugin chart (once, from the server).";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      # CDI spec with the devices, driver libraries and nvidia-smi; named by UUID so
      # the runtime can map the device plugin's NVIDIA_VISIBLE_DEVICES=<uuid> to it
      hardware.nvidia-container-toolkit = {
        enable = true;
        device-name-strategy = "uuid";
      };

      # CDI mode: inject exactly what the spec lists (the legacy hook mode expects
      # an FHS driver layout). Same settings nixpkgs uses for Docker.
      environment.etc."nvidia-container-runtime/config.toml".text = ''
        disable-require = true
        supported-driver-capabilities = "compat32,compute,display,graphics,ngx,utility,video"
        [nvidia-container-cli]
        environment = []
        ldconfig = "@${lib.getExe' pkgs.glibc "ldconfig"}"
        load-kmods = true
        no-cgroups = false
        path = "${lib.getExe' pkgs.libnvidia-container "nvidia-container-cli"}"
        [nvidia-container-runtime]
        mode = "cdi"
        runtimes = ["runc"]
        [nvidia-container-runtime-hook]
        path = "${tools}/bin/nvidia-container-runtime-hook"
        skip-mode-detection = false
        [nvidia-ctk]
        path = "${lib.getExe' toolkit "nvidia-ctk"}"
      '';

      systemd.services.k3s = {
        # k3s looks up nvidia-container-runtime(.cdi) on its PATH and adds them
        # to containerd as the `nvidia` / `nvidia-cdi` runtimes
        path = [ tools ];
        # The runtime reads the CDI spec; have it before pods start
        wants = [ "nvidia-container-toolkit-cdi-generator.service" ];
        after = [ "nvidia-container-toolkit-cdi-generator.service" ];
      };

      # The device plugin schedules onto nodes with this label (without node-feature-discovery).
      # kubelet only applies --node-label at registration; already-registered
      # nodes need it once by hand: kubectl label node <node> nvidia.com/gpu.present=true
      services.k3s.extraFlags = [ "--node-label=nvidia.com/gpu.present=true" ];
    })

    (lib.mkIf (cfg.devicePlugin && isServer) {
      services.k3s.autoDeployCharts.nvidia-device-plugin = {
        name = "nvidia-device-plugin";
        repo = "https://nvidia.github.io/k8s-device-plugin";
        version = "0.20.2";
        hash = "sha256-VdRkTu4eO6zJ7HXOf6cDK2wjzDimur/cnwnRde/JhSY=";
        targetNamespace = "nvidia-device-plugin";
        createNamespace = true;
        values = {
          # The plugin itself needs NVML: run it through the nvidia runtime, which
          # injects the driver libraries (NVIDIA_VISIBLE_DEVICES=all in the chart)
          runtimeClassName = "nvidia";
          deviceListStrategy = "envvar";
          deviceIDStrategy = "uuid";
        };
      };
    })
  ];
}
