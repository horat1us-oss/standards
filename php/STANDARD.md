# PHP standard for horat1us-oss packages

The reference files are in [`php/templates/`](templates/). Documented exceptions are listed in [`exceptions.md`](exceptions.md) and stored as data in [`repos.yml`](../repos.yml).

## 1. Workflow: `.github/workflows/php.yml`
- It is a byte-for-byte copy of [`php/templates/.github/workflows/php.yml`](templates/.github/workflows/php.yml). Its lint step is named `Run PHP-CS-Fixer (PER-CS 3.0)`.
- One difference is always allowed: `branches: [ master ]` becomes `[ main ]` in repos whose default branch is `main` (`yii2-configurator`, `yii2-url-validator`).
- **Documented additions** are allowed only where the repo's tests or existing tooling truly need them. Use the smallest form possible, and never change the workflow name, the job `name:`, the matrix, or any standard step. Allowed additions:
  1. a job-level `services:` block (e.g. `postgres`) and a job- or step-level `env:` block (e.g. `DB_DSN`) for integration tests
  2. an `extensions:` input on the existing `Install PHP` step (e.g. `pdo, pdo_pgsql`)
  3. one extra step named `Run PHPStan` directly after the lint step, running `composer run-script analyse`, for repos that use PHPStan. In that case `analyse` is a fifth allowed composer script, and `phpstan/phpstan` plus `phpstan.neon(.dist)` are allowed.
- Every addition must be listed in the PR body under "Documented additions", in the repo's row in [`exceptions.md`](exceptions.md), and in the repo's `php_yml_additions` in [`repos.yml`](../repos.yml).
- No other workflow runs tests or lint (`ci.yml`, `tests.yml`, …). Dependabot and auto-merge workflows are allowed.
- The required checks are `PHP 8.4 Test on ubuntu-latest` and `PHP 8.5 Test on ubuntu-latest`.

## 2. Lint: PER-CS 3.0 via PHP-CS-Fixer
- PHPCS has no PER-CS standard, so the lint tool is PHP-CS-Fixer with the `@PER-CS3x0` rule set. `@PER-CS3.0` is the deprecated alias of the same rules; don't use it.
- `.php-cs-fixer.dist.php` is copied from [`php/templates/`](templates/.php-cs-fixer.dist.php). Keep the `src` and `tests` finder paths, adjusted only if the repo lints other directories, or lacks one of them.
- PHPCS is not used: no `squizlabs/php_codesniffer` in require-dev, and no `phpcs.xml` / `phpcs.xml.dist` / `.phpcs.xml`.
- `.php-cs-fixer.cache` is listed in `.gitignore`, and `/.php-cs-fixer.dist.php export-ignore` in `.gitattributes`.
- `src/` and `tests/` pass `composer run-script lint`. When bringing a repo in line, run `composer run-script fix` and commit the result as its own commit, `style: apply PER-CS 3.0`.
  - It must be formatting only: whitespace, casts, braces, blank lines, imports order and so on.
  - If the fixer changes anything that could alter behaviour, revert that hunk and report it. Watch for strict types, yoda conditions, removed code, or anything from a `:risky` set (none should be active).
- On local PHP 8.6, run it with the env var `PHP_CS_FIXER_IGNORE_ENV=1`. Don't put `setUnsupportedPhpVersionAllowed` in the committed config.

## 3. `composer.json`
- `"php": ">=8.4"`. `"name"` is never changed.
- require-dev contains `phpunit/phpunit` `^13.4` and `friendsofphp/php-cs-fixer` `^3.95`.
  - yii2 packages also need `horat1us/yii2-asset-free` `^1.0.1`, plus `yiisoft/yii2` `^2.0.53` in require.
  - Any other dev deps the tests need are allowed, at versions that support 8.4.
- The scripts are exactly these four, keeping the repo's existing `./vendor/bin/` prefix style:
  - `"lint": "php-cs-fixer check --diff"`
  - `"fix": "php-cs-fixer fix"`
  - `"test": "phpunit"`
  - `"cover": "phpunit --coverage-clover=coverage.xml"`

  No other scripts (such as `phpcbf` or `cover-xml`-style duplicates), except `analyse` where §1 allows it.
