import request from '@/utils/request'
import type { AdminNote, AdminNoteListResult, NotePayload, ReviewRecord } from '@/types'

export interface NoteQuery {
  page?: number
  per_page?: number
  keyword?: string
  channel?: string
  status?: string
}

/** 后台内容列表（走 /api/v1/admin/notes，需要 content:note:list 权限） */
export function fetchNotes(params: NoteQuery) {
  return request.get<never, AdminNoteListResult>('/admin/notes', { params })
}

export function createNote(data: NotePayload) {
  return request.post<never, AdminNote>('/admin/notes', data)
}

export function updateNote(id: number, data: Partial<NotePayload>) {
  return request.patch<never, AdminNote>(`/admin/notes/${id}`, data)
}

export function deleteNote(id: number) {
  return request.delete<never, { message: string }>(`/admin/notes/${id}`)
}

export interface PresignResult {
  /** 本地存储模式下为 false，需要回退到服务端中转上传 */
  enabled: boolean
  upload_url?: string
  public_url?: string
  headers?: Record<string, string>
  expires_in?: number
}

/** 服务端中转上传：本地存储模式或直传未启用时的回退路径 */
function uploadViaServer(file: File) {
  const form = new FormData()
  form.append('file', file)
  return request.post<never, { url: string }>('/admin/note_images', form)
}

/** 读取图片宽高，失败时返回空对象（尺寸只用于素材库展示） */
async function readImageSize(file: File): Promise<{ width?: number; height?: number }> {
  if (typeof createImageBitmap !== 'function') return {}
  try {
    const bitmap = await createImageBitmap(file)
    const size = { width: bitmap.width, height: bitmap.height }
    bitmap.close()
    return size
  } catch {
    return {}
  }
}

/**
 * 上传详情页图片，返回可访问地址。
 * 优先走对象存储直传（浏览器直接 PUT，服务端不中转文件）；
 * 本地存储模式或直传未启用时，回退到服务端上传接口。
 */
export async function uploadNoteImage(file: File) {
  const presign = await request.post<never, PresignResult>('/admin/note_images/presign', {
    filename: file.name,
    content_type: file.type,
    byte_size: file.size,
  })

  if (!presign.enabled || !presign.upload_url || !presign.public_url) {
    return uploadViaServer(file)
  }

  const uploaded = await fetch(presign.upload_url, {
    method: 'PUT',
    headers: presign.headers,
    body: file,
  })
  if (!uploaded.ok) throw new Error(`图片上传失败（${uploaded.status}）`)

  return request.post<never, { url: string }>('/admin/note_images/confirm', {
    url: presign.public_url,
    filename: file.name,
    byte_size: file.size,
    ...(await readImageSize(file)),
  })
}

/** 提交审核：草稿/驳回 → 待审 */
export function submitNote(id: number) {
  return request.post<never, AdminNote>(`/admin/notes/${id}/submit`)
}

/** 作者撤回：待审 → 草稿 */
export function withdrawNote(id: number) {
  return request.post<never, AdminNote>(`/admin/notes/${id}/withdraw`)
}

/** 查看审核历史（审核视角可看全部，作者只能看自己的） */
export function fetchNoteReviews(id: number) {
  return request.get<never, { items: ReviewRecord[] }>(`/admin/notes/${id}/reviews`)
}

/** 运营标记：推荐 / 置顶 / 加精 */
export function updateNoteFlags(
  id: number,
  flags: Partial<Pick<AdminNote, 'pinned' | 'recommended' | 'featured'>>
) {
  return request.patch<never, AdminNote>(`/admin/notes/${id}/flags`, flags)
}

export type NoteBatchOperation = 'archive' | 'delete' | 'channel'

export interface NoteBatchResult {
  processed: number
  skipped: number
  errors: { id: number, message: string }[]
}

/** 批量下架 / 删除 / 改频道；operation 是后端参数名（避开 Rails 的 action） */
export function batchNotes(ids: number[], operation: NoteBatchOperation, channel?: string) {
  return request.post<never, NoteBatchResult>('/admin/notes/batch', { ids, operation, channel })
}
