import request from '@/utils/request'
import type { PageMeta } from '@/types'

export interface LoginLogItem {
  id: number
  user_id: number | null
  user_name: string | null
  email: string | null
  ip: string | null
  user_agent: string | null
  success: boolean
  failure_reason: string | null
  abnormal: boolean
  abnormal_reason: string | null
  /** 该次登录对应的设备会话标识，历史记录可能为空 */
  sid: string | null
  /** 会话是否仍在有效期内：为 true 时可直接下线该设备 */
  session_active: boolean
  /** 异常登录是否已被确认处理 */
  handled: boolean
  handled_at: string | null
  created_at: string
}

export interface LoginLogQuery {
  page?: number
  per_page?: number
  keyword?: string
  success?: boolean
  abnormal?: boolean
}

export interface LoginLogResult {
  items: LoginLogItem[]
  summary: {
    total: number
    abnormal: number
    /** 未处理异常数：待办角标用它 */
    unhandled_abnormal: number
    failed: number
  }
  meta: PageMeta
}

/** 登录日志列表（system:login_log:list） */
export function fetchLoginLogs(params: LoginLogQuery) {
  return request.get<never, LoginLogResult>('/login_logs', { params })
}

/** 单条异常登录标记为已处理 */
export function handleLoginLog(id: number) {
  return request.patch<never, LoginLogItem>(`/login_logs/${id}/handle`)
}

/** 全部未处理异常登录一次标记为已处理 */
export function handleAllLoginLogs() {
  return request.patch<never, { unhandled_abnormal: number }>('/login_logs/handle_all')
}

/** 下线该次登录对应的设备：该设备的 token 立即失效 */
export function revokeLoginSession(id: number) {
  return request.delete<never, LoginLogItem>(`/login_logs/${id}/session`)
}
