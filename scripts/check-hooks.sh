#!/usr/bin/env bash
# Read-only: list the webhooks of repos in repos.yml and flag dead CI hooks.
#
# Usage: scripts/check-hooks.sh <repo>...|--all
#
# Prints TSV: repo, hook id, active, masked host, flag. Hook URLs never reach the shell:
# jq reduces each one to a masked host (see JQ_HOOK_DEFS in lib.sh) before gh prints it.
# The flag is DEAD for Travis CI and Scrutinizer hooks, which github/POLICY.md forbids.
# Exit status: 0 when nothing is flagged; 3 when a dead hook was found; 2 on an error.
set -u
# shellcheck source=scripts/lib.sh
. "$(dirname "$0")/lib.sh"
require_tools gh jq

[ $# -gt 0 ] || { echo "usage: $(basename "$0") <repo>...|--all" >&2; exit 1; }

ORG=$(repos_org)
[ -n "$ORG" ] || die "no org in repos.yml"

if [ "$1" = --all ]; then
  repos=$(repos_tsv | cut -f1) || die "can't read repos.yml"
else
  for r in "$@"; do repo_entry "$r" >/dev/null || die "$r is not in repos.yml"; done
  repos="$*"
fi

errors=0
dead=0
printf 'repo\thook_id\tactive\thost\tflag\n'
for repo in $repos; do
  rows=$(gh_get "repos/$ORG/$repo/hooks" --jq "$JQ_HOOK_DEFS"' .[] | [.id, .active, masked_host, (if dead_hook then "DEAD" else "-" end)] | @tsv') \
    || { printf '%s\tERROR\t-\t-\t-\n' "$repo"; errors=$((errors + 1)); continue; }
  if [ -z "$rows" ]; then
    printf '%s\t-\t-\t-\t-\n' "$repo"
    continue
  fi
  while IFS= read -r row; do
    printf '%s\t%s\n' "$repo" "$row"
    case $row in *DEAD) dead=$((dead + 1)) ;; esac
  done <<EOF
$rows
EOF
done

[ "$errors" -eq 0 ] || exit 2
[ "$dead" -eq 0 ] || { echo "check-hooks: $dead dead hook(s) found" >&2; exit 3; }
