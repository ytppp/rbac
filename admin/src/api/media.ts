import request from '@/utils/request'
import type { PageMeta } from '@/types'

export interface MediaItem {
  id: number
  name: string
  url: string
  size: number
  width: number | null
  height: number | null
  /** 被多少条内容引用；大于 0 时禁止删除 */
  references: number
  uploader: string | null
  created_at: string
}

export interface MediaStats {
  total_count: number
  total_size: number
  unused_count: number
  unused_size: number
}

export interface MediaListResult {
  items: MediaItem[]
  stats: MediaStats
  meta: PageMeta
}

export interface MediaQuery {
  page?: number
  per_page?: number
  keyword?: string
  /** unused：只看未被任何内容引用的素材 */
  usage?: 'all' | 'unused'
}

export interface BatchDeleteResult {
  processed: number
  skipped: number
  errors: { id: number; name?: string; message: string }[]
}

/** 素材库列表（content:media:list） */
export function fetchMedia(params: MediaQuery) {
  return request.get<never, MediaListResult>('/admin/note_images', { params })
}

/** 删除单个素材（content:media:delete） */
export function deleteMedia(id: number) {
  return request.delete<never, { message: string }>('/admin/note_images', { params: { id } })
}

/** 批量删除素材，被引用项会被后端跳过 */
export function batchDeleteMedia(ids: number[]) {
  return request.delete<never, BatchDeleteResult>('/admin/note_images/batch', { data: { ids } })
}
