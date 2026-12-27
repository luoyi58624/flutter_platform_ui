// 组件总览、侧栏和 API 索引共用这份目录。具体类型从各参考页的锚点读取。
export const catalog = [
  {
    text: '布局与显示',
    items: [
      {
        text: 'Div 视图',
        link: '/div/',
        description: '显示文字和图片，调整大小、间距和对齐方式。',
        topics: [
          { text: '点击与状态', link: '/div/interaction' },
          { text: '外观与动画', link: '/div/usage' },
          { text: '独立解析和渲染', link: '/div/engines' },
          { text: '挂载性能：100 行', link: '/div/performance' },
        ],
        api: [
          { text: 'Div API', link: '/div/api' },
          { text: '环境、焦点与语义', link: '/div/environment' },
          { text: '渲染与文本', link: '/div/render' },
          { text: 'Style API', link: '/div/style' },
          { text: '边框、绘制与变换', link: '/div/paint' },
          { text: '过渡与动画', link: '/div/motion' },
          { text: '样式解析与结果', link: '/div/resolved' },
        ],
      },
    ],
  },
  {
    text: '交互与输入',
    items: [
      {
        text: 'EventEngin 事件引擎',
        link: '/event/',
        description: '给 Div 或自定义 RenderBox 加上点击、拖拽、滚轮和多指手势。',
        topics: [
          { text: '点击、长按与键盘', link: '/event/input' },
          { text: '拖动、滚轮与缩放', link: '/event/relay' },
        ],
        api: [
          { text: 'EventEngin API', link: '/event/engine' },
          { text: '引擎配置与回调', link: '/event/config' },
          { text: '事件详情', link: '/event/details' },
        ],
      },
    ],
  },
]

export const modules = catalog.flatMap(group => group.items)
