#!/usr/bin/env bash
# Compare (and, with --apply, sync) the protect-default-branch ruleset of repos in repos.yml
# with github/rulesets/protect-default-branch.json.
#
# Usage: scripts/apply-ruleset.sh [--apply] <repo>|--all
#
# Dry run by default: prints create, update or no-change per repo (with a diff for update)
# and makes only GET requests. With --apply, it creates (POST) or updates (PUT) the ruleset
# where needed, then reads it back to confirm.
# Exit status: 0; 1 on bad usage; 2 when any repo had an error.
set -u
# shellcheck source=scripts/lib.sh
. "$(dirname "$0")/lib.sh"
require_tools gh jq

RULESET_FILE="$STANDARDS_ROOT/github/rulesets/protect-default-branch.json"
RULESET_NAME=$(jq -r .name "$RULESET_FILE") || die "can't read $RULESET_FILE"

usage() {
  echo "usage: $(basename "$0") [--apply] <repo>|--all" >&2
  exit 1
}

# Same normalisation for the live ruleset and the file: drop read-only fields,
# sort rules by type and keys alphabetically.
NORMALISE='del(.id, .node_id, .source, .source_type, ._links, .created_at, .updated_at, .current_user_can_bypass)
  | .rules |= sort_by(.type)'

# live_ruleset <repo> <id>: prints the normalised live ruleset; fails if it can't be read.
live_ruleset() {
  local raw
  raw=$(gh_get "repos/$ORG/$1/rulesets/$2") || return 1
  printf '%s\n' "$raw" | jq -S "$NORMALISE"
}

apply=false
target=""
for arg in "$@"; do
  case $arg in
    --apply) apply=true ;;
    --all) [ -z "$target" ] || usage; target=--all ;;
    -*) usage ;;
    *) [ -z "$target" ] || usage; target=$arg ;;
  esac
done
[ -n "$target" ] || usage

ORG=$(repos_org)
[ -n "$ORG" ] || die "no org in repos.yml"

if [ "$target" = --all ]; then
  repos=$(repos_tsv | cut -f1) || die "can't read repos.yml"
else
  repo_entry "$target" >/dev/null || die "$target is not in repos.yml"
  repos=$target
fi

want=$(jq -S "$NORMALISE" "$RULESET_FILE") || die "can't normalise $RULESET_FILE"
errors=0

for repo in $repos; do
  owner=$(gh_get "repos/$ORG/$repo" --jq .owner.login) || { echo "$repo: ERROR (can't read repo)"; errors=$((errors + 1)); continue; }
  if [ "$owner" != "$ORG" ]; then
    echo "$repo: ERROR (owner is $owner, not $ORG)"; errors=$((errors + 1)); continue
  fi
  id=$(gh_get "repos/$ORG/$repo/rulesets" --jq "[.[] | select(.name == \"$RULESET_NAME\") | .id][0] // empty") \
    || { echo "$repo: ERROR (can't list rulesets)"; errors=$((errors + 1)); continue; }

  if [ -z "$id" ]; then
    action=create
  else
    have=$(live_ruleset "$repo" "$id") \
      || { echo "$repo: ERROR (can't read ruleset $id)"; errors=$((errors + 1)); continue; }
    if [ "$have" = "$want" ]; then action=no-change; else action=update; fi
  fi

  case $action in
    no-change) echo "$repo: no-change (ruleset $id)" ;;
    create) echo "$repo: create" ;;
    update)
      echo "$repo: update (ruleset $id)"
      diff <(printf '%s\n' "$have") <(printf '%s\n' "$want") | sed 's/^/    /'
      ;;
  esac

  if $apply && [ "$action" != no-change ]; then
    if [ "$action" = create ]; then
      id=$(gh_get -X POST "repos/$ORG/$repo/rulesets" --input "$RULESET_FILE" --jq .id) \
        || { echo "$repo: ERROR (create failed)"; errors=$((errors + 1)); continue; }
    else
      gh_get -X PUT "repos/$ORG/$repo/rulesets/$id" --input "$RULESET_FILE" --silent >/dev/null \
        || { echo "$repo: ERROR (update failed)"; errors=$((errors + 1)); continue; }
    fi
    have=$(live_ruleset "$repo" "$id") || have=""
    if [ -n "$have" ] && [ "$have" = "$want" ]; then
      echo "$repo: applied, confirmed by GET (ruleset $id)"
    else
      echo "$repo: ERROR (applied, but GET differs from the file)"; errors=$((errors + 1))
    fi
  fi
done

$apply || echo "(dry run: nothing was changed; rerun with --apply to apply)"
[ "$errors" -eq 0 ] || exit 2
