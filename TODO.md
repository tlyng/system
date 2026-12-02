# TODO

## Cluster

- [ ] **GPU time-slicing** (NVIDIA device plugin `config.sharing.timeSlicing`), at least on
      the RTX 4090: advertise e.g. 4× `nvidia.com/gpu` per card so several small workloads
      can share it. No memory or fault isolation between pods sharing a GPU. A card is
      either shared or whole, not both: use per-node configs (label
      `nvidia.com/device-plugin.config`) with `renameByDefault` so `nvidia.com/gpu` = whole
      card and `nvidia.com/gpu.shared` = slice. Idea: 4090 whole (note: shredder's desktop
      always shares it), 1080 Ti shared.
- [ ] zot `http.auth.sessionHashKey` (hand-made secret) so UI logins survive restarts.
- [x] Kata Containers + Cloud Hypervisor: RuntimeClass `kata-clh` (phase 1).
- [ ] Kata phase 2: run the Forgejo runner's privileged Docker-in-Docker inside `kata-clh`.
      Docker's overlay storage doesn't work on virtio-fs, so give dind a Longhorn volume in
      block mode (Kata passes it into the VM as a disk) and format/mount it inside.

## CI (git.tlyng.no/ci)

- [x] Rust images, workflows and release flow (ci/rust, ci/rust-release; example torkel/hello-rust).
- [ ] Node/TypeScript images, workflows and release flow.
- [ ] `docker-build` action: add standard OCI labels (vendor, source, revision, created)
      to every app image.
- [ ] Prune old commit-tagged images in zot (keep the last few per repo).
- [ ] Per-project setup (release-bot collaborator, branch/tag protection) is manual;
      script it or move projects into an org with a release-bot team.
- [x] **Renovate** (git.tlyng.no/ci/renovate): hourly as release-bot, shared preset
      `local>ci/renovate`; `fix(deps)` for runtime deps, `chore` otherwise.
- [ ] Renovate: add a read-only github.com token as `RENOVATE_GITHUB_COM_TOKEN` (rate limits,
      changelogs); revisit GitHub Actions updates (disabled: data.forgejo.org lags github.com).
- [x] **reviewdog**: golangci-lint / clippy findings as PR review comments (go.yaml/rust.yaml,
      callers need `secrets: inherit`).

## Cleanup

- [ ] Delete `torkel/pipeline-test` in Forgejo and `ci/build` + the old `89f279f` tags in zot.
- [ ] Revoke the setup tokens `claude-pipeline-test`, `claude-ci-setup` (exposed!) and
      `claude-setup-2` in Forgejo.
