<script setup>
import { ref, onMounted } from 'vue'
import { withBase } from 'vitepress'

const s = ref(null)
const err = ref('')
onMounted(async () => {
  try {
    const res = await fetch(withBase('/data/summary.json'), { cache: 'no-cache' })
    if (!res.ok) throw new Error(`HTTP ${res.status}`)
    s.value = await res.json()
  } catch (e) {
    err.value = String(e && e.message ? e.message : e)
  }
})
</script>

# era-cloud PHP Images

Docker images for PHP runtimes with swoole / swow extensions, published to two registries:

- `ghcr.io/era-cloud/php` (primary, zstd compression)
- Aliyun ACR (extension variants only)

## 30-second pick

| I want | Use this tag |
| --- | --- |
| Plain PHP (base image, common extensions included) | `8.5-cli-trixie` |
| Plain PHP + ZTS | `8.5-zts-trixie` |
| swoole (stable) | `8.5-swoole-trixie` |
| swoole + thread mode | `8.5-thread-trixie` |
| Try swoole pre-release | `8.5-swoole-rc-trixie` |
| swow | `8.5-swow-trixie` |
| Pin an extension version | `8.5-swoole-6.2.6-trixie` |
| No PHP version preference, latest available | `swoole` / `swow` / `thread` |

::: warning ACR provides extension variants only
Aliyun ACR only mirrors `swoole` / `swow` / `thread` and their rc tracks. **Base images `cli` / `zts` are available on ghcr only**
(any cli/zts tags left on ACR are frozen; do not use them).
:::

::: tip What does `docker pull era-cloud/php:8` actually pull?
The tables on this site resolve every alias tag to a concrete image (full PHP version + variant + suite).
Don't guess — see [All tags](/en/tags).
:::

::: tip Two conventions
- Short tags without a PHP version (`swoole`, `swoole-6.3`) point to the **latest PHP version that actually provides that extension** + the **latest alpine suite**: currently `swoole` / `thread` point to PHP 8.5 + alpine3.25, and `swow` points to PHP 8.6 + alpine3.25.
- See [All tags](/en/tags) for the full index (including archived/historical tags).
:::

## Current status

<p v-if="err" class="warn">Failed to load data: {{ err }}</p>
<table v-else-if="s">
  <tbody>
    <tr><td>PHP versions</td><td>
      <code v-for="(v, k) in s.php" :key="k" style="margin-right: 8px">{{ k }} = {{ v }}</code>
    </td></tr>
    <tr><td>Extension versions</td><td>
      <code v-for="(v, k) in s.extensions" :key="k" style="margin-right: 8px">{{ k }} = {{ v }}</code>
    </td></tr>
    <tr><td>Total tags</td><td>{{ s.counts.tags }} (current {{ s.counts.current }} / archived {{ s.counts.archived }})</td></tr>
    <tr><td>Security scan</td><td>{{ s.scanned_variants }} variants scanned; among current tags, {{ s.counts.with_critical }} have CRITICAL and {{ s.counts.with_high }} have HIGH</td></tr>
    <tr><td>Data updated at</td><td>{{ s.generated_at }}</td></tr>
  </tbody>
</table>

## Two-layer architecture

```
Layer 1 base  cli / zts      FROM debian:<suite>-slim | alpine:<ver>
                             → build PHP and install all common extensions (bcmath gd intl zip soap …)

Layer 2 ext   swoole / swow / thread (+ rc tracks)
                             FROM ghcr.io/era-cloud/php:<php>-<cli|zts>-<suite>
                             → compile the extension itself only
```

The main benefit: **upgrading an extension does not rebuild PHP**. Base images take about 7–13 minutes to build; extension layers take about 2 minutes.

::: warning Base images include multiple extensions
`cli` / `zts` are no longer "minimal PHP": they already include `bcmath bz2 calendar exif ffi gd gettext intl
mysqli pcntl pdo_mysql pdo_pgsql shmop soap sockets sysvmsg sysvsem sysvshm tidy zip`
as well as `ds / igbinary / msgpack / redis`. If you need a minimal image, keep the size in mind (trixie is about 800 MB uncompressed).
:::

## Page navigation

- [Base images (cli / zts)](/en/base)
- [Extension images (swoole / swow / thread)](/en/extensions)
- [All tags index](/en/tags)

<style scoped>
.warn {
  color: var(--vp-c-warning-1);
  font-size: 13px;
}
</style>
