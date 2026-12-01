#!/usr/bin/env bash
# Read-only audit of the repos in repos.yml against php/templates/ and php/STANDARD.md.
#
# Usage: scripts/audit.sh [repo...]      (no arguments: every repo in repos.yml)
#
# Prints one TSV row per repo to stdout. Only GET requests are made.
# Documented exceptions from repos.yml show as "ok (documented)" or "exempt".
# A file the API reports as 404 is MISSING; any other API failure is ERROR.
# Exit status: 0, or 2 when any cell is ERROR.
set -u
# shellcheck source=scripts/lib.sh
. "$(dirname "$0")/lib.sh"
require_tools gh jq

ORG=$(repos_org)
[ -n "$ORG" ] || die "no org in repos.yml"
T="$STANDARDS_ROOT/php/templates"
LEFTOVERS=".travis.yml .scrutinizer.yml .styleci.yml phpcs.xml phpcs.xml.dist .phpcs.xml .codecov.yml .github/workflows/ci.yml"
errors=0

# php_yml_additions_found: reads the "> " lines of a diff (template -> repo) on stdin
# and prints, one per line, the addition kinds they contain (see php/exceptions.md).
# Anything else that adds a step prints "unknown".
php_yml_additions_found() {
  awk '
    { line = substr($0, 3) }
    line ~ /^[[:space:]]*$/ { next }
    {
      match(line, /[^ ]/); indent = RSTART - 1
      if (line ~ /^    services:/) { print "postgres-service"; svc = 1; next }
      if (svc && indent > 4) next
      svc = 0
      if (line ~ /^ +env:/) print "db-env"
      else if (line ~ /^ +extensions:/) print (line ~ /pdo_pgsql/ ? "pdo_pgsql" : "unknown")
      else if (line ~ /^ +- name: Run PHPStan$/) print "phpstan"
      else if (line ~ /^ +- (name|uses|run):/) print "unknown"
    }
  ' | sort -u
}

check_php_yml() { # repo branch exempt additions
  local have std rc d removed added name jobs found declared
  have=$(gh_raw "$1" .github/workflows/php.yml "$2"); rc=$?
  [ "$rc" -eq 4 ] && { echo MISSING; return; }
  [ "$rc" -ne 0 ] && { echo ERROR; return; }
  std=$(sed "s/\[ master \]/[ $2 ]/g" "$T/.github/workflows/php.yml")
  name=$(printf '%s\n' "$have" | sed -n 's/^name: //p' | head -1)
  # shellcheck disable=SC2016  # literal ${{ }} expression
  jobs=$(printf '%s\n' "$have" | grep -c 'name: PHP ${{ matrix.php-versions }} Test on ${{ matrix.operating-system }}')
  if [ "$3" = true ]; then
    if [ "$name" = "Test & Lint" ] && [ "$jobs" -ge 1 ]; then echo exempt
    else echo "differs(exempt; name=${name}; std-job-name=${jobs})"; fi
    return
  fi
  [ "$have" = "$std" ] && { echo identical; return; }
  d=$(diff <(printf '%s\n' "$std") <(printf '%s\n' "$have"))
  removed=$(printf '%s\n' "$d" | grep -c '^<')
  added=$(printf '%s\n' "$d" | grep -c '^>')
  if [ "$removed" -eq 0 ] && [ "$4" != "-" ]; then
    found=$(printf '%s\n' "$d" | grep '^>' | php_yml_additions_found)
    declared=$(printf '%s\n' "$4" | tr ',' '\n' | sort -u)
    if [ "$found" = "$declared" ]; then echo "ok (documented)"; return; fi
  fi
  echo "differs($((removed + added)) lines; name=${name}; std-job-name=${jobs})"
}

check_other_workflows() { # repo branch
  local out rc
  out=$(gh_get "repos/$ORG/$1/contents/.github/workflows?ref=$2" --jq '[.[].name | select(. != "php.yml")] | join(",")'); rc=$?
  [ "$rc" -eq 4 ] && { echo -; return; }
  [ "$rc" -ne 0 ] && { echo ERROR; return; }
  echo "${out:--}"
}

