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

按 UI 和用途浏览交互示例。输入包名或组件名（例如 `win_ui`、`M2Table`）可以直接筛选。底层类型的参数和回调见 [API 参考](../api/)。

<Directory :groups="catalog" placeholder="搜索组件或用途，例如 WinTree、表单" />
