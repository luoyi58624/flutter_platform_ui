<script setup lang="ts">
import { computed, ref } from 'vue'
import { withBase } from 'vitepress'

type Entry = { text: string; link: string; description?: string; keywords?: string; topics?: { text: string }[] }
const props = defineProps<{
  groups: { text: string; items: Entry[] }[]
  placeholder: string
}>()
const query = ref('')
const results = computed(() => {
  const term = query.value.trim().toLowerCase()
  if (!term) return props.groups
  return props.groups.map(({ text, items }) => ({
    text,
    items: items.filter(item =>
      [text, item.text, item.description, item.keywords, item.topics?.map(t => t.text).join(' ')].some(value => value?.toLowerCase().includes(term))
    ),
  })).filter(group => group.items.length)
})
</script>

<template>
  <input v-model="query" type="search" :aria-label="placeholder" :placeholder="placeholder" />
  <p v-if="!results.length" role="status">没有匹配的条目。试试更短的关键词，或清空搜索框。</p>
  <section v-for="group in results" :key="group.text">
    <h2>{{ group.text }}</h2>
    <div class="entries">
      <a v-for="item in group.items" :key="item.link" :href="withBase(item.link)">
        {{ item.text }}
        <span v-if="item.description">{{ item.description }}</span>
      </a>
    </div>
  </section>
</template>

<style scoped>
input {
  width: 100%;
  padding: 10px 14px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 9px;
  background: var(--vp-c-bg-soft);
}
input:focus-visible { outline: 2px solid var(--vp-c-brand-1); }
h2 { margin: 32px 0 14px; border: none; padding: 0; font-size: 19px; }
.entries { display: flex; flex-wrap: wrap; gap: 10px; }
.entries a {
  max-width: 100%;
  padding: 7px 12px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 8px;
  overflow-wrap: anywhere;
  text-decoration: none;
}
.entries a:has(span) { flex: 1 1 280px; padding: 18px; font-weight: 600; }
.entries a:is(:hover, :focus-visible) { background: var(--vp-c-brand-soft); border-color: currentColor; }
.entries span { display: block; margin-top: 6px; color: var(--vp-c-text-2); font-size: 14px; font-weight: 400; }
</style>
