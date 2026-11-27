import request from '@/utils/request'
import type { PageMeta } from '@/types'

export type AnnouncementTarget = 'all' | 'user'

export interface AnnouncementItem {
  id: number
  title: string
  body: string
  target: AnnouncementTarget
  recipients_count: number
  created_at: string
  sender: { id: number, name: string | null }
  user: { id: number, name: string, email: string } | null
}

export interface AnnouncementPayload {
  title: string
  body: string
  target: AnnouncementTarget
  user_id?: number
}

export interface AnnouncementUser {
  id: number
  name: string
  email: string
  avatar_url: string | null
}

export function fetchAnnouncements(params: { page?: number, per_page?: number }) {
  return request.get<never, { items: AnnouncementItem[], meta: PageMeta }>('/admin/announcements', { params })
}

export function createAnnouncement(data: AnnouncementPayload) {
  return request.post<never, AnnouncementItem>('/admin/announcements', data)
}

/** 指定用户发送时搜索账号 */
export function searchAnnouncementUsers(keyword: string) {
  return request.get<never, { items: AnnouncementUser[] }>('/admin/announcements/users', {
    params: { keyword: keyword || undefined }
  })
}
