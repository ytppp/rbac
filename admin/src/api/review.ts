import request from '@/utils/request'
import type { AdminNote, ReviewQueueListResult, ReviewStats } from '@/types'

export interface ReviewQuery {
  page?: number
  per_page?: number
  keyword?: string
  channel?: string
  /** 默认 pending；可传 all（全部状态）、my（我处理过的） */
  scope?: 'pending' | 'all' | 'my'
  status?: string
  /** 只看超过 SLA 的待审内容 */
  overdue?: boolean
}

export interface BatchReviewResult {
  processed: number
  skipped: number
  errors: { id: number, message: string }[]
}

/** 审核队列：默认只看待审，传 scope=all 看全部，scope=my 看自己处理过的 */
export function fetchReviewQueue(params: ReviewQuery) {
  return request.get<never, ReviewQueueListResult>('/admin/reviews', { params })
}

/** 审核详情：正文、分段图片等完整内容 */
export function fetchReviewDetail(id: number) {
  return request.get<never, AdminNote>(`/admin/reviews/${id}`)
}

/** 审核通过（pending → published / scheduled）；传 scheduledAt 则进入定时发布 */
export function approveReview(id: number, scheduledAt?: string) {
  return request.post<never, AdminNote>(`/admin/reviews/${id}/approve`, scheduledAt ? { scheduled_at: scheduledAt } : {})
}

/** 审核驳回（pending → rejected），必须带 reason */
export function rejectReview(id: number, reason: string) {
  return request.post<never, AdminNote>(`/admin/reviews/${id}/reject`, { reason })
}

/** 批量通过 / 驳回；operation 是后端参数名（避开 Rails 的 action） */
export function batchReview(ids: number[], operation: 'approve' | 'reject', reason?: string) {
  return request.post<never, BatchReviewResult>('/admin/reviews/batch', { ids, operation, reason })
}

/** 审核工作量统计 */
export function fetchReviewStats() {
  return request.get<never, ReviewStats>('/admin/reviews/stats')
}