check_codecov() { # repo branch exempt
  local have rc
  [ "$3" = true ] && { echo exempt; return; }
  have=$(gh_raw "$1" codecov.yml "$2"); rc=$?
  [ "$rc" -eq 4 ] && { echo MISSING; return; }
  [ "$rc" -ne 0 ] && { echo ERROR; return; }
  if [ "$have" = "$(cat "$T/codecov.yml")" ]; then echo identical; else echo differs; fi
}

check_fixer() { # repo branch exempt
  local have rc
  [ "$3" = true ] && { echo exempt; return; }
  have=$(gh_raw "$1" .php-cs-fixer.dist.php "$2"); rc=$?
  [ "$rc" -eq 4 ] && { echo MISSING; return; }
  [ "$rc" -ne 0 ] && { echo ERROR; return; }
  if printf '%s\n' "$have" | grep -q '@PER-CS3x0'; then echo ok; else echo other-ruleset; fi
}

check_leftovers() { # repo branch
  local f rc left=""
  for f in $LEFTOVERS; do
    gh_raw "$1" "$f" "$2" >/dev/null; rc=$?
    if [ "$rc" -eq 0 ]; then left="$left$f,"
    elif [ "$rc" -ne 4 ]; then left="${left}ERROR:$f,"; fi
  done
  echo "${left:--}"
}

