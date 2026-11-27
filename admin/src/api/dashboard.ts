import request from '@/utils/request'

export interface DashboardStats {
  notes: {
    total: number
    published: number
    pending: number
    draft: number
    archived: number
  }
  content_status: {
    draft: number
    pending: number
    published: number
    archived: number
    rejected: number
  }
  users: {
    total: number
    new_this_week: number
  }
  likes: number
  comments: number
  favorites: number
  reports: {
    pending: number
    resolved: number
    ignored: number
  }
  review: {
    today: number
    approved_30d: number
    avg_pending_hours: number
    overdue: number
  }
  channels: Array<{ name: string, count: number }>
  pending_reports: number
  trend: Array<{ date: string, notes: number, likes: number, reviewed: number }>
}

/** 首页数据看板 */
export function fetchDashboardStats() {
  return request.get<never, DashboardStats>('/admin/dashboard/stats')
}
