# tlyng/system

Plain NixOS flake (nixpkgs `nixos-26.11`, home-manager as a NixOS module, disko, stylix). No flake-parts/snowfall. User-facing docs: `README.md`; open work: `TODO.md`.

## Structure

- `lib/default.nix` `mkHost`: every module in `modules/nixos` + `hosts/<name>`; `specialArgs = { inputs, hostname }`.
- `modules/nixos/default.nix` and `modules/home/default.nix` import every module unconditionally; behavior is switched on with `my.*.enable` options in hosts, profiles (`modules/nixos/profiles/*`), or `home/<user>.nix`.
- New module: create the file, add it to the matching `default.nix` imports, expose options under `my.*`, gate `config` with `lib.mkIf cfg.enable`. Reuse an existing option before adding one.
- Home-manager modules read system options through `osConfig`.
- `my.repoPath` (`core/meta.nix`): editable configs (nvim) are `mkOutOfStoreSymlink`ed from the checkout; `my.isVM` is true in `build-vm`.

## Hosts

| Host | Role | Notes |
|---|---|---|
| ripper | headless server | Threadripper, GTX 1080 Ti (legacy driver, `open = false`). k3s **server**, build server + Harmonia binary cache, Cilium, Envoy Gateway (10.0.1.240), Forgejo, Forgejo runner (Kata), zot, Longhorn. No LUKS. |
| shredder | desktop | RTX 4090, Odyssey G9 5120x1440, noctalia shell. k3s **agent**, build client of ripper. `vm.nix` = `scripts/run-vm` variant (virtio-gpu, no NVIDIA). |
| xps | Andrea's laptop | XPS 15 9500, Intel + GTX 1650 Ti PRIME offload, caelestia shell, user `andrea`. Not in the cluster. Deployed from shredder as root. |

Host SSH is on port 2222 (22 belongs to Forgejo git SSH through the gateway). ripper's LAN IP is 10.0.1.14.

## Kubernetes modules (`modules/nixos/k8s`)

Declarative via k3s `manifests`/`charts`: Helm charts are pinned by version + hash. The server-vs-agent split is derived from `services.k3s.role`; agents get only the node-local parts. Cluster changes reach the cluster on the next switch of ripper, never via `kubectl` from the agent.

`sandbox-omp "<task>"` (on shredder, `k8s/agent-sandbox/`) runs a separate omp in a throwaway `kata-clh` VM on a copy of the worktree and returns its answer plus a patch; use it for untrusted or risky work. It never applies the patch.

## Conventions

- Commit subjects: `<area>: <what changed, plain words>` (e.g. `nvidia: …`, `xps: …`, `hyprland: …`), lowercase area, no trailing period.
- Comments explain *why* (hardware quirks, upstream bugs), not what the option does.
- Nix files are formatted with `nix fmt` (nixfmt); run it on the files you change.
- Hyprland config is Lua (`modules/home/desktop/hyprland/*.lua`, Hyprland 0.57).
