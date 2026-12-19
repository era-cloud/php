# All tags index

Data comes from the full ghcr package version list (including historical tags that are no longer built),
merged with `versions.json` / `extensions.json` / `.image-metrics.json` / `.scan-results.json` from this repo.

### Every row resolves to a concrete image

Alias tags such as `8`, `latest`, `cli`, or `swoole` are resolved directly in the table to the image they **actually point to**:

```
tag: 8
PHP version: 8.6.0      Variant: cli      suite: trixie
→ 8.6.0-cli-trixie   (the small line below the tag shows the resolved image)
```

In other words, `docker pull era-cloud/php:8` pulls **PHP 8.6.0, cli variant, trixie base**.
Every incomplete tag (missing PHP patch, variant, or suite) shows this resolved line.

- **Archived**: tags still present in the registry whose target image combination is no longer built (for example old PHP patch versions)
- Checking "Include archived tags" loads the archived dataset on demand (not loaded by default, so the first page is faster)
- 200 rows per page with pagination at the bottom; changing filters returns to page 1 automatically

<TagTable />

::: tip About the security columns
**C** = CRITICAL count, **H** = HIGH count (source: Trivy scan; ignore policy lives in `rego-policy.rego`).
Hover over the numbers to see CVE IDs. "Critical/High only" filters quickly.
:::

::: tip About size and build time
- **Content size**: bytes of the expanded container filesystem (`docker export`, ≈ actual disk usage)
- **Download**: total compressed layer size in the registry manifest (bytes actually downloaded)

Content size is **smaller** than `docker images` shows (the latter sums layers, including files deleted in later layers).
Both cover linux/amd64 only. Newly published images without a measurement yet show `—`.
:::

::: tip About the "Based on" column
- Base image rows show the official parent image: `debian:trixie-slim` / `alpine:3.25`
- Extension image rows show the base tag they `FROM`: e.g. `8.5-cli-trixie`, `8.5-zts-trixie`
:::
