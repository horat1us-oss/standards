# GitHub policy for horat1us-oss package repos

This applies to every repo in [`repos.yml`](../repos.yml).

## Branch protection: rulesets only

- Each repo has exactly one branch ruleset, `protect-default-branch`, defined in [`rulesets/protect-default-branch.json`](rulesets/protect-default-branch.json). It targets `~DEFAULT_BRANCH`, so the same file works for `master` and `main` repos.
- There is **no classic branch protection** (Settings → Branches). If a repo has any, remove it, so the ruleset is the only source of truth. `scripts/audit.sh` reports it in the `classic` column.
- The ruleset is `active` and has these rules:

| Rule | Setting |
|---|---|
| `pull_request` | 1 approving review; stale reviews dismissed on push; merge, squash and rebase allowed |
| `required_status_checks` | `PHP 8.4 Test on ubuntu-latest` and `PHP 8.5 Test on ubuntu-latest`, both from GitHub Actions (`integration_id` 15368); branches don't have to be up to date |
| `non_fast_forward` | no force-pushes to the default branch |
| `deletion` | the default branch can't be deleted |

## Required checks

The required checks are the two matrix jobs of the PHP standard's workflow (`php/templates/.github/workflows/php.yml`). Their names come from its job `name:`, which is why STANDARD.md forbids changing that name or the matrix. `integration_id` 15368 is the GitHub Actions app, so a status with the same name from any other source doesn't satisfy the rule.

## Bypass: admins, through a PR only

The only bypass actor is `OrganizationAdmin`, with `bypass_mode: pull_request`. An org admin can merge a PR without the required review or checks, for example a fix for a broken CI. They still can't push directly to the default branch, force-push it or delete it. No other user, team or app can bypass the ruleset.

## Webhooks

- No Travis CI or Scrutinizer webhooks. Those services are retired for these repos, so their hooks are delivered nowhere useful and must be deleted. `scripts/check-hooks.sh` flags them and `scripts/audit.sh` counts them in the `dead_hooks` column.
- Any other hook is reviewed case by case before it is changed or removed.
- Hook URLs can carry credentials. Tools in this repo print a hook's host only, and masked, never its full URL.

## Tooling

| Script | What it does |
|---|---|
| `scripts/apply-ruleset.sh <repo>\|--all` | Compares the live ruleset with the JSON and prints `create`, `update` or `no-change`. It changes something only when run with `--apply`. |
| `scripts/check-hooks.sh <repo>\|--all` | Read-only. Lists each repo's hooks with masked hosts and flags Travis CI and Scrutinizer. |
| `scripts/audit.sh` | Read-only. Its `ruleset`, `classic` and `dead_hooks` columns check this policy. |

## Changing the ruleset

Change the JSON in a PR here first. After it merges, run `scripts/apply-ruleset.sh --all` and review the dry run, then rerun it with `--apply`. To export a live ruleset in the same form, drop the read-only fields `id`, `node_id`, `source`, `source_type`, `_links`, `created_at`, `updated_at` and `current_user_can_bypass`.
