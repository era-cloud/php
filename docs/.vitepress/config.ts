import { defineConfig } from 'vitepress'

const base = '/php/'
const zhTitle = 'era-cloud PHP 镜像'
const zhDescription = 'PHP + swoole/swow 的 Docker 镜像：分层构建、扩展版本 tag 矩阵、全量历史 tag 索引。'
const enTitle = 'era-cloud PHP Images'
const enDescription = 'PHP + swoole/swow Docker images: layered builds, extension-version tag matrix, full historical tag index.'
const siteUrl = 'https://era-cloud.github.io/php/'

const zhThemeConfig = {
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
  langMenuLabel: '切换语言',
  search: {
    provider: 'local',
    options: {
      translations: {
        button: { buttonText: '搜索文档', buttonAriaLabel: '搜索文档' },
        modal: {
          noResultsText: '无法找到相关结果',
          resetButtonTitle: '清除查询条件',
          footer: { selectText: '选择', navigateText: '切换', closeText: '关闭' },
        },
      },
    },
  },
}

const enThemeConfig = {
  logo: '/favicon.svg',
  nav: [
    { text: 'Base images', link: '/en/base' },
    { text: 'Extension images', link: '/en/extensions' },
    { text: 'All tags', link: '/en/tags' },
  ],
  sidebar: [
    { text: 'Quick pick', link: '/en/' },
    { text: 'Base images (cli / zts)', link: '/en/base' },
    { text: 'Extension images (swoole / swow / thread)', link: '/en/extensions' },
    { text: 'All tags index', link: '/en/tags' },
  ],
  outline: { label: 'On this page', level: [2, 3] },
  docFooter: { prev: 'Previous page', next: 'Next page' },
  returnToTopLabel: 'Return to top',
  darkModeSwitchLabel: 'Appearance',
  sidebarMenuLabel: 'Menu',
  lastUpdated: { text: 'Last updated' },
  langMenuLabel: 'Change language',
  search: {
    provider: 'local',
    options: {
      translations: {
        button: { buttonText: 'Search docs', buttonAriaLabel: 'Search docs' },
        modal: {
          noResultsText: 'No results found',
          resetButtonTitle: 'Reset search',
          footer: { selectText: 'Select', navigateText: 'Navigate', closeText: 'Close' },
        },
      },
    },
  },
}

export default defineConfig({
  lang: 'zh-CN',
  title: zhTitle,
  description: zhDescription,
  base,
  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', href: `${base}favicon.svg` }],
    ['link', { rel: 'icon', type: 'image/png', sizes: '32x32', href: `${base}favicon-32.png` }],
    ['link', { rel: 'alternate icon', href: `${base}favicon.ico` }],
    ['link', { rel: 'apple-touch-icon', sizes: '180x180', href: `${base}apple-touch-icon.png` }],
    ['meta', { name: 'theme-color', content: '#4f46e5' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:site_name', content: zhTitle }],
    ['meta', { property: 'og:title', content: zhTitle }],
    ['meta', { property: 'og:description', content: zhDescription }],
    ['meta', { property: 'og:url', content: siteUrl }],
    ['meta', { property: 'og:image', content: `${siteUrl}og-image.png` }],
    ['meta', { property: 'og:image:width', content: '1200' }],
    ['meta', { property: 'og:image:height', content: '630' }],
    ['meta', { property: 'og:image:alt', content: 'era-cloud PHP 镜像：分层构建、扩展版本 tag 矩阵、全量历史 tag 索引' }],
    ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
    ['meta', { name: 'twitter:title', content: zhTitle }],
    ['meta', { name: 'twitter:description', content: zhDescription }],
    ['meta', { name: 'twitter:image', content: `${siteUrl}og-image.png` }],
  ],
  locales: {
    root: {
      label: '简体中文',
      lang: 'zh-CN',
      title: zhTitle,
      description: zhDescription,
      themeConfig: zhThemeConfig,
    },
    en: {
      label: 'English',
      lang: 'en-US',
      title: enTitle,
      description: enDescription,
      themeConfig: enThemeConfig,
    },
  },
  // 设计文档不进站点（内部文档，留在仓库里即可）
  srcExclude: ['design-layering.md'],
  cleanUrls: true,
  lastUpdated: true,
})
