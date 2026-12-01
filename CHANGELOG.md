# Changelog

Each entry records what changed and the decision behind it.

## PHP standard

### v2.2 (2026-12-01)

**Decision:** stop committing `composer.lock` in packages, and let CI resolve dependencies fresh. Under v2 and v2.1, several repos needed lock-only bumps just to clear security advisories in locked dev or transitive dependencies.

- `composer.lock` is no longer committed, and `/composer.lock` is listed in `.gitignore`.
- CI resolves dependencies fresh with `composer update`. `config.platform.php` stays `8.4.1`, so CI resolves the same set a PHP 8.4 user gets.
- CI caches Composer's download directory, keyed on `composer.json`, instead of `vendor/` keyed on the lock.
- The validate step is renamed `Validate composer.json`.
- The `yii2-asset-free` exemption also gets these lock rules.

### v2.1 (2026-12-01)

**Decisions:** allow small, documented additions to `php.yml` for repos with real extra CI needs (integration tests against Postgres, PHPStan). Use rulesets only and remove classic branch protection. Add a `codecov.yml` with an informational patch status, so a reformatting commit doesn't turn a PR's checks red.

- Documented `php.yml` additions are allowed: a `services:`/`env:` block for integration tests, an `extensions:` input on `Install PHP`, and a `Run PHPStan` step for repos that already use PHPStan. Each one must be listed in the PR body and in the exceptions list.
- New reference file `codecov.yml`, which makes `codecov/patch` informational. It is export-ignored in `.gitattributes`.
- Classic branch protection is removed everywhere. The `protect-default-branch` ruleset is the only branch protection (see `github/POLICY.md`).
- Follow-up: `.gitignore` also lists `.phpunit.result.cache` and `.phpunit.cache/`, so PHPUnit cache files are never committed.

### v2 (2026-12-01)

**Decisions:** use one lint style, PER-CS 3.0, in every repo. Add a License badge to the standard badge set. Require a PHPUnit version without the known advisory.

- Lint moves from PHPCS (PSR-2) to PHP-CS-Fixer with the `@PER-CS3x0` rule set, because PHPCS has no PER-CS standard. The lint step is renamed `Run PHP-CS-Fixer (PER-CS 3.0)`. A new reference file `.php-cs-fixer.dist.php` replaces `phpcs.xml`.
- Composer scripts become exactly `lint`, `fix`, `test` and `cover`, and `phpcbf` is removed.
- Each repo gets a one-time, formatting-only `style: apply PER-CS 3.0` commit.
- The README badge block grows to 5 badges, with License added.
- PHPUnit is locked at 13.4.4 or later.
- `yii2-asset-free` is exempt from the parts of the standard it can't run, because it is a metapackage with no `src/` or `tests/`. It gets only the cosmetic changes.

### v1 (2026-12-01)

**Decisions:** after moving the packages into the organization, give every repo the same CI workflow on GitHub Actions. Retire the Travis CI and Scrutinizer integrations. Require only the Ubuntu jobs; macOS checks are no longer required.

- One workflow, `.github/workflows/php.yml` (`Test & Lint`), with a PHP 8.4/8.5 matrix on `ubuntu-latest`. The required checks are `PHP 8.4 Test on ubuntu-latest` and `PHP 8.5 Test on ubuntu-latest`. Other test or lint workflows are removed.
- PHPCS (PSR-2) lint, PHPUnit 13 with Clover coverage uploaded to Codecov, and `"php": ">=8.4"` with `config.platform.php` at `8.4.1`.
- A 4-badge README block: Latest Stable Version, Total Downloads, Test & Lint, codecov.
- `.travis.yml`, `.scrutinizer.yml` and `.styleci.yml` are deleted, along with the Travis CI and Scrutinizer webhooks.
- `composer.lock` is committed.
