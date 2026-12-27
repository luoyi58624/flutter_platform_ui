import { withElDocs } from './el_docs.mjs'
import { defineConfig } from 'vitepress'
import { catalog, modules } from './catalog'

// 教程和参考页共用模块目录，保留已发布的链接，按实际页面高亮所属栏目。
const matchPages = (pages: { link: string }[]) => `^(?:${pages.map(page => page.link).join('|')})$`

export default withElDocs(defineConfig({
  lang: 'zh-CN',
  title: 'Flutter Platform UI',
  description: 'Material 2 与 Windows 组件的安装与交互示例，以及 Div、EventEngin、Scroll 的指南和 API 参考。',
  markdown: {
    theme: 'one-dark-pro',
  },
  themeConfig: {
    nav: [
      { text: '指南', link: '/guide/', activeMatch: '^/guide/' },
      {
        text: '组件', link: '/components/',
        activeMatch: matchPages([{ link: '/components/' }, ...modules.flatMap(m => [m, ...m.topics])]),
      },
      {
        text: 'API 参考', link: '/api/',
        activeMatch: matchPages([{ link: '/api/' }, ...modules.flatMap(m => m.api)]),
      },
    ],
    sidebar: catalog.map(group => ({
      text: group.text,
      collapsed: false,
      items: group.items.map(({ text, link, topics, api }) => ({
        text, link, collapsed: topics.length || api.length ? true : undefined,
        items: [
          ...topics,
          ...(api.length ? [{ text: 'API 参考', collapsed: true, items: api }] : []),
        ],
      })),
    })),
    search: {
      provider: 'local',
      options: {
        translations: {
          button: { buttonText: '搜索文档', buttonAriaLabel: '搜索文档' },
          modal: {
            noResultsText: '没有匹配的内容',
            resetButtonTitle: '清空搜索',
            footer: { selectText: '选择', navigateText: '切换', closeText: '关闭' },
          },
        },
      },
    },
    outline: { label: '本页目录', level: [2, 3] },
    docFooter: { prev: '上一页', next: '下一页' },
    sidebarMenuLabel: '目录',
    returnToTopLabel: '回到顶部',
    darkModeSwitchLabel: '外观',
  },
}))