check_composer() { # repo branch exempt
  local cj rc out
  [ "$3" = true ] && { echo exempt; return; }
  cj=$(gh_raw "$1" composer.json "$2"); rc=$?
  [ "$rc" -eq 4 ] && { echo MISSING; return; }
  [ "$rc" -ne 0 ] && { echo ERROR; return; }
  out=$(printf '%s\n' "$cj" | jq -r '
    [ (if (.require.php // "") == ">=8.4" then empty else "php=" + (.require.php // "none") end),
      (if (.["require-dev"]["squizlabs/php_codesniffer"] // null) then "phpcs-present" else empty end),
      (if (.["require-dev"]["friendsofphp/php-cs-fixer"] // null) then empty else "no-fixer" end),
      (if ((.["require-dev"]["phpunit/phpunit"] // "") | startswith("^13")) then empty else "phpunit=" + (.["require-dev"]["phpunit/phpunit"] // "none") end),
      ((["lint","fix","test","cover"] - ((.scripts // {}) | keys)) | if length > 0 then "missing-scripts=" + join("/") else empty end)
    ] | if length == 0 then "ok" else join(";") end' 2>/dev/null) || out="invalid-json"
  echo "$out"
}

check_readme() { # repo branch exempt
  local rd rc nb out
  rd=$(gh_raw "$1" README.md "$2"); rc=$?
  [ "$rc" -eq 4 ] && { echo MISSING; return; }
  [ "$rc" -ne 0 ] && { echo ERROR; return; }
  nb=$(printf '%s\n' "$rd" | head -20 | grep -c '^\[!\[')
  out="badges=$nb"
  printf '%s\n' "$rd" | grep -qi 'travis-ci' && out="$out;TRAVIS"
  printf '%s\n' "$rd" | grep -qi 'scrutinizer' && out="$out;SCRUTINIZER"
  printf '%s\n' "$rd" | grep -q '\[!\[License\]' || out="$out;no-license"
  if [ "$3" = true ]; then
    # the exemption's badge block has no codecov badge
    out="$out (exempt)"
  else
    printf '%s\n' "$rd" | grep -q "codecov.io/gh/$ORG/" || out="$out;no-oss-codecov"
  fi
  echo "$out"
}

check_ci() { # repo branch
  local out
  out=$(gh run list --repo "$ORG/$1" --branch "$2" --workflow php.yml --limit 1 --json conclusion,status,headSha \
    --jq '.[0] | if . == null then "none" else "\(.status)/\(.conclusion // "-")@\(.headSha[0:7])" end' 2>/dev/null) || out=ERROR
  echo "${out:-none}"
}

check_ruleset() { # repo branch
  local rules checks rid byp
  rules=$(gh_get "repos/$ORG/$1/rules/branches/$2" --jq '[.[].type] | unique | join(",")') || { echo ERROR; return; }
  checks=$(gh_get "repos/$ORG/$1/rules/branches/$2" --jq '[.[] | select(.type=="required_status_checks") | .parameters.required_status_checks[].context] | join("+")') || { echo ERROR; return; }
  rid=$(gh_get "repos/$ORG/$1/rulesets" --jq '[.[] | select(.name=="protect-default-branch") | .id][0] // empty') || { echo ERROR; return; }
  if [ -z "$rid" ]; then
    byp="NONE"
  else
    byp=$(gh_get "repos/$ORG/$1/rulesets/$rid" --jq '"\(.enforcement)/\([.bypass_actors[] | "\(.actor_type):\(.bypass_mode)"] | join(","))"') || byp=ERROR
  fi
  echo "$byp|$rules|$checks"
}

check_classic() { # repo branch
  local rc
  gh_get "repos/$ORG/$1/branches/$2/protection" --silent >/dev/null; rc=$?
  case $rc in 0) echo PRESENT ;; 4) echo none ;; *) echo ERROR ;; esac
}

check_dead_hooks() { # repo
  # Hook URLs never reach the shell: only the count leaves jq.
  gh_get "repos/$ORG/$1/hooks" --jq "$JQ_HOOK_DEFS"' [.[] | select(dead_hook)] | length' || echo ERROR
}

check_lock() { # repo branch
  local rc out gi
  gh_get "repos/$ORG/$1/contents/composer.lock?ref=$2" --silent >/dev/null; rc=$?
  case $rc in 0) out=COMMITTED ;; 4) out=none ;; *) out=ERROR ;; esac
  gi=$(gh_raw "$1" .gitignore "$2") || gi=""
  printf '%s\n' "$gi" | grep -qx '/*composer.lock' || out="$out;not-ignored"
  echo "$out"
}

audit_repo() { # name ecosystem branch exempt additions
  local repo=$1 b=$3 ex=$4 adds=$5 live bcol
  if [ "$2" != php ]; then
    printf '%s\t%s\tskipped (ecosystem %s has no audit yet)\n' "$repo" "$b" "$2"
    return
  fi
  live=$(gh_get "repos/$ORG/$repo" --jq .default_branch) || live=""
  bcol=$b
  if [ -z "$live" ]; then bcol="$b(ERROR)"
  elif [ "$live" != "$b" ]; then bcol="$live(repos.yml:$b)"; b=$live; fi

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$repo" "$bcol" \
    "$(check_php_yml "$repo" "$b" "$ex" "$adds")" \
    "$(check_other_workflows "$repo" "$b")" \
    "$(check_codecov "$repo" "$b" "$ex")" \
    "$(check_fixer "$repo" "$b" "$ex")" \
    "$(check_leftovers "$repo" "$b")" \
    "$(check_composer "$repo" "$b" "$ex")" \
    "$(check_readme "$repo" "$b" "$ex")" \
    "$(check_ci "$repo" "$b")" \
    "$(check_ruleset "$repo" "$b")" \
    "$(check_classic "$repo" "$b")" \
    "$(check_dead_hooks "$repo")" \
    "$(check_lock "$repo" "$b")"
}

if [ $# -gt 0 ]; then
  entries=""
  for r in "$@"; do
    e=$(repo_entry "$r") || die "$r is not in repos.yml"
    entries="$entries$e"$'\n'
  done
else
  entries=$(repos_tsv) || die "can't read repos.yml"
fi

printf 'repo\tbranch\tphp_yml\tother_workflows\tcodecov_yml\tfixer_cfg\tleftovers\tcomposer\treadme\tci_master\truleset\tclassic\tdead_hooks\tlock\n'

while IFS=$'\t' read -r name eco branch exempt adds; do
  [ -n "$name" ] || continue
  row=$(audit_repo "$name" "$eco" "$branch" "$exempt" "$adds")
  printf '%s\n' "$row"
  case $row in *ERROR*) errors=$((errors + 1)) ;; esac
done <<EOF
$entries
EOF

[ "$errors" -eq 0 ] || { echo "audit: $errors repo(s) with ERROR cells" >&2; exit 2; }
