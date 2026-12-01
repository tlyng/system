# TODO

## Cluster

- [ ] **GPU time-slicing** (NVIDIA device plugin `config.sharing.timeSlicing`), at least on
      the RTX 4090: advertise e.g. 4× `nvidia.com/gpu` per card so several small workloads
      can share it. No memory or fault isolation between pods sharing a GPU; label the
      shared resource (`renameByDefault`/`nvidia.com/gpu.shared`) so pods that need a
      whole card can still ask for one.
- [ ] zot `http.auth.sessionHashKey` (hand-made secret) so UI logins survive restarts.

## CI (git.tlyng.no/ci)

- [ ] Rust and Node/TypeScript images, workflows and release flows (Go is done).
- [ ] `docker-build` action: add standard OCI labels (vendor, source, revision, created)
      to every app image.
- [ ] Prune old commit-tagged images in zot (keep the last few per repo).
- [ ] Per-project setup (release-bot collaborator, branch/tag protection) is manual;
      script it or move projects into an org with a release-bot team.

## Cleanup

- [ ] Delete `torkel/pipeline-test` in Forgejo and `ci/build` + the old `89f279f` tags in zot.
- [ ] Revoke the setup tokens `claude-pipeline-test` and `claude-ci-setup` in Forgejo.
