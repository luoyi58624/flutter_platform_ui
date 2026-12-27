---
aside: false
prev: false
next: false
---

<script setup>
import Directory from '../.vitepress/theme/Directory.vue'
import { data } from './types.data'
</script>

# API 参考

选择类型直接查看声明、默认值和使用限制。要查某个参数或回调，如 `onTapDown`，请使用顶部的站内搜索。

<Directory :groups="data" placeholder="搜索类型或模块，例如 DragEventDetails" />
