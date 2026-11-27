import request from '@/utils/request'

export interface AuditFilterOption {
  value: string
  text: string
}

export interface AuditLogEntry {
  id: number
  action: string
  action_text: string
  target_type: string
  target_type_text: string
  target_id: number | null
  target_label: string | null
  changeset: {
    before?: Record<string, unknown>
    after?: Record<string, unknown>
  }
  ip: string | null
  created_at: string
  /** 操作人账号被删除后为 null */
  operator: { id: number, name: string, email: string } | null
}

export interface AuditLogQuery {
  page?: number
  per_page?: number
  keyword?: string
  /** 动作码；注意后端参数名叫 action_type，避免与 Rails 的 action 冲突 */
  action_type?: string
  target_type?: string
  start_at?: string
  end_at?: string
}

export interface AuditLogResult {
  items: AuditLogEntry[]
  filters: {
    actions: AuditFilterOption[]
    target_types: AuditFilterOption[]
  }
  meta: {
    page: number
    per_page: number
    total: number
    total_pages: number
  }
}

export function fetchAuditLogs(params: AuditLogQuery) {
  return request.get<never, AuditLogResult>('/admin/audit_logs', { params })
}
