import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath, URL } from 'node:url'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import Components from 'unplugin-vue-components/vite'

const elementPlusComponents = fileURLToPath(
  new URL('./node_modules/element-plus/es/components', import.meta.url)
)

/** ElTableColumn -> table-column */
function kebabCase(name: string) {
  return name.replace(/([a-z0-9])([A-Z])/g, '$1-$2').toLowerCase()
}

/**
 * 扫描 element-plus 各组件目录的 index.mjs，得到「组件导出名 -> 目录」映射。
 * 子组件（ElTableColumn / ElDescriptionsItem / ElOption 等）没有独立入口，
 * 是由父组件目录导出的，必须按实际导出来定位。
 */
function buildExportMap() {
  const map = new Map<string, string>()

  for (const dir of fs.readdirSync(elementPlusComponents)) {
    const entry = path.join(elementPlusComponents, dir, 'index.mjs')
    if (!fs.existsSync(entry)) continue

    const code = fs.readFileSync(entry, 'utf8')
    for (const block of code.match(/export\s*\{[^}]*\}/g) ?? []) {
      for (const item of block.replace(/export\s*\{|\}/g, '').split(',')) {
        const exported = item.split(' as ')[0].trim()
        if (/^El[A-Z]/.test(exported)) map.set(exported, dir)
      }
    }
  }

  return map
}

/**
 * 按需引入 Element Plus 组件。
 * 不用官方 ElementPlusResolver 是因为它统一从 `element-plus/es` 桶入口导入，
 * 而该入口 re-export 了一个引用全部组件的 installer，导致 tree-shaking 失效、
 * 整个组件库都会打进包（约 790KB）。这里改成按组件目录深层导入。
 */
function elementPlusOnDemand() {
  let exportMap: Map<string, string> | null = null

  return {
    type: 'component' as const,
    resolve(name: string) {
      if (!name.startsWith('El')) return

      exportMap ??= buildExportMap()
      const dir = exportMap.get(name)
      if (!dir) {
        console.warn(`[vite] 未在 element-plus 中找到组件 ${name}，已跳过按需引入`)
        return
      }

      // 样式目录可能不存在（如纯逻辑组件），存在才注入
      const styleDir = path.join(elementPlusComponents, kebabCase(name.slice(2)), 'style', 'css.mjs')

      return {
        name,
        from: `element-plus/es/components/${dir}/index`,
        sideEffects: fs.existsSync(styleDir)
          ? `element-plus/es/components/${kebabCase(name.slice(2))}/style/css`
          : undefined
      }
    }
  }
}

export default defineConfig({
  plugins: [
    vue(),
    // 模板里的 el-* 组件按需编译引入，组件样式随之自动带上。
    // dts 关掉自动生成，改用 src/components.d.ts 手写维护：
    // 自动生成会基于深层入口暴露更严格的泛型，导致模板插槽 row 类型过窄。
    Components({
      resolvers: [elementPlusOnDemand()],
      dts: false
    })
  ],
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url))
    }
  },
  build: {
    chunkSizeWarningLimit: 700,
    rollupOptions: {
      output: {
        // 把体积大且更新频率低的依赖拆成独立 chunk：
        // 首屏只是并行加载，但浏览器缓存命中率更高，业务代码改动不会让 vendor 失效
        manualChunks(id) {
          if (!id.includes('node_modules')) return
          if (id.includes('@amap')) return 'vendor-amap'
          if (id.includes('@element-plus/icons-vue')) return 'vendor-icons'
          if (id.includes('element-plus') || id.includes('@element-plus')) return 'vendor-element'
          if (id.includes('/vue/') || id.includes('vue-router') || id.includes('pinia') || id.includes('@vue')) {
            return 'vendor-vue'
          }
          return 'vendor'
        }
      }
    }
  },
  server: {
    host: true,
    port: 5173,
    // 容器内文件变更不走 inotify，开启轮询保证热更新可用
    watch: {
      usePolling: true
    },
    proxy: {
      // 开发环境把 /api 代理到 Rails，避免跨域
      // 本机直接跑时是 localhost:3000；docker compose 里通过 VITE_PROXY_TARGET 指向 api 服务
      '/api': {
        target: process.env.VITE_PROXY_TARGET || 'http://localhost:3000',
        changeOrigin: true
      }
    }
  }
})
