# Extension images (swoole / swow / thread)

Extension images only compile the extension itself; PHP and common extensions are inherited from the base image:

```
FROM ghcr.io/era-cloud/php:<php>-<cli|zts>-<suite>
```

| Variant | Base variant | Notes |
| --- | --- | --- |
| `swoole` | `cli` | swoole stable (curl / cares / brotli / pgsql / sqlite) |
| `thread` | `zts` | Same swoole, with `--enable-swoole-thread` (ZTS) |
| `swow` | `cli` | swow stable |
| `swoole-rc` | `cli` | swoole pre-release track |
| `swow-rc` | `cli` | swow pre-release track (generated only when different from stable; paused now) |

::: info Pre-release version policy
`swoole-rc` uses the latest pre-release from the swoole repository. For `swow-rc`, the **version number** comes from a
pre-release tag in the core `swow/swow` repo, while the actual installed code is `swow-extension` develop HEAD (alpha can
change daily, so the repo only opens an issue for alpha-level changes and does not adopt them automatically). When the
`swow-rc` ref equals stable (currently both are the v2.2.0 commit `0f736c3e`), the `swow-rc` variants are paused and
return automatically once upstream develop HEAD moves ahead.
:::

## Tag syntax

Using PHP 8.5 + swoole 6.2.6 as an example:

```bash
# Track-level (no PHP version; latest available PHP + latest alpine)
swoole                 # latest available: php 8.5 + swoole 6.2.6 + alpine3.25
swoole-6               # extension major
swoole-6.2             # extension major.minor
swoole-6.2.6           # full extension version

# Short PHP version + extension
8.5-swoole
8.5-swoole-6.2
8.5-swoole-6.2.6

# Add a suite
8.5-swoole-6.2-trixie
8.5-swoole-6.2.6-alpine3.25

# Full PHP version + full extension version (most precise)
8.5.13-swoole-6.2.6
8.5.13-swoole-6.2.6-trixie
```

Pre-release tracks follow the same structure, but only down to `major.minor` (full rc numbers such as `6.3.0-rc2` live in labels only):

```bash
swoole-rc       swoole-6-rc       swoole-6.3-rc
8.5-swoole-rc   8.5-swoole-6.3-rc
```

## Checking extension versions

```bash
docker inspect --format '{{json .Config.Labels}}' ghcr.io/era-cloud/php:8.5-swoole-trixie \
  | jq -r '."cn.era-cloud.base", ."cn.era-cloud.ext.swoole"'
```

This prints which base tag the layer was built from, along with the installed extension version.

Each extension variant only writes the label for the extension it actually installs:
`swoole` / `thread` → `cn.era-cloud.ext.swoole`, `swoole-rc` → `cn.era-cloud.ext.swoole-rc`,
`swow` → `cn.era-cloud.ext.swow`, `swow-rc` → `cn.era-cloud.ext.swow-rc`.

## Support matrix

| PHP | swoole | swoole-rc | swow | swow-rc | thread |
| --- | --- | --- | --- | --- | --- |
| 8.6 | — | — | ✅ | — | — |
| 8.5 | ✅ | ✅ | ✅ | — | ✅ |
| 8.4 | ✅ | ✅ | ✅ | — | ✅ |
| 8.3 | ✅ | ✅ | ✅ | — | ✅ |
| 8.2 | ✅ | ✅ | ✅ | — | ✅ |

## Tag list

The "Based on" column shows the base tag this layer `FROM`s (`thread` uses `zts`, others use `cli`).

<TagTable layer="ext" />
