import request from '@/utils/request'

export type ReportDisposition =
  | 'archive_note'
  | 'delete_comment'
  | 'warn_author'
  | 'ban_user'
  | 'reject'

export interface AdminReport {
  id: number
  reason: string
  detail: string | null
  status: 'pending' | 'resolved' | 'ignored'
  created_at: string
  handled_at: string | null
  reporter: { id: number, name: string }
  /** 处理人；未处理时为空 */
  handler: { id: number, name: string } | null
  /** 举报内容时的目标；举报评论时为空 */
  note: {
    id: number
    title: string
    status: string
    channel: string
    author_name: string
    cover_url: string
    content: string | null
    sections: unknown
    user_id: number | null
    created_at: string
  } | null
  /** 举报评论时的目标；举报内容时为空 */
  comment: {
    id: number
    content: string
    author: { id: number, name: string } | null
    note_id: number
    note_title: string | null
  } | null
}

export interface ReportListResult {
  items: AdminReport[]
  meta: {
    page: number
    per_page: number
    total: number
    total_pages: number
  }
}

/** 举报列表（需要 content:report:list 权限） */
export function fetchReports(params: { page?: number, per_page?: number, status?: string }) {
  return request.get<never, ReportListResult>('/admin/reports', { params })
}

/** 处理举报：选择处置动作，后台会同步通知举报人与作者 */
export function handleReport(
  id: number,
  data: { disposition: ReportDisposition, remark?: string }
) {
  return request.patch<never, AdminReport>(`/admin/reports/${id}`, data)
}
