---
aside: false
prev: false
next: false
---

<script setup>
import Directory from '../.vitepress/theme/Directory.vue'
import { catalog } from '../.vitepress/catalog'
</script>

# 组件总览

按用途浏览实现和交互示例。查构造参数、回调和返回值，请到 [API 参考](../api/)。

<Directory :groups="catalog" placeholder="搜索组件或用途，例如拖拽" />
