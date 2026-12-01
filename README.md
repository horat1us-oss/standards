# horat1us-oss standards

The written standards for the packages in the [horat1us-oss](https://github.com/horat1us-oss) organization, plus the scripts that check the repos against them.

The repo holds three kinds of things:

- **Standards**: what every package repo of an ecosystem must look like (CI workflow, lint, `composer.json`, README badges, and so on), with reference files to copy.
- **Inventory**: `repos.yml`, the list of repos the standards apply to, with each repo's documented exceptions stored as data.
- **Tooling**: shell scripts that audit the repos and keep the GitHub settings (rulesets, webhooks) in line with the policy.

## Layout

| Path | What it is |
|---|---|
| `repos.yml` | Every repo covered by a standard: ecosystem, default branch, and exceptions |
| `php/STANDARD.md` | The PHP package standard (current version: v2.2) |
| `php/exceptions.md` | Documented exceptions to the PHP standard, one row per repo |
| `php/templates/` | Reference files, copied byte for byte into package repos |
| `github/POLICY.md` | Org-wide GitHub settings: rulesets, required checks, webhooks |
| `github/rulesets/` | Ruleset definitions, as JSON accepted by the GitHub rulesets API |
| `scripts/` | `audit.sh` (read-only audit), `apply-ruleset.sh` (dry run by default), `check-hooks.sh` (read-only) |
| `npm/` | Placeholder for the npm standard, which comes later |
| `CHANGELOG.md` | Version history of each standard, with the decision behind each change |

## Applying a standard to a repo

1. Add the repo to `repos.yml` with its ecosystem and default branch.
2. Open one PR in the package repo that brings it in line with the ecosystem's `STANDARD.md`, copying files from its `templates/` folder.
   If the repo truly needs something the standard doesn't allow, keep the difference as small as possible, list it in the PR body, and record it in both `php/exceptions.md` and the repo's `repos.yml` entry.
3. Apply the GitHub policy: run `scripts/apply-ruleset.sh <repo>` to see what would change, then rerun it with `--apply`. Run `scripts/check-hooks.sh <repo>` to check for dead CI webhooks.
4. Once the PR is merged, run `scripts/audit.sh`. Each cell of the repo's row should read `identical`, `ok`, `ok (documented)` or `exempt`, or show no finding.

The scripts need an authenticated [`gh`](https://cli.github.com/) and `jq`. [`yq`](https://github.com/mikefarah/yq) is used when it is installed; without it, a small built-in parser reads `repos.yml`.

## Versioning

Each ecosystem's standard is versioned on its own, as `vMAJOR.MINOR`, and its `STANDARD.md` title shows the current version.

- **Major** (v1 → v2): a change that every repo has to adopt and that replaces tooling, such as the lint tool or the badge set.
- **Minor** (v2 → v2.1): a refinement, such as a new reference file or a newly allowed exception, or a smaller change rolled out to all repos.

Every change to a standard gets a `CHANGELOG.md` entry that records the decision behind it. Templates are only ever changed together with the matching `STANDARD.md` change and CHANGELOG entry.
