# sandbox-omp: run omp on a copy of a git worktree inside a throwaway Kata VM.
# NAMESPACE, NODE and IMAGE are set by the Nix wrapper above this line.

usage() {
  cat <<'EOF'
Usage:
  sandbox-omp [options] "<task>"   run omp on a copy of the worktree in a fresh Kata VM
  sandbox-omp setup                one-time: client token, gateway restart, kubeconfig

Options:
  -C, --dir DIR        worktree to copy (default: current directory's repository)
  -m, --model MODEL    model for omp in the VM (default: omp's default)
      --max-cost USD   stop spending at this amount (default: 5)
      --max-time DUR   stop the run after this long (default: 30m)
      --keep           leave the pod running afterwards (for kubectl exec -it)

The worktree is copied as tracked plus untracked-but-not-ignored files (no .git
history, no ignored files such as .env). The answer goes to stdout; the answer,
stderr and the patch are kept in $XDG_STATE_HOME/agent-sandbox/<pod>/. Nothing is
applied to the worktree: review and `git apply` the patch yourself.
EOF
}

die() {
  echo "sandbox-omp: $*" >&2
  exit 1
}

state_dir=$HOME/.omp/agent-sandbox
token_file=$state_dir/client.token
sandbox_kubeconfig=${SANDBOX_KUBECONFIG:-$HOME/.kube/agent-sandbox.yaml}

setup() {
  # Runs with the admin kubeconfig: mints the namespace-scoped one
  install -d -m 700 "$state_dir"
  if [[ ! -s $token_file ]]; then
    (umask 077 && head -c 32 /dev/urandom | base64 | tr -d '/+=\n' >"$token_file")
    echo "created $token_file"
  fi
  systemctl --user restart omp-auth-gateway
  echo "restarted omp-auth-gateway"

  local server ca token
  server=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
  ca=$(kubectl config view --raw --minify -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
  token=$(kubectl -n "$NAMESPACE" create token driver --duration=8760h)
  install -d -m 700 "$(dirname "$sandbox_kubeconfig")"
  (
    umask 077
    jq -n --arg server "$server" --arg ca "$ca" --arg token "$token" --arg ns "$NAMESPACE" '{
      apiVersion: "v1", kind: "Config", "current-context": "sandbox",
      clusters: [{ name: "k3s", cluster: { server: $server, "certificate-authority-data": $ca } }],
      users: [{ name: "driver", user: { token: $token } }],
      contexts: [{ name: "sandbox", context: { cluster: "k3s", user: "driver", namespace: $ns } }]
    }' >"$sandbox_kubeconfig"
  )
  echo "wrote $sandbox_kubeconfig (namespace $NAMESPACE only, valid one year)"
}

if [[ ${1:-} == setup ]]; then
  setup
  exit 0
fi

dir=$PWD
model=
max_cost=5
max_time=30m
keep=0
while (($#)); do
  case $1 in
  -C | --dir) dir=$2 && shift 2 ;;
  -m | --model) model=$2 && shift 2 ;;
  --max-cost) max_cost=$2 && shift 2 ;;
  --max-time) max_time=$2 && shift 2 ;;
  --keep) keep=1 && shift ;;
  -h | --help) usage && exit 0 ;;
  --) shift && break ;;
  -*) die "unknown option $1 (see --help)" ;;
  *) break ;;
  esac
