# Exceptions to the PHP standard

Every difference from [`STANDARD.md`](STANDARD.md) that a repo is allowed to keep is listed here, and stored as data in [`repos.yml`](../repos.yml) so that `scripts/audit.sh` reports it as `ok (documented)` or `exempt`, not as a finding.

## Default branch `main`

The workflow's `branches: [ master ]` becomes `[ main ]`. This is always allowed and needs no row below. The audit takes the branch from `default_branch` in `repos.yml`.

| Repo | `repos.yml` |
|---|---|
| yii2-configurator | `default_branch: main` |
| yii2-url-validator | `default_branch: main` |

## Documented `php.yml` additions (v2.1)

These are allowed only in the forms listed in STANDARD §1. Each one is also listed in the PR body that introduced it.

| Repo | Documented additions | `php_yml_additions` | Why |
|---|---|---|---|
| yii2-configurator | job-level `postgres` service; job-level `env:` with `DB_DSN`, `DB_USER`, `DB_PASSWORD`; `extensions: pdo, pdo_pgsql` on `Install PHP`; `Run PHPStan` step | `[postgres-service, db-env, pdo_pgsql, phpstan]` | Integration tests run against Postgres; the repo already used PHPStan |
| yii2-model-schema | `Run PHPStan` step | `[phpstan]` | The repo already used PHPStan |

Allowed `php_yml_additions` values:

| Value | Addition |
|---|---|
| `postgres-service` | a job-level `services:` block |
| `db-env` | a job- or step-level `env:` block |
| `pdo_pgsql` | an `extensions:` input on the `Install PHP` step |
| `phpstan` | a `Run PHPStan` step directly after the lint step, running `composer run-script analyse` |

## Exempt repos

| Repo | `repos.yml` | Why |
|---|---|---|
| yii2-asset-free | `exempt: true` | A composer `replace` metapackage with no `src/` or `tests/`; `test.sh` is its only test. It follows only the [exemption](STANDARD.md#exemption-yii2-asset-free) in STANDARD.md. |

## Adding an exception

1. Make the difference as small as STANDARD §1 allows, and list it in the package repo's PR body under "Documented additions".
2. Add a row above, and the matching key to the repo's entry in `repos.yml`.
3. If no existing `php_yml_additions` value fits, it's a change to the standard: update STANDARD.md, add a CHANGELOG entry, and teach `scripts/audit.sh` the new value.
