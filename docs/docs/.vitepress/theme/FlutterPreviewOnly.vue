<script setup lang="ts">
import { onMounted, useTemplateRef } from 'vue'

defineProps<{ name: string }>()
const preview = useTemplateRef<HTMLElement>('preview')

onMounted(async () => {
  await customElements.whenDefined('flutter-preview')
  // el_docs still renders the code toggle when its source slot is empty.
  const root = preview.value?.shadowRoot
  for (const part of root?.querySelectorAll<HTMLElement>('.preview-control-slot, .preview-source') ?? []) {
    part.style.display = 'none'
  }
})
</script>

<template>
  <flutter-preview ref="preview" :name="name"></flutter-preview>
</template>
