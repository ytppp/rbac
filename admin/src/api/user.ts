import request from '@/utils/request'
import type { PageResult, UserInfo } from '@/types'

export interface UserQuery {
  page?: number
  per_page?: number
  keyword?: string
  status?: number
  role_id?: number
}

export interface UserPayload {
  email: string
  name: string
  password?: string
  password_confirmation?: string
  status: number
  role_ids: number[]
}

export function fetchUsers(params: UserQuery) {
  return request.get<never, PageResult<UserInfo>>('/users', { params })
}

export function fetchUser(id: number) {
  return request.get<never, UserInfo>(`/users/${id}`)
}

export function createUser(data: UserPayload) {
  return request.post<never, UserInfo>('/users', data)
}

export function updateUser(id: number, data: Partial<UserPayload>) {
  return request.patch<never, UserInfo>(`/users/${id}`, data)
}

export function deleteUser(id: number) {
  return request.delete<never, { message: string }>(`/users/${id}`)
}

export function updateUserStatus(id: number, status: number) {
  return request.patch<never, UserInfo>(`/users/${id}/status`, { status })
}

export function resetUserPassword(id: number, data: { password: string; password_confirmation: string }) {
  return request.patch<never, { message: string }>(`/users/${id}/password`, data)
}

/** 管理员重置某用户的两步验证：解绑全部 Passkey，设备丢失 / 换手机后的登录兜底 */
export function resetUserPasskeys(id: number) {
  return request.patch<never, { message: string }>(`/users/${id}/passkeys/reset`)
}

/** 封禁：reason 必填；permanent=true 或 duration_days 为空表示永久封禁 */
export interface BanPayload {
  reason: string
  duration_days?: number | null
  permanent?: boolean
}

export function banUser(id: number, data: BanPayload) {
  return request.patch<never, UserInfo>(`/users/${id}/ban`, data)
}

export function unbanUser(id: number) {
  return request.patch<never, UserInfo>(`/users/${id}/unban`)
}

export function muteUser(id: number, data: { reason: string; duration_days: number }) {
  return request.patch<never, UserInfo>(`/users/${id}/mute`, data)
}

export function unmuteUser(id: number) {
  return request.patch<never, UserInfo>(`/users/${id}/unmute`)
}

/** 用户详情：发布内容、评论、被举报、登录记录 */
export interface UserProfileNote {
  id: number
  title: string
  cover_url: string
  status: string
  channel: string
  likes_count: number
  created_at: string
}

export interface UserProfileComment {
  id: number
  content: string
  note_id: number
  note_title: string | null
  likes_count: number
  created_at: string
}

export interface UserProfileReport {
  id: number
  reason: string
  detail: string | null
  status: string
  target_type: 'note' | 'comment'
  target_title: string | null
  note_title: string | null
  reporter: { id: number; name: string } | null
  created_at: string
}

export interface UserLoginLog {
  id: number
  ip: string | null
  user_agent: string | null
  success: boolean
  failure_reason: string | null
  abnormal: boolean
  abnormal_reason: string | null
  created_at: string
}

export interface UserProfileResult {
  user: UserInfo
  stats: {
    notes_count: number
    comments_count: number
    reports_count: number
    login_count: number
    abnormal_login_count: number
  }
  notes: UserProfileNote[]
  comments: UserProfileComment[]
  reports: UserProfileReport[]
  login_logs: UserLoginLog[]
}

export function fetchUserProfile(id: number) {
  return request.get<never, UserProfileResult>(`/users/${id}/profile`)
}
