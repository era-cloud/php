import { defineConfig } from 'vitepress'

const base = '/php/'
const title = 'era-cloud PHP 镜像'
const description = 'PHP + swoole/swow 的 Docker 镜像：分层构建、扩展版本 tag 矩阵、全量历史 tag 索引。'
const siteUrl = 'https://era-cloud.github.io/php/'

export default defineConfig({
  lang: 'zh-CN',
  title,
  description,
  base,
  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', href: `${base}favicon.svg` }],
    ['link', { rel: 'icon', type: 'image/png', sizes: '32x32', href: `${base}favicon-32.png` }],
    ['link', { rel: 'alternate icon', href: `${base}favicon.ico` }],
    ['link', { rel: 'apple-touch-icon', sizes: '180x180', href: `${base}apple-touch-icon.png` }],
    ['meta', { name: 'theme-color', content: '#4f46e5' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:site_name', content: title }],
    ['meta', { property: 'og:title', content: title }],
    ['meta', { property: 'og:description', content: description }],
    ['meta', { property: 'og:url', content: siteUrl }],
    ['meta', { property: 'og:image', content: `${siteUrl}og-image.png` }],
    ['meta', { property: 'og:image:width', content: '1200' }],
    ['meta', { property: 'og:image:height', content: '630' }],
    ['meta', { property: 'og:image:alt', content: 'era-cloud PHP 镜像：分层构建、扩展版本 tag 矩阵、全量历史 tag 索引' }],
    ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
    ['meta', { name: 'twitter:title', content: title }],
    ['meta', { name: 'twitter:description', content: description }],
    ['meta', { name: 'twitter:image', content: `${siteUrl}og-image.png` }],
  ],
  // 设计文档不进站点（内部文档，留在仓库里即可）
  srcExclude: ['design-layering.md'],
  cleanUrls: true,
  lastUpdated: true,
  themeConfig: {
    logo: '/favicon.svg',
    nav: [
      { text: '基础镜像', link: '/base' },
      { text: '扩展镜像', link: '/extensions' },
      { text: '全部 tag', link: '/tags' },
    ],
    sidebar: [
      { text: '快速选择', link: '/' },
      { text: '基础镜像（cli / zts）', link: '/base' },
      { text: '扩展镜像（swoole / swow / thread）', link: '/extensions' },
      { text: '全部 tag 索引', link: '/tags' },
    ],
    outline: { label: '本页目录', level: [2, 3] },
    docFooter: { prev: '上一页', next: '下一页' },
    returnToTopLabel: '回到顶部',
    darkModeSwitchLabel: '主题',
    sidebarMenuLabel: '菜单',
    lastUpdated: { text: '最后更新' },
    search: { provider: 'local' },
  },
})
