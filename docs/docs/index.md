---
layout: home

hero:
  name: Flutter Platform UI
  text: 视图与事件
  tagline: 用 Div 组织内容和样式，用 EventEngin 处理输入。直接操作 Flutter 示例，对照 Dart 源码查看每一步。
  image:
    src: /input-path.svg
    alt: 内层 Div 在一次 12 像素的拖动中使用 4 像素，外层收到剩余 8 像素
  actions:
    - theme: brand
      text: 从 Div 开始
      link: /div/
    - theme: alt
      text: 接入 EventEngin
      link: /event/

features:
  - title: Div · 视图声明
    details: 从可切换的关注按钮开始，了解按压、选中、变量继承和动态文本。
    link: /div/
    linkText: 试用视图
  - title: EventEngin · 输入路径
    details: 给普通 RenderBox 绑定引擎，观察命中坐标，区分局部接入与独立输入根。
    link: /event/
    linkText: 查看宿主代码
  - title: 手势 · 位移接力
    details: 拖动两个嵌套的进度条，观察同一笔位移如何分配给内外两层。
    link: /event/relay
    linkText: 试试拖动
---
