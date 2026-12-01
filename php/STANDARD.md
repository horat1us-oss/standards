# PHP standard for horat1us-oss packages (v2.2)

The reference files are in [`php/templates/`](templates/). Documented exceptions are listed in [`exceptions.md`](exceptions.md) and stored as data in [`repos.yml`](../repos.yml). The decision behind each version is in [`CHANGELOG.md`](../CHANGELOG.md). In short:
- v2: PER-CS 3.0 lint, a License badge, and the PHPUnit lock bump
- v2.1: `codecov.yml`, and documented php.yml additions for repos with extra CI needs
- v2.2: `composer.lock` is no longer committed; CI resolves fresh with `composer update` and caches Composer's download dir

## 1. Workflow: `.github/workflows/php.yml`
- Copy [`php/templates/.github/workflows/php.yml`](templates/.github/workflows/php.yml) byte for byte. Its lint step is named `Run PHP-CS-Fixer (PER-CS 3.0)`.
- One difference is always allowed: `branches: [ master ]` becomes `[ main ]` in repos whose default branch is `main` (`yii2-configurator`, `yii2-url-validator`).
- **Documented additions (v2.1)** are allowed only where the repo's tests or existing tooling truly need them. Use the smallest form possible, and never change the workflow name, the job `name:`, the matrix, or any standard step. Allowed additions:
  1. a job-level `services:` block (e.g. `postgres`) and a job- or step-level `env:` block (e.g. `DB_DSN`) for integration tests
  2. an `extensions:` input on the existing `Install PHP` step (e.g. `pdo, pdo_pgsql`)
  3. one extra step named `Run PHPStan` directly after the lint step, running `composer run-script analyse`, for repos that already use PHPStan. In that case `analyse` is a fifth allowed composer script, and `phpstan/phpstan` plus `phpstan.neon(.dist)` stay.
- Every addition must be listed in the PR body under "Documented additions", in the repo's row in [`exceptions.md`](exceptions.md), and in the repo's `php_yml_additions` in [`repos.yml`](../repos.yml).
- Delete any other workflow file that runs tests or lint (`ci.yml`, `tests.yml`, …). Dependabot and auto-merge workflows stay; list them in the PR body.
- The required checks are `PHP 8.4 Test on ubuntu-latest` and `PHP 8.5 Test on ubuntu-latest`.

## 2. Lint: PER-CS 3.0 via PHP-CS-Fixer (replaces PHPCS)
- PHPCS has no PER-CS standard, so the lint tool is PHP-CS-Fixer with the `@PER-CS3x0` rule set. `@PER-CS3.0` is the deprecated alias of the same rules; don't use it.
- Add `.php-cs-fixer.dist.php`, copied from [`php/templates/`](templates/.php-cs-fixer.dist.php). Keep the `src` and `tests` finder paths, adjusted only if the repo lints other directories, or lacks one of them.
- Remove `squizlabs/php_codesniffer` from require-dev, and delete any `phpcs.xml` / `phpcs.xml.dist` / `.phpcs.xml`.
- Add `.php-cs-fixer.cache` to `.gitignore`. Add `/.php-cs-fixer.dist.php export-ignore` to `.gitattributes`.
- Run `composer run-script fix` once to reformat `src/` and `tests/`. Commit that formatting as its own commit, `style: apply PER-CS 3.0`.
  - It must be formatting only: whitespace, casts, braces, blank lines, imports order and so on.
  - If the fixer changes anything that could alter behaviour, revert that hunk and report it. Watch for strict types, yoda conditions, removed code, or anything from a `:risky` set (none should be active).
- On local PHP 8.6, run it with the env var `PHP_CS_FIXER_IGNORE_ENV=1`. Don't put `setUnsupportedPhpVersionAllowed` in the committed config.

## 3. `composer.json`
- `"php": ">=8.4"`. `"name"` is never changed.
- require-dev contains `phpunit/phpunit` `^13.4` and `friendsofphp/php-cs-fixer` `^3.95`.
  - yii2 packages also need `horat1us/yii2-asset-free` `^1.0.1`, plus `yiisoft/yii2` `^2.0.53` in require.
  - Keep any other dev deps the tests need, bumped to versions that support 8.4.
