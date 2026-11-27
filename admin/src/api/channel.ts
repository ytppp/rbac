import request from '@/utils/request'

export type ChannelStatus = 'enabled' | 'disabled'

export interface AdminChannel {
  id: number
  name: string
  /** emoji 或单个图标字符 */
  icon: string
  sort: number
  status: ChannelStatus
  notes_count: number
  created_at: string
  updated_at: string
}

export interface ChannelPayload {
  name: string
  icon: string
  sort: number
}

export function fetchChannels() {
  return request.get<never, { items: AdminChannel[] }>('/admin/channels')
}

export function createChannel(data: ChannelPayload) {
  return request.post<never, AdminChannel>('/admin/channels', data)
}

export function updateChannel(id: number, data: ChannelPayload) {
  return request.patch<never, AdminChannel>(`/admin/channels/${id}`, data)
}

/** 上线 / 下线频道 */
export function updateChannelStatus(id: number, status: ChannelStatus) {
  return request.patch<never, AdminChannel>(`/admin/channels/${id}/status`, { status })
}
