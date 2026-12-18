# Applies my.k8s.forgejo.{users,orgs} (in $SPEC, JSON) to Forgejo. Idempotent and
# additive: creates what's missing, updates org visibility and team settings, and
# never deletes users, orgs, teams, members or keys.
#
# Admin calls use the `provisioner` account's token (Secret forgejo-provisioner-token),
# made once with the admin CLI inside the Forgejo pod. Agent tokens are made through
# the API as the agent itself: the provisioner sets a random password it never
# stores, so no password or token ends up in the store, the spec or the log.
# Tokens land in Secrets forgejo-token-<user>-<name>, reissued only when their
# scopes change or they stop working.

ns=forgejo
apiurl=http://forgejo-http.forgejo.svc:3000/api/v1
resp=/tmp/resp
ann=provision.forgejo.tlyng.no/scopes

log() { printf '%s\n' "$*" >&2; }
randpw() { head -c 32 /dev/urandom | base64 | tr -d '/+=\n'; }

# api METHOD PATH [-]: prints the HTTP code, body in $resp; `-` sends JSON from stdin
api() {
  local args=(-sS -o "$resp" -w '%{http_code}' -X "$1" -H "Authorization: token $ADMIN")
  if [ "${3:-}" = - ]; then args+=(-H 'Content-Type: application/json' --data-binary @-); fi
  curl "${args[@]}" "$apiurl$2"
}
# call: api that must succeed
call() {
  local code
  code=$(api "$@")
  case $code in 2??) return 0 ;; esac
  log "$1 $2: HTTP $code: $(head -c 300 "$resp")"
  return 1
}
token_ok() {
  [ "$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: token $1" "$apiurl/user")" = 200 ]
}

secret_token() {
  kubectl -n "$ns" get secret "$1" -o jsonpath='{.data.token}' 2>/dev/null | base64 -d
}
secret_scopes() {
  kubectl -n "$ns" get secret "$1" -o jsonpath="{.metadata.annotations.${ann//./\\.}}" 2>/dev/null
}
# secret_put NAME SCOPES, token on stdin
secret_put() {
  kubectl -n "$ns" create secret generic "$1" --from-file=token=/dev/stdin --dry-run=client -o json |
    jq --arg a "$ann" --arg s "$2" \
      '.metadata.annotations[$a] = $s | .metadata.labels["app.kubernetes.io/managed-by"] = "forgejo-provision"' |
    kubectl apply -f - >/dev/null
}

forgejo_cli() { kubectl -n "$ns" exec deploy/forgejo -c forgejo -- forgejo admin "$@"; }

# --- wait for Forgejo
kubectl -n "$ns" rollout status deploy/forgejo --timeout=15m
until curl -fsS -o /dev/null "$apiurl/version"; do sleep 5; done

# --- provisioner (admin) token
provScopes=write:admin,write:organization,write:repository,write:user
ADMIN=$(secret_token forgejo-provisioner-token || true)
if [ -z "$ADMIN" ] || ! token_ok "$ADMIN"; then
  log "provisioner: issuing admin token"
  # Fails harmlessly when the account exists; the password is never used
  forgejo_cli user create --admin --username provisioner --email "provisioner@noreply.$HOST" \
    --random-password --must-change-password=false >/dev/null 2>&1 || true
  ADMIN=$(forgejo_cli user generate-access-token --username provisioner \
    --token-name "provisioner-$(date +%s)" --scopes "$provScopes" --raw)
  printf '%s' "$ADMIN" | secret_put forgejo-provisioner-token "$provScopes"
fi

