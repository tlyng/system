# system

Plain NixOS flake for my machines. No snowfall or flake-parts, just `nixosSystem`, modules with `my.*.enable` switches, and home-manager as a NixOS module.

## Layout

```
flake.nix                  inputs + nixosConfigurations
lib/default.nix            mkHost: shared modules + hosts/<name>
hosts/shredder/            default.nix (what's on), hardware.nix, disko.nix, vm.nix
modules/nixos/             system modules (options under `my.*`)
  core/                    boot, nix, locale, fonts, networking, user, home-manager
  hardware/                nvidia, audio, bluetooth
  desktop/                 hyprland, greetd, theme (stylix), apps
  dev/                     tools, flox, podman/libvirt
  profiles/                common, desktop, development, media (bundles of the above)
modules/home/              home-manager modules (options under `my.*`)
  shell/                   zsh, starship, fzf (+fzf-git), atuin, zoxide, direnv, cli tools
  terminal/                ghostty, kitty
  dev/                     git + difftastic, lazygit, gh, neovim
  desktop/hyprland/        Hyprland 0.57 Lua config (*.lua) + module
  desktop/                 caelestia or noctalia shell, or waybar, walker, mako/swayosd, hyprlock/hypridle, awww, ...
home/torkel.nix            my user: which home modules are on
assets/                    wallpaper (stylix derives the palette from the scheme, not the image)
```

Adding a module: create the file, add it to `modules/nixos/default.nix` (or `modules/home/default.nix`), then turn it on in a host or profile.

## Try it in a VM

```sh
scripts/run-vm            # builds and boots shredder in a QEMU window
```

Log in as `torkel` / `test`. The VM swaps the NVIDIA driver for virtio-gpu/virgl
(`hosts/shredder/vm.nix`) and sets `MY_VM=1`, so Hyprland uses a software cursor and
the window's resolution, and kitty stands in for ghostty (ghostty needs GL 4.3, which virgl lacks).

- On Ubuntu and other non-NixOS hosts, the script runs the VM with the distro's QEMU
  (`apt install qemu-system-x86`), because the nix-built QEMU can't load the host GPU drivers.
- The disk lives in `~/.local/state/nixos-vm/shredder.qcow2`. Delete it to start fresh.
- `VM_DISPLAY=egl-headless scripts/run-vm` runs the VM without a window.

## Install on shredder

Disks: **nvme1n1** (`…7416`) gets the OS (LUKS + btrfs), **nvme2n1** (`…78B1`) gets Longhorn
(ext4 at `/var/lib/longhorn`). Both are wiped. nvme0n1 (Windows) and nvme3n1 (old Ubuntu) are
left alone.

```sh
# 1. LUKS passphrase, read only while formatting
read -rsp 'LUKS passphrase: ' P && (umask 077; printf %s "$P" > /tmp/secret.key) && unset P; echo

# 2. Partition both disks, install, write the EFI boot entry
sudo nix --extra-experimental-features 'nix-command flakes' \
  run 'github:nix-community/disko/latest#disko-install' -- \
  --flake ~/src/github.com/tlyng/system#shredder \
  --disk main /dev/disk/by-id/nvme-KINGSTON_SFYRD2000G_50026B7686927416 \
  --disk longhorn /dev/disk/by-id/nvme-KINGSTON_SFYRD2000G_50026B76869178B1 \
  --write-efi-boot-entries

rm /tmp/secret.key

# 3. Before rebooting: the ESP must be clean and have boot entries
sudo cryptsetup open /dev/disk/by-partlabel/disk-main-luks cryptroot   # only if not already open
sudo fsck.fat -n /dev/disk/by-partlabel/disk-main-ESP
sudo mount /dev/disk/by-partlabel/disk-main-ESP /mnt && ls /mnt/loader/entries && sudo umount /mnt
```

Reboot, choose "Linux Boot Manager" in the firmware boot menu, unlock LUKS, and log in as
`torkel` with password `changeme`. Change it right away with `passwd`.

Then clone the repo (`gh auth login && gh repo clone tlyng/system ~/src/github.com/tlyng/system`)
so `~/.config/nvim` resolves, and join the cluster:

