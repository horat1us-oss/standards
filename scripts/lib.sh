#!/usr/bin/env bash
# Shared helpers for the scripts in this folder. Source it; don't run it.
# Works with the bash 3.2 that ships with macOS.
# shellcheck shell=bash

STANDARDS_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
REPOS_YML="$STANDARDS_ROOT/repos.yml"

die() {
  echo "error: $*" >&2
  exit 1
}

require_tools() {
  local t
  for t in "$@"; do
    command -v "$t" >/dev/null 2>&1 || die "$t is required but not installed"
  done
}

# --- repos.yml ---------------------------------------------------------------

# yq is used when installed (mikefarah/yq v4 or the jq-based python yq).
# Set STANDARDS_NO_YQ=1 to force the built-in parser.
use_yq() {
  [ -z "${STANDARDS_NO_YQ:-}" ] && command -v yq >/dev/null 2>&1
}

# Prints the org name from repos.yml.
repos_org() {
  if use_yq; then
    yq -r '.org' "$REPOS_YML"
  else
    awk '/^org:/ { sub(/^org:[[:space:]]*/, ""); sub(/[[:space:]]+#.*$/, ""); print; exit }' "$REPOS_YML"
  fi
}

# Prints one tab-separated line per repo:
#   name  ecosystem  default_branch  exempt(true|false)  php_yml_additions(comma-separated, or -)
repos_tsv() {
  if use_yq; then
    yq -r '.repos[] | [.name, .ecosystem, .default_branch, (.exempt // false), ((.php_yml_additions // ["-"]) | join(","))] | @tsv' "$REPOS_YML"
  else
    awk '
      function val(line) {
        sub(/^[^:]*:[[:space:]]*/, "", line)
        sub(/[[:space:]]+#.*$/, "", line)
        gsub(/^["\047]|["\047]$/, "", line)
        return line
      }
      function flush() {
        if (name != "") printf "%s\t%s\t%s\t%s\t%s\n", name, eco, br, ex, add
        name = ""; eco = ""; br = ""; ex = "false"; add = "-"
      }
      BEGIN { ex = "false"; add = "-" }
      /^repos:/ { inr = 1; next }
      /^[^[:space:]#]/ { if (inr) { flush(); inr = 0 } next }
      !inr { next }
      /^[[:space:]]*(#.*)?$/ { next }
      /^[[:space:]]*- name:/ { flush(); name = val($0); next }
      /^[[:space:]]+ecosystem:/ { eco = val($0); next }
      /^[[:space:]]+default_branch:/ { br = val($0); next }
      /^[[:space:]]+exempt:/ { ex = val($0); next }
      /^[[:space:]]+php_yml_additions:/ {
        a = val($0); gsub(/[][[:space:]]/, "", a); add = (a == "" ? "-" : a); next
      }
      { printf "repos.yml:%d: unsupported line (see the schema comment): %s\n", NR, $0 > "/dev/stderr"; bad = 1 }
      END { if (inr) flush(); exit bad }
    ' "$REPOS_YML"
  fi
}

# repo_entry <name>: prints the repos_tsv line for one repo; fails if the repo isn't listed.
repo_entry() {
  repos_tsv | awk -F '\t' -v n="$1" '$1 == n { print; found = 1 } END { exit !found }'
}

# --- gh helpers ----------------------------------------------------------------

GH_ERR_FILE=$(mktemp "${TMPDIR:-/tmp}/standards-gh.XXXXXX")
trap 'rm -f "$GH_ERR_FILE"' EXIT

# gh_get <endpoint> [gh api options...]
# Prints the response body on success and returns 0.
# Returns 4 on HTTP 404 and 1 on any other failure, printing nothing.
# (gh prints the error body to stdout on failure, so it must never be taken as content.)
gh_get() {
  local out rc
  out=$(gh api "$@" 2>"$GH_ERR_FILE")
  rc=$?
  if [ "$rc" -eq 0 ]; then
    printf '%s\n' "$out"
    return 0
  fi
  if grep -q 'HTTP 404' "$GH_ERR_FILE"; then
    return 4
  fi
  return 1
}

# gh_raw <repo> <path> <ref>: prints a file's raw content (same return codes as gh_get).
gh_raw() {
  gh_get "repos/$ORG/$1/contents/$2?ref=$3" -H 'Accept: application/vnd.github.raw'
}

# --- URL masking -------------------------------------------------------------

# A jq definition to use inside `gh api --jq`, so a hook URL never reaches the shell.
# masked_host turns "https://user:pw@hooks.example.com/abc?t=1" into "*.example.com":
# userinfo, port, path and query are dropped, and labels below the last two become "*".
# dead_hook is true for Travis CI and Scrutinizer hooks.
# shellcheck disable=SC2016,SC2034  # $h/$p are jq variables; used by the scripts that source this
JQ_HOOK_DEFS='
def hook_host: ((.config.url // "") | capture("^[A-Za-z][A-Za-z0-9+.-]*://([^@/?#]*@)?(?<h>[^/:?#]+)").h // "" | ascii_downcase);
def masked_host: hook_host as $h | ($h | split(".")) as $p
  | if $h == "" then "-" elif ($p | length) > 2 then (["*"] + $p[-2:]) | join(".") else $h end;
def dead_hook: hook_host | test("travis-ci|scrutinizer");
'
