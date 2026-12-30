import { withElDocs } from './el_docs.mjs'
import { defineConfig } from 'vitepress'
import { packages } from './catalog'

// 按包切换侧栏。Div、事件、滚动沿用原教程地址，书签和源码里的链接仍然有效。
const nav = packages.map(({ name, paths }) => ({
  text: name,
  link: `/${name}/`,
  activeMatch: `^/(?:${paths.join('|')})/`,
}))
const sidebar = Object.fromEntries(packages.flatMap(({ paths, groups }) => {
  const sections = groups.map(group => ({
    text: group.text,
    collapsed: false,
    items: group.items.map(({ text, link, topics }) =>
      topics ? { text, link, collapsed: true, items: topics } : { text, link }
    ),
  }))
  return paths.map(path => [`/${path}/`, sections])
}))

export default withElDocs(defineConfig({
  lang: 'zh-CN',
  title: 'Flutter Platform UI',
  description: '按包试用核心视图、无样式控件、Android（Material 2 / 3）、Windows 和 iOS 组件，查看对应的 Flutter 示例源码。',
  markdown: {
    theme: 'one-dark-pro',
    codeTransformers: [{
      name: 'docs:hide-dart-regions',
      // VitePress removes markers from excerpts, but not from the full file.
      preprocess(code, options) {
        if (options.lang === 'dart') {
          return code.replace(/^[ \t]*\/\/ #(?:end)?region [\w-]+[ \t]*(?:\r?\n|$)/gm, '')
        }
      },
    }],
  },
  themeConfig: {
    nav,
    sidebar,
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
