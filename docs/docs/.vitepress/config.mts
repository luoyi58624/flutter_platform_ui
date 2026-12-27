import { withElDocs } from './el_docs.mjs'
import { defineConfig } from 'vitepress'

export default withElDocs(defineConfig({
  lang: 'zh-CN',
  title: 'Flutter Platform UI',
  description: 'Div 视图与 EventEngin 事件引擎的用法、交互示例和 API 参考。',
  themeConfig: {
    nav: [
      { text: '首页', link: '/' },
      { text: 'Div', link: '/div/' },
      { text: 'EventEngin', link: '/event/' },
    ],
    sidebar: [
      {
        text: 'Div 视图',
        items: [
          { text: '内容与交互', link: '/div/' },
          { text: '盒模型、状态与语义', link: '/div/usage' },
          { text: 'Div API', link: '/div/api' },
          { text: '环境、焦点与语义', link: '/div/environment' },
          { text: '渲染与文本', link: '/div/render' },
          {
            text: '样式参考', collapsed: true,
            items: [
              { text: 'Style API', link: '/div/style' },
              { text: '边框、绘制与变换', link: '/div/paint' },
              { text: '过渡与动画', link: '/div/motion' },
              { text: '样式解析结果', link: '/div/resolved' },
            ],
          },
        ],
      },
      {
        text: 'EventEngin 事件引擎',
        items: [
          { text: 'RenderBox 接入与调度', link: '/event/' },
          { text: '输入与传播', link: '/event/input' },
          { text: '位移接力与多指', link: '/event/relay' },
          { text: 'EventEngin API', link: '/event/engine' },
          { text: '引擎配置与回调', link: '/event/config' },
          { text: '事件详情', link: '/event/details' },
        ],
      },
    ],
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
