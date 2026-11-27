import request from '@/utils/request'
import type { NoteQuery } from './note'
import type { UserQuery } from './user'

type UserExportQuery = Omit<UserQuery, 'page' | 'per_page'>
type NoteExportQuery = Omit<NoteQuery, 'page' | 'per_page'>

export interface ReportExportQuery {
  status?: string
}

/** 触发浏览器下载 */
function saveBlob(blob: Blob, filename: string) {
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  URL.revokeObjectURL(url)
}

function csvName(prefix: string) {
  const stamp = new Date().toISOString().slice(0, 10).replace(/-/g, '')
  return `${prefix}-${stamp}.csv`
}

export async function exportUsersCsv(params: UserExportQuery) {
  const blob = await request.get<never, Blob>('/admin/exports/users', { params, responseType: 'blob' })
  saveBlob(blob, csvName('users'))
}

export async function exportNotesCsv(params: NoteExportQuery) {
  const blob = await request.get<never, Blob>('/admin/exports/notes', { params, responseType: 'blob' })
  saveBlob(blob, csvName('notes'))
}

export async function exportReportsCsv(params: ReportExportQuery) {
  const blob = await request.get<never, Blob>('/admin/exports/reports', { params, responseType: 'blob' })
  saveBlob(blob, csvName('reports'))
}
