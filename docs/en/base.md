# Base images (cli / zts)

Base images compile PHP and install common extensions. Extension images (`swoole` / `swow` / `thread`)
are built `FROM` the matching tags here, so **the base layer comes first**.

## Tag forms

| Form | Example | Points to |
| --- | --- | --- |
| Full PHP version + variant + suite | `8.5.13-cli-trixie` | Exact version |
| Short PHP version + variant + suite | `8.5-cli-trixie` | Latest patch of 8.5 |
| Short PHP version + variant | `8.5-cli` | Default suite (trixie) |
| Suite only | `8.5-trixie`, `8.5` | Default variant (cli) |
| Global aliases | `8`, `latest` | Latest stable PHP (8.6) |
| Alpine shorthand | `8.5-cli-alpine` | Latest alpine suite (currently alpine3.25) |

::: warning ghcr only
`cli` / `zts` are not pushed to Aliyun ACR. Use `ghcr.io/era-cloud/php:<tag>`.
:::

## What's included

- PHP itself (CLI / ZTS), with `opcache` enabled by default (built in on 8.5+)
- Common extensions: `bcmath bz2 calendar exif ffi gd gettext intl mysqli pcntl pdo_mysql pdo_pgsql
  shmop soap sockets sysvmsg sysvsem sysvshm tidy zip`
- Common third-party extensions: `ds`, `igbinary`, `msgpack`, `redis` (versions pinned in `extensions.json`)
- composer (Aliyun registry mirror)
- Default ini tweaks: `Asia/Shanghai`, raised upload/memory limits

::: tip Version tracing
Every image carries OCI labels so you can inspect extension versions directly:

```bash
docker inspect --format '{{json .Config.Labels}}' ghcr.io/era-cloud/php:8.5-cli-trixie | jq .
```

Available labels: `cn.era-cloud.layer`, `cn.era-cloud.ext.<name>` (`msgpack` / `igbinary` / `ext-ds` / `phpredis`).
:::

## Support matrix

| PHP | cli | zts | Releases |
| --- | --- | --- | --- |
| 8.6 | ✅ | ✅ | trixie / bookworm / alpine3.25 / alpine3.24 |
| 8.5 | ✅ | ✅ | Same as above |
| 8.4 | ✅ | ✅ | Same as above |
| 8.3 | ✅ | ✅ | Same as above |
| 8.2 | ✅ | ✅ | Same as above |

8.6 provides `cli` / `zts` and the extension variant `swow` (upstream swow v2.2.0 supports PHP 8.6); `swoole` / `thread` do not yet support 8.6. The `swow-rc` track is paused while `rc.ref` and `stable.ref` point to the same commit and returns when upstream develop HEAD moves ahead.

## Tag list

The "Based on" column shows the official parent image (`debian:<suite>-slim` or `alpine:<ver>`).

<TagTable layer="base" />
