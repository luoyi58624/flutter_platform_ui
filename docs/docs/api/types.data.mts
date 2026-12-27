import { createContentLoader } from 'vitepress'
import { modules } from '../.vitepress/catalog'

const pages = modules.flatMap(module => module.api)

// 只在构建索引时读取生成页的类型标题，避免把全量接口清单放进每一页的导航。
export default createContentLoader(pages.map(p => p.link.slice(1) + '.md'), {
  includeSrc: true,
  transform(files) {
    const byPath = new Map(files.map(f => [f.url.replace(/\.html$/, ''), f]))
    return modules.filter(m => m.api.length).map(m => ({
      text: m.text,
      items: m.api.flatMap(page => {
        const file = byPath.get(page.link)
        if (!file?.src) throw new Error('缺少 API 参考页：' + page.link)
        const headings = [...file.src.matchAll(/^## (\S+) \{#([^}]+)\}/gm)]
        if (!headings.length) throw new Error('参考页中找不到类型锚点：' + page.link)
        return headings.map(([, text, id]) => ({ text, link: file.url + '#' + id }))
      }),
    }))
  },
})