```sh
# k3s agent waits for this file; copy the join token from ripper
ssh root@ripper cat /var/lib/rancher/k3s/server/node-token \
  | sudo install -D -m 600 /dev/stdin /var/lib/rancher/k3s/token
sudo systemctl start k3s
```

ripper's Longhorn runs with `replicaCount = 2`, so new volumes get a copy on each machine.

The cluster network is Cilium (`modules/nixos/k8s/cilium.nix`): no flannel, kube-proxy, servicelb
or Traefik. LoadBalancer services get an IP from 10.0.1.240-250, announced on the LAN by ARP.
Hubble UI: `kubectl -n kube-system port-forward svc/hubble-ui 12000:80`.

Public ingress (`modules/nixos/k8s/gateway.nix`): Envoy Gateway's `public` Gateway on 10.0.1.240
(only ripper answers for it; the router forwards 80/443 there). `*.tlyng.no` is an A record at
one.com with the home IP, updated by hand. Not a CNAME to tplinkdns.com: its nameservers reject CAA
queries, so Let's Encrypt refuses to issue. Add a hostname to `my.k8s.gateway.hosts` on ripper to get an HTTPS listener with
a Let's Encrypt certificate (HTTP-01, so one per name), then point an HTTPRoute at that listener
(without `sectionName` it also binds to port 80 and serves there instead of redirecting):

```yaml
parentRefs: [{ name: public, namespace: envoy-gateway-system, sectionName: https-foo-tlyng-no }]
hostnames: [foo.tlyng.no]
```

Forgejo (`modules/nixos/k8s/forgejo.nix`) does this itself: https://git.tlyng.no, git SSH on port 22
(router forwards 22 to the gateway too). First login as `torkel` with the generated password, which
must be changed:
`kubectl -n forgejo get secret forgejo-admin -o jsonpath='{.data.password}' | base64 -d`

Sandboxed pods (`modules/nixos/k8s/kata.nix`): `runtimeClassName: kata-clh` runs a pod in its own
Kata Containers VM (Cloud Hypervisor, own kernel); "privileged" then only means privileged inside
the VM. Costs ~1 s start and ~150 MB RAM per pod (RuntimeClass overhead); not for GPU pods.

Forgejo Actions run on `modules/nixos/k8s/forgejo-runner.nix`: one runner pod on ripper with a
privileged Docker-in-Docker sidecar, inside a Kata VM (`kata-clh`) so jobs are confined to it, 4 jobs at a time, `runs-on: docker`, `ubuntu-latest`,
`ubuntu-24.04`, or the images from git.tlyng.no/ci/images: `base`, `go`, `rust`, `release`, `go-release`, `rust-release`. Jobs get the Docker socket, so `docker build`/`push` work. The runner registers offline
with a hand-made secret; the one-time commands are at the top of that file.

zot (`modules/nixos/k8s/zot.nix`): OCI registry at https://oci.tlyng.no (web UI there too), login
required for everything. Users live in a hand-made htpasswd secret (bcrypt); add or change one by
recreating it:

```sh
nix shell nixpkgs#apacheHttpd -c htpasswd -nB torkel \
  | kubectl -n zot create secret generic zot-htpasswd --from-file=htpasswd=/dev/stdin \
      --dry-run=client -o yaml | kubectl apply -f -
docker login oci.tlyng.no   # or: podman login / helm registry login / oras login
```

Agent sandbox (`modules/nixos/k8s/agent-sandbox`): `sandbox-omp "<task>"` on shredder copies the
current git worktree (tracked and untracked files, no ignored ones, no history) into a fresh
`kata-clh` VM, runs omp there and prints its answer; the changes come back as a patch under
`~/.local/state/agent-sandbox/<pod>/` and are never applied for you. No credentials enter the VM:
a user service runs omp's auth broker on your `~/.omp` logins plus an auth gateway on
10.0.1.7:4000, and the VM gets a client token limited to `my.k8s.agentSandbox.models`. The pods
can reach only the gateway, DNS, cache.nixos.org and the hosts in `flake.lock` (for `nix eval`), and the script uses
a service account that can only manage pods in `agent-sandbox`, and only as Kata VMs (an admission
policy rejects anything else; Pod Security `baseline` forbids hostPath and privileged pods). Once, after switching both hosts:
`sandbox-omp setup` (client token, gateway restart, `~/.kube/agent-sandbox.yaml`). Revoke the
token by deleting `~/.omp/agent-sandbox/client.token` and restarting `omp-auth-gateway`.