- The scripts are exactly these four, keeping the repo's existing `./vendor/bin/` prefix style:
  - `"lint": "php-cs-fixer check --diff"`
  - `"fix": "php-cs-fixer fix"`
  - `"test": "phpunit"`
  - `"cover": "phpunit --coverage-clover=coverage.xml"`

  The old `phpcbf` script is removed (replaced by `fix`), and so are `cover-xml`-style duplicates.
- `config.platform.php` is `8.4.1`, and `sort-packages` is true. yii2 packages also allow the `yiisoft/yii2-composer` plugin.
- `composer validate` passes.
- [`php/templates/composer.json`](templates/composer.json) and [`php/templates/composer.yii2.json`](templates/composer.yii2.json) show the layout of a plain and a yii2 package. Their `require-dev` and `scripts` predate v2 (they still list PHPCS), so where they differ from this section, this section wins.
- **Lock files (v2.2):** don't commit `composer.lock`. It is listed in `.gitignore`. `config.platform.php` stays `8.4.1`, so CI resolves the set a PHP 8.4 user gets.

## 4. `phpunit.xml`
- Use the PHPUnit 13 schema, in the style of [`php/templates/phpunit.xml`](templates/phpunit.xml): a testsuite on `./tests`, and `<source>` including `src`.
- Keep any repo-specific bootstrap file, cacheDirectory and env/ini settings.

## 5. README badges
Put this block (also in [`php/templates/README-badges.md`](templates/README-badges.md)) directly under the H1 title, in this order. Replace `<repo>`, `<package>` and `<branch>`:

```
[![Latest Stable Version](https://poser.pugx.org/<package>/version)](https://packagist.org/packages/<package>)
[![Total Downloads](https://poser.pugx.org/<package>/downloads)](https://packagist.org/packages/<package>)
[![Test & Lint](https://github.com/horat1us-oss/<repo>/actions/workflows/php.yml/badge.svg?branch=<branch>)](https://github.com/horat1us-oss/<repo>/actions/workflows/php.yml)
[![codecov](https://codecov.io/gh/horat1us-oss/<repo>/branch/<branch>/graph/badge.svg)](https://codecov.io/gh/horat1us-oss/<repo>)
[![License](https://poser.pugx.org/<package>/license)](https://packagist.org/packages/<package>)
```

- These are exactly 5 badges. Remove every other badge: Travis, Scrutinizer, StyleCI, old GitHub Actions badges, Latest Unstable Version, and so on.
- Don't change other README content, except a stated PHP version line, which becomes "PHP 8.4, PHP 8.5".

## 5b. `codecov.yml` (v2.1)
- Copy [`php/templates/codecov.yml`](templates/codecov.yml) to the repo root byte for byte. It makes the `codecov/patch` status informational, so a reformat never shows a red patch check.
- Add `/codecov.yml export-ignore` to `.gitattributes`.

## 6. Leftovers to remove
- `.travis.yml`, `.scrutinizer.yml`, `.styleci.yml`, and the phpcs config files
- the corresponding lines in `.gitattributes`
- `.gitattributes` export-ignores `/tests`, `/.github`, `/phpunit.xml` and `/.php-cs-fixer.dist.php` (and `/codecov.yml`, see 5b). Keep existing lines. [`php/templates/.gitattributes`](templates/.gitattributes) predates the PHP-CS-Fixer and codecov lines; add the lines it lacks.
- `.gitignore` contains `/composer.lock`, `.php-cs-fixer.cache`, `coverage.xml`, `.phpunit.result.cache` and `.phpunit.cache/`. Keep existing lines. Never commit PHPUnit cache files.

## Exemption: `yii2-asset-free`
Recorded as `exempt: true` in [`repos.yml`](../repos.yml) and listed in [`exceptions.md`](exceptions.md).

It's a composer `replace` metapackage with no `src/` or `tests/`; `test.sh` is its only test. Keep its workflow logic. Apply only these changes:
- workflow `name: Test & Lint`, with the job names unchanged
- the badge block without codecov: Latest Stable, Downloads, Test & Lint, License
- the `.gitattributes` fixes
- v2.2: no committed `composer.lock` (`/composer.lock` in `.gitignore`), and the validate step is named `Validate composer.json`
