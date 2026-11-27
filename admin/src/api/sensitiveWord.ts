import request from '@/utils/request'
import type { PageMeta } from '@/types'

export interface SensitiveWordItem {
  id: number
  word: string
  enabled: boolean
  created_at: string
}

export function fetchSensitiveWords(params: { page?: number, per_page?: number, keyword?: string }) {
  return request.get<never, { items: SensitiveWordItem[], meta: PageMeta }>('/admin/sensitive_words', { params })
}

export function createSensitiveWord(word: string) {
  return request.post<never, SensitiveWordItem>('/admin/sensitive_words', { word })
}

export function updateSensitiveWord(id: number, data: { word?: string, enabled?: boolean }) {
  return request.patch<never, SensitiveWordItem>(`/admin/sensitive_words/${id}`, data)
}

export function deleteSensitiveWord(id: number) {
  return request.delete<never, { message: string }>(`/admin/sensitive_words/${id}`)
}
