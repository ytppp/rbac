import { onBeforeUnmount, onMounted, ref } from 'vue'

/**
 * 宽屏判断：窄屏时隐藏表格里的次要列，避免横向溢出
 * 默认 1440px，和常见笔记本外接屏宽度对齐
 */
export function useWideScreen(minWidth = 1440) {
  const isWide = ref(window.innerWidth >= minWidth)

  function update() {
    isWide.value = window.innerWidth >= minWidth
  }

  onMounted(() => window.addEventListener('resize', update))
  onBeforeUnmount(() => window.removeEventListener('resize', update))

  return { isWide }
}

/**
 * 移动端判断：<= breakpoint 时侧栏改用抽屉、隐藏次要信息
 * 默认 768px，与全局样式里的媒体查询断点保持一致
 */
export function useMobile(breakpoint = 768) {
  const isMobile = ref(window.innerWidth <= breakpoint)

  function update() {
    isMobile.value = window.innerWidth <= breakpoint
  }

  onMounted(() => {
    update()
    window.addEventListener('resize', update)
  })
  onBeforeUnmount(() => window.removeEventListener('resize', update))

  return { isMobile }
}
