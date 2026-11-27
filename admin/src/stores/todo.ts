import { reactive } from 'vue'
import { defineStore } from 'pinia'
import { fetchLoginLogs } from '@/api/loginLog'
import { fetchReports } from '@/api/report'
import { fetchReviewQueue } from '@/api/review'
import { useUserStore } from '@/stores/user'

/** 与左侧菜单 path 对应的待办入口 */
const REVIEW_PATH = '/content/review'
const REPORT_PATH = '/content/report'
const LOGIN_LOG_PATH = '/system/login-log'

export const useTodoStore = defineStore('todo', () => {
  const counts = reactive({
    review: 0,
    report: 0,
    abnormalLogin: 0
  })

  let timer: number | undefined

  /** 按权限分别拉取三类待办数量，任何一项失败都不影响其它徽标 */
  async function refresh() {
    const userStore = useUserStore()

    if (userStore.hasPermission('content:review:list')) {
      try {
        const result = await fetchReviewQueue({ scope: 'pending', page: 1, per_page: 1 })
        counts.review = result.summary.pending
      } catch {
        counts.review = 0
      }
    }

    if (userStore.hasPermission('content:report:list')) {
      try {
        const result = await fetchReports({ status: 'pending', per_page: 1 })
        counts.report = result.meta.total
      } catch {
        counts.report = 0
      }
    }

    if (userStore.hasPermission('system:login_log:list')) {
      try {
        const result = await fetchLoginLogs({ abnormal: true, per_page: 1 })
        // 只算还没确认处理过的异常登录，处理完角标才会消失
        counts.abnormalLogin = result.summary.unhandled_abnormal
      } catch {
        counts.abnormalLogin = 0
      }
    }
  }

  /** 菜单徽标数量；无关菜单返回 0 */
  function badgeFor(path: string) {
    if (path === REVIEW_PATH) return counts.review
    if (path === REPORT_PATH) return counts.report
    if (path === LOGIN_LOG_PATH) return counts.abnormalLogin
    return 0
  }

  function start() {
    refresh()
    if (timer) window.clearInterval(timer)
    timer = window.setInterval(refresh, 60000)
    // 从别的标签页 / 窗口切回来时立刻对齐一次，避免看到过期角标
    window.addEventListener('focus', refresh)
  }

  function stop() {
    if (timer) window.clearInterval(timer)
    timer = undefined
    window.removeEventListener('focus', refresh)
  }

  return { counts, refresh, badgeFor, start, stop }
})