- `config.platform.php` is `8.4.1`, and `sort-packages` is true. yii2 packages also allow the `yiisoft/yii2-composer` plugin.
- `composer validate` passes.
- [`php/templates/composer.json`](templates/composer.json) and [`php/templates/composer.yii2.json`](templates/composer.yii2.json) are a plain and a yii2 package that follow this section.
- **Lock files:** `composer.lock` is not committed, and is listed in `.gitignore`. With `config.platform.php` at `8.4.1`, CI resolves the set a PHP 8.4 user gets.

## 4. `phpunit.xml`
- It uses the PHPUnit 13 schema, in the style of [`php/templates/phpunit.xml`](templates/phpunit.xml): a testsuite on `./tests`, and `<source>` including `src`.
- Repo-specific bootstrap files, cacheDirectory and env/ini settings are allowed.

## 5. README badges
This block (also in [`php/templates/README-badges.md`](templates/README-badges.md)) sits directly under the H1 title, in this order, with `<repo>`, `<package>` and `<branch>` filled in:

```
[![Latest Stable Version](https://poser.pugx.org/<package>/version)](https://packagist.org/packages/<package>)
[![Total Downloads](https://poser.pugx.org/<package>/downloads)](https://packagist.org/packages/<package>)
[![Test & Lint](https://github.com/horat1us-oss/<repo>/actions/workflows/php.yml/badge.svg?branch=<branch>)](https://github.com/horat1us-oss/<repo>/actions/workflows/php.yml)
[![codecov](https://codecov.io/gh/horat1us-oss/<repo>/branch/<branch>/graph/badge.svg)](https://codecov.io/gh/horat1us-oss/<repo>)
[![License](https://poser.pugx.org/<package>/license)](https://packagist.org/packages/<package>)
```

- Exactly these 5 badges, no others (no Travis, Scrutinizer, StyleCI, other GitHub Actions badges, Latest Unstable Version, and so on).
- A stated PHP version line reads "PHP 8.4, PHP 8.5". Other README content is up to the repo.

## 5b. `codecov.yml`
- [`php/templates/codecov.yml`](templates/codecov.yml) is copied to the repo root byte for byte. It makes the `codecov/patch` status informational, so a reformat never shows a red patch check.
- `/codecov.yml export-ignore` is listed in `.gitattributes`.

## 6. Not allowed
- `.travis.yml`, `.scrutinizer.yml`, `.styleci.yml`, and phpcs config files (`phpcs.xml`, `phpcs.xml.dist`, `.phpcs.xml`), or `.gitattributes` lines for them
- other workflows that run tests or lint (see §1)

## 7. `.gitattributes` and `.gitignore`
- `.gitattributes` export-ignores `/tests`, `/.github`, `/phpunit.xml`, `/.php-cs-fixer.dist.php` and `/codecov.yml`. Other lines are allowed. See [`php/templates/.gitattributes`](templates/.gitattributes).
- `.gitignore` contains `/composer.lock`, `.php-cs-fixer.cache`, `coverage.xml`, `.phpunit.result.cache` and `.phpunit.cache/`, as in [`php/templates/.gitignore`](templates/.gitignore). Other lines are allowed. PHPUnit cache files are never committed.

## Exemption: `yii2-asset-free`
Recorded as `exempt: true` in [`repos.yml`](../repos.yml) and listed in [`exceptions.md`](exceptions.md).

It's a composer `replace` metapackage with no `src/` or `tests/`; `test.sh` is its only test. It keeps its own workflow logic and follows only these rules:
- workflow `name: Test & Lint`, with the standard job names
- the badge block without codecov: Latest Stable, Downloads, Test & Lint, License
- the `.gitattributes` rules
- `composer.lock` is not committed (`/composer.lock` in `.gitignore`), and the validate step is named `Validate composer.json`
