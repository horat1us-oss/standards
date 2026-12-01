# npm standard

There is no npm standard yet; it comes later.

When it is written, it will follow the same layout as [`php/`](../php/): a versioned `STANDARD.md`, an `exceptions.md`, and reference files in `templates/`. Its repos will be added to [`repos.yml`](../repos.yml) with `ecosystem: npm`. Until then, `scripts/audit.sh` skips any repo with an ecosystem it has no audit for.