# --- users
while IFS= read -r u <&3; do
  name=$(jq -r .name <<<"$u")

  if [ "$(api GET "/users/$name")" = 404 ]; then
    jq -n --argjson u "$u" --arg p "$(randpw)" \
      '{username: $u.name, email: $u.email, full_name: $u.fullName, password: $p, must_change_password: false}' |
      call POST /admin/users -
    log "user $name: created"
  fi

  call GET "/users/$name/keys?limit=100"
  have=$(jq -r '.[].key' "$resp")
  while IFS= read -r key <&4; do
    blob=$(awk '{print $2}' <<<"$key")
    if ! grep -qF -- "$blob" <<<"$have"; then
      jq -n --arg k "$key" --arg t "$(awk '{print $3}' <<<"$key")" \
        '{key: $k, title: (if $t == "" then "provisioned" else $t end), read_only: false}' |
        call POST "/admin/users/$name/keys" -
      log "user $name: ssh key ${blob:0:16}… added"
    fi
  done 4< <(jq -r '.sshKeys[]' <<<"$u")

  while IFS= read -r t <&4; do
    tname=$(jq -r .name <<<"$t")
    scopes=$(jq -r '.scopes | sort | join(",")' <<<"$t")
    sname="forgejo-token-$name-$tname"
    cur=$(secret_token "$sname" || true)
    if [ -n "$cur" ] && [ "$(secret_scopes "$sname" || true)" = "$scopes" ] && token_ok "$cur"; then
      continue
    fi
    pw=$(randpw)
    jq -n --arg n "$name" --arg p "$pw" \
      '{login_name: $n, source_id: 0, password: $p, must_change_password: false}' |
      call PATCH "/admin/users/$name" -
    curl -s -o /dev/null -u "$name:$pw" -X DELETE "$apiurl/users/$name/tokens/$tname" || true
    jq -n --arg n "$tname" --arg s "$scopes" '{name: $n, scopes: ($s | split(","))}' |
      curl -fsS -u "$name:$pw" -H 'Content-Type: application/json' --data-binary @- \
        "$apiurl/users/$name/tokens" |
      jq -j .sha1 |
      secret_put "$sname" "$scopes"
    log "user $name: token $tname issued ($scopes) -> secret $sname"
  done 4< <(jq -c '.tokens[]' <<<"$u")
done 3< <(jq -c '.users[]' <<<"$SPEC")

# --- orgs and teams
while IFS= read -r o <&3; do
  org=$(jq -r .name <<<"$o")
  vis=$(jq -r .visibility <<<"$o")

  if [ "$(api GET "/orgs/$org")" = 404 ]; then
    jq -n --argjson o "$o" '{username: $o.name, full_name: $o.fullName, visibility: $o.visibility}' |
      call POST "/admin/users/$(jq -r .owner <<<"$o")/orgs" -
    log "org $org: created"
  elif [ "$(jq -r .visibility "$resp")" != "$vis" ]; then
    jq -n --arg v "$vis" '{visibility: $v}' | call PATCH "/orgs/$org" -
    log "org $org: visibility -> $vis"
  fi

  call GET "/orgs/$org/teams?limit=50"
  teams=$(cat "$resp")
  while IFS= read -r t <&4; do
    tname=$(jq -r .name <<<"$t")
    id=$(jq -r --arg n "$tname" '.[] | select(.name == $n) | .id' <<<"$teams")
    units='["repo.code","repo.issues","repo.ext_issues","repo.wiki","repo.ext_wiki","repo.pulls","repo.releases","repo.projects","repo.packages","repo.actions"]'
    body=$(jq -n --argjson t "$t" --argjson units "$units" '{
      name: $t.name,
      description: $t.description,
      permission: $t.permission,
      includes_all_repositories: $t.includesAllRepositories,
      can_create_org_repo: $t.canCreateOrgRepo,
      units: $units,
      units_map: ($units | map({key: ., value: $t.permission}) | from_entries)
    }')
    if [ -z "$id" ]; then
      call POST "/orgs/$org/teams" - <<<"$body"
      id=$(jq -r .id "$resp")
      log "org $org: team $tname created"
    elif [ "$tname" != Owners ]; then
      call PATCH "/teams/$id" - <<<"$body"
    fi

    while IFS= read -r m <&5; do
      if [ "$(api GET "/teams/$id/members/$m")" = 404 ]; then
        call PUT "/teams/$id/members/$m"
        log "org $org: $m added to $tname"
      fi
    done 5< <(jq -r '.members[]' <<<"$t")
  done 4< <(jq -c '.teams[]' <<<"$o")
done 3< <(jq -c '.orgs[]' <<<"$SPEC")

log "forgejo-provision: done"
