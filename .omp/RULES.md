# Hard rules (this repo)

- NEVER deploy or activate: no `nh os switch|boot|test`, `nixos-rebuild switch|boot|test`, `switch-to-configuration`, `--target-host`, `disko`/`disko-install`. Building or evaluating is fine; the user switches.
- NEVER mutate the live cluster: no `kubectl apply|create|delete|edit|patch|scale|rollout`, `helm install|upgrade|uninstall`. Read-only `kubectl get|describe|logs` only when asked. Exception: `sandbox-omp` (and `kubectl` with `KUBECONFIG=~/.kube/agent-sandbox.yaml`), which can only touch the `agent-sandbox` namespace.
- NEVER write secrets, tokens, passwords, or private keys into Nix files: everything under `/nix/store` is world-readable and ripper serves its store on the LAN. Secrets are created by hand on the host (`tokenFile`, k8s Secrets).
- Verification for any `.nix` change: `nix flake check --no-build`, plus for changes reachable from shredder:
  `nix eval .#nixosConfigurations.shredder.config.virtualisation.vmVariant.system.build.toplevel.drvPath`
- New files are invisible to the flake until `git add`ed (untracked files are excluded from git flakes); stage new files before evaluating.