done
(($#)) || {
  usage >&2
  exit 2
}
task=$*

[[ -r $sandbox_kubeconfig ]] || die "no $sandbox_kubeconfig; run: sandbox-omp setup"
[[ -s $token_file ]] || die "no $token_file; run: sandbox-omp setup"
export KUBECONFIG=$sandbox_kubeconfig
k() { kubectl -n "$NAMESPACE" "$@"; }

root=$(git -C "$dir" rev-parse --show-toplevel)
pod=omp-$(date +%Y%m%d-%H%M%S)-$RANDOM
out=${XDG_STATE_HOME:-$HOME/.local/state}/agent-sandbox/$pod
mkdir -p "$out"

# The token travels in the request body (from the file), never on a command line
k create secret generic omp-gateway --from-file=token="$token_file" --dry-run=client -o yaml |
  k apply -f - >/dev/null

# shellcheck disable=SC2329 # invoked by the EXIT trap
cleanup() {
  # errexit is on: a step that already finished must not abort the cleanup
  [[ -n ${bg:-} ]] && kill "$bg" 2>/dev/null || true
  if ((keep)); then
    echo "pod kept: KUBECONFIG=$sandbox_kubeconfig kubectl -n $NAMESPACE exec -it $pod -- bash" >&2
  else
    k delete pod "$pod" --wait=false >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT
# A killed run (Ctrl-C, or the omp tool being cancelled) still deletes its VM
trap 'exit 130' INT
trap 'exit 143' TERM
# bash runs traps only after a foreground command ends, so the long steps run in
# the background and are waited for: a signal interrupts `wait` at once
interruptible() {
  "$@" &
  bg=$!
  wait "$bg"
}

# activeDeadlineSeconds: the VM dies even if this script doesn't get to clean up
jq -n --arg pod "$pod" --arg image "$IMAGE" --arg node "$NODE" --argjson deadline "$((keep ? 86400 : 14400))" '{
  apiVersion: "v1", kind: "Pod",
  metadata: { name: $pod, labels: { app: "omp-sandbox" } },
  spec: {
    runtimeClassName: "kata-clh",
    nodeSelector: { "kubernetes.io/hostname": $node },
    automountServiceAccountToken: false,
    enableServiceLinks: false,
    restartPolicy: "Never",
    terminationGracePeriodSeconds: 5,
    activeDeadlineSeconds: $deadline,
    containers: [{
      name: "omp", image: $image, imagePullPolicy: "Never",
      env: [{ name: "OMP_GATEWAY_TOKEN", valueFrom: { secretKeyRef: { name: "omp-gateway", key: "token" } } }],
      resources: {
        requests: { cpu: "2", memory: "4Gi" },
        limits: { cpu: "4", memory: "6Gi" }
      }
    }]
  }
}' | k create -f - >/dev/null
echo "sandbox-omp: starting VM $pod" >&2
interruptible k wait --for=condition=Ready "pod/$pod" --timeout=180s >/dev/null

# Tracked + untracked-but-not-ignored files that exist (a deleted tracked file is skipped)
git -C "$root" ls-files -z --cached --others --exclude-standard |
  while IFS= read -r -d '' f; do
    [[ -e $root/$f || -L $root/$f ]] && printf '%s\0' "$f"
  done |
  tar -C "$root" --null -T - -czf - |
  k exec -i "$pod" -- sh -ec '
    tar -xzf - -C /work
    cd /work
    git init -q
    git add -A
    git -c user.name=sandbox -c user.email=sandbox@localhost commit -qm baseline --no-verify'

args=(omp -p --no-session --no-title --offline --max-cost "$max_cost" --max-time "$max_time")
[[ -n $model ]] && args+=(--model "$model")

echo "sandbox-omp: running omp in $pod (output: $out)" >&2
rc=0
# The task goes in on stdin, which omp's print mode reads as the prompt
# shellcheck disable=SC2329 # invoked through interruptible
run_omp() {
  printf '%s' "$task" |
    k exec -i "$pod" -- sh -c 'cd /work && exec "$@"' sh "${args[@]}" \
      >"$out/answer.md" 2>"$out/stderr.log"
}
interruptible run_omp || rc=$?

k exec "$pod" -- sh -ec 'cd /work && git add -A && git diff --cached --binary HEAD' >"$out/changes.patch"

cat "$out/answer.md"
{
  echo
  echo "sandbox-omp: omp exited $rc; stderr: $out/stderr.log"
  if [[ -s $out/changes.patch ]]; then
    echo "sandbox-omp: changes: $out/changes.patch ($(grep -c '^diff --git' "$out/changes.patch") files)"
    echo "sandbox-omp: review, then: git -C $root apply $out/changes.patch"
  else
    echo "sandbox-omp: no file changes"
  fi
} >&2
exit "$rc"
