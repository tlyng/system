# Kata Containers with Cloud Hypervisor: RuntimeClass `kata-clh` runs each pod in its
# own lightweight VM (own kernel), for workloads that deserve a real isolation
# boundary (untrusted code, privileged CI jobs). Opt-in per pod:
#   spec:
#     runtimeClassName: kata-clh
#
# Not for GPU pods (that would need VFIO passthrough). Each pod costs a VM: ~1 s
# start, ~150 MB extra RAM (declared as RuntimeClass overhead for the scheduler).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.k8s.kata;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
  kata = pkgs.kata-runtime;
  configDir = "/etc/kata-containers";

  # nixpkgs' clh config points at binaries that aren't in the package; use the real
  # cloud-hypervisor and allow the virtiofsd it already selects
  clhConfig = pkgs.runCommand "kata-configuration-clh.toml" { } ''
    sed \
      -e 's!^path = .*!path = "${lib.getExe pkgs.cloud-hypervisor}"!' \
      -e 's!^valid_hypervisor_paths = .*!valid_hypervisor_paths = ["${lib.getExe pkgs.cloud-hypervisor}"]!' \
      -e 's!^valid_virtio_fs_daemon_paths=.*!valid_virtio_fs_daemon_paths=["${pkgs.virtiofsd}/bin/virtiofsd"]!' \
      ${kata}/share/defaults/kata-containers/configuration-clh.toml > $out
    # every store path the config uses (comments aside) must exist
    for p in $(grep -v '^[[:space:]]*#' $out | grep -oE '/nix/store/[^"]+' | sort -u); do
      [ -e "$p" ] || { echo "missing in kata config: $p" >&2; exit 1; }
    done
  '';
in
{
  options.my.k8s.kata.enable =
    lib.mkEnableOption "Kata Containers (Cloud Hypervisor) runtime for k3s";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = config.services.k3s.containerdConfigTemplateV3 != null;
          message = "my.k8s.kata sets the k3s containerd v3 template";
        }
      ];

      environment.etc."kata-containers/configuration-clh.toml".source = clhConfig;
      environment.systemPackages = [ kata ]; # kata-runtime check / env for debugging

      boot.kernelModules = [
        "kvm"
        "vhost_vsock"
        "vhost_net"
        "tun"
      ];

      # Base config from k3s plus the kata-clh runtime. "Privileged" pods get
      # privileges inside their VM, not the host's devices.
      services.k3s.containerdConfigTemplateV3 = ''
        {{ template "base" . }}

        [plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.'kata-clh']
          runtime_type = "io.containerd.kata.v2"
          runtime_path = "${kata}/bin/containerd-shim-kata-v2"
          privileged_without_host_devices = true
          pod_annotations = ["io.katacontainers.*"]

        [plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.'kata-clh'.options]
          ConfigPath = "${configDir}/configuration-clh.toml"
      '';

      # kubelet only applies --node-label at registration; label existing nodes by hand:
      #   kubectl label node <node> katacontainers.io/kata-runtime=true
      services.k3s.extraFlags = [ "--node-label=katacontainers.io/kata-runtime=true" ];
    })

    (lib.mkIf (cfg.enable && isServer) {
      services.k3s.manifests.kata-runtimeclass.content = {
        apiVersion = "node.k8s.io/v1";
        kind = "RuntimeClass";
        metadata.name = "kata-clh";
        handler = "kata-clh";
        # What the VM itself costs, on top of the pod's requests
        overhead.podFixed = {
          memory = "160Mi";
          cpu = "250m";
        };
        scheduling.nodeSelector."katacontainers.io/kata-runtime" = "true";
      };
    })
  ];
}
