import request from '@/utils/request'

/** 一条登录会话 = 一台仍可使用当前账号的设备 */
export interface LoginSession {
  id: number
  ip: string | null
  user_agent: string | null
  last_seen_at: string | null
  created_at: string
  /** 是否为当前正在使用的设备 */
  current: boolean
}

export interface LoginSessionListResult {
  items: LoginSession[]
  /** 当前设备的会话 ID */
  current_id: number
}

/** 当前账号的在线登录设备 */
export function fetchSessions() {
  return request.get<never, LoginSessionListResult>('/profile/sessions')
}

/** 下线指定设备：该设备的 token 立即失效 */
export function revokeSession(id: number) {
  return request.delete<never, { message: string }>(`/profile/sessions/${id}`)
}

/** 下线除当前设备外的全部会话 */
export function revokeOtherSessions() {
  return request.delete<never, { message: string; count: number }>('/profile/sessions')
}
