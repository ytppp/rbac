import request from '@/utils/request'

/** 一条账号安全活动：登录、改密、换邮箱、Passkey / 两步验证变更 */
export interface SecurityEventItem {
  id: number
  action: string
  /** 后端下发的中文类型，前端直接展示 */
  label: string
  detail: string | null
  /** 说明文案的稳定标识，前端可按语言渲染（中文后台直接用 detail） */
  detail_code: string | null
  ip: string | null
  created_at: string
}

export interface SecurityEventListResult {
  items: SecurityEventItem[]
}

/** 当前账号最近的安全活动（时间倒序） */
export function fetchSecurityEvents() {
  return request.get<never, SecurityEventListResult>('/profile/security_events')
}