Host SSH listens on port 2222 (22 is kept for git SSH through the cluster gateway). `ssh ripper`
and `ssh shredder` pick the port from `/etc/ssh/ssh_config`.

## Day to day

| Command | Effect |
|---|---|
| `rebuild` | `nh os switch` on this repo |
| `update` | update flake inputs and switch |
| `nh os switch . -H ripper --target-host root@ripper` | deploy ripper from another machine |
| `nh clean all` | garbage collect (also runs automatically) |
| `, <cmd>` | run any program from nixpkgs without installing it (comma) |
| `flox init` / `flox activate` | per-project environments |

## Hyprland keys (SUPER = mod)

The desktop shell is chosen per host with `my.desktop.hyprland.shell`: `caelestia`
(default; [Caelestia](https://github.com/caelestia-dots/shell) does bar, launcher,
notifications, OSD, lock, idle and wallpaper), `noctalia` ([Noctalia](https://noctalia.dev),
the same jobs; shredder) or `classic` (waybar, walker, mako/swayosd, hyprlock/hypridle,
awww). Keys that differ:

| Keys | caelestia | noctalia | classic |
|---|---|---|---|
| `mod Space` / `mod P` | launcher (`>` for actions: `>wallpaper`, `>scheme`, ...) | launcher (`/` for providers: `/emo`, `/calc`, ...) | walker |
| `mod V` / `mod .` | clipboard history / emoji (fuzzel) | clipboard history / emoji | walker clipboard / symbols |
| `mod Escape` | lock | lock | lock |
| `mod shift Escape` | power menu | power menu | – |
| `mod N` / `mod shift N` | sidebar (notifications) / clear notifications | control center / clear notifications | dismiss / dismiss all |
| `mod ctrl N` | – | do not disturb | do not disturb |
| `mod A` | dashboard | wallpaper picker | – |
| `mod alt ,` | – | settings | – |
| `mod O` | – | overview of all workspaces (plugin) | – |
| `mod ctrl alt R` | restart the shell | restart the shell | – |


| Keys | Action |
|---|---|
| `mod Return` / `mod T` | ghostty |
| `mod Space` / `mod P` | walker (`/` providers, `.` files, `:` emoji, `=` calc, `$` clipboard) |
| `mod V` | clipboard history |
| `mod B`, `mod W` / `mod shift W` | Chrome (default browser) / firefox |
| `mod E` / `mod shift E` | nautilus / yazi |
| `mod Q` | close window |
| `mod F` / `mod M` | fullscreen / maximize |
| `mod shift Space` / `mod C` | toggle floating / center |
| `mod h j k l` (or arrows) | focus |
| `mod shift h j k l` | swap window |
| `mod ctrl h/l`, `mod [ ]` | shrink/grow master width or column width |
| `mod Tab` | promote focused window to the center (master) |
| `mod 1..0` / `mod shift 1..0` / `mod ctrl shift 1..0` | go to workspace / move window / move window without following |
| `mod S` / `mod alt S` | scratchpad / send window to scratchpad |
| `Print` / `shift Print` / `mod Print` | region → satty / full screen → satty / region → clipboard |
| `mod Escape` | lock |
| `mod N` / `mod ctrl N` | dismiss notification / toggle do-not-disturb |
| `mod alt N` | night light on/off (hyprsunset; warm from 21:00, neutral from 07:00) |
| `mod shift C` | color picker |
| `mod shift R` / `mod shift Q` | reload Hyprland / exit Hyprland |

### Ultrawide layouts (Odyssey G9, 5120x1440)

Only on hosts with a monitor wider than 21:9 (`vars.ultrawide`, from `my.monitors`). Other
screens get three presets: `mod alt 1` master left 55%, `mod alt 2` scrolling, `mod alt 3`
dwindle.

The default is master-center: a single window sits centered at 50% width, and later windows
fill 25% stacks on the left and right. Presets apply to the current workspace only:

| Keys | Layout |
|---|---|
| `mod alt 1` | 25 · 50 · 25 (default) |
| `mod alt 2` | 20 · 60 · 20 |
| `mod alt 3` | 33 · 33 · 33 |
| `mod alt 4` | 50 \| 50, master on the left |
| `mod alt 5` | scrolling (niri-style; `mod [ ]` steps column width through 25/33/50/67/75/100%) |
| `mod alt 6` | dwindle |
| `mod alt Space` | cycle through the presets |

Edit `modules/home/desktop/hyprland/layouts.lua` to add or change presets.

## Language profiles (`modules/home/dev/languages.nix`)

`my.languages.<lang>.enable` in `home/torkel.nix` (all on when the development profile is on):
go, rust (rustup; first run `rustup default stable`), zig, odin, c (clangd, gdb/lldb, cmake/meson,
valgrind), python (ruff, basedpyright), typescript (tsc, LSP, biome, pnpm), lua (LSP, stylua),
cue (+ timoni), kcl (+ LSP).
Each includes the language server, formatter and debugger. Pin per-project versions with flox.

## Neovim (LazyVim)

Config: `modules/home/dev/nvim/`, symlinked to `~/.config/nvim`, so `:LazyExtras`, `:Lazy update`
and `lazy-lock.json` changes land in git (commit them). Language servers, formatters and linters
come from Nix (`modules/home/dev/editors.nix`); mason-lspconfig is disabled. Mason only installs
codelldb, debugpy, js-debug-adapter and hadolint. First start installs plugins, parsers and those
four tools in the background; give it a minute.

Extras: go, rust, python (basedpyright + ruff), typescript (vtsls, eslint, prettier), clangd, cmake,
zig, nix, json, toml, markdown, git, yaml (+ Kubernetes schemas for k8s/, manifests/, deploy/,
clusters/, apps/, infrastructure/, *.k8s.yaml), helm, docker, dap, neotest, inc-rename,
mini-surround, mini-hipatterns, claudecode. Odin (ols), CUE, KCL and bash are configured by hand.

## AI tooling (`modules/nixos/dev/ai.nix`)

The agent CLIs come from [numtide/llm-agents.nix](https://github.com/numtide/llm-agents.nix), which updates daily (`update` pulls new versions) and serves prebuilt binaries from cache.numtide.com.

| Switch | What you get |
|---|---|
| `my.dev.ai.enable` (on) | herdr (terminal + desktop app), claude-code, codex, omp, gemini-cli, opencode, ccusage, claude-code-router, agent-browser, plus node/bun/uv for MCP servers |
| `my.dev.ai.ides.enable` (on) | antigravity, cursor, zed |
| `my.dev.ai.extraAgents.enable` | amp, crush, goose, qwen-code, cursor-agent, copilot-cli |
| `my.dev.ai.local.enable` | ollama (CUDA) + open-webui on :8090; `local.models` pulls models at boot |

## Theme

Stylix applies `tokyo-night-dark` to GTK, Qt, terminals, waybar, hyprland, hyprlock, btop, bat
and the rest. Change `my.desktop.theme.scheme` to any name in
`pkgs.base16-schemes` (`ls $(nix build --print-out-paths nixpkgs#base16-schemes)/share/themes`).
Neovim themes itself (`modules/home/dev/nvim/lua/plugins/colorscheme.lua`); the active window
border is a gradient of the scheme's base0D -> base0E.

The wallpaper (`assets/wallpaper-tokyo-night.png`, 5120x1440) is original flat art generated by
`scripts/wallpaper-tokyo-night.py`; tweak and re-render with `scripts/render-wallpaper.sh`.
Point `my.desktop.theme.wallpaper` at any other image to change it.
