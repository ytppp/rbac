import type { LocationQuery } from 'vue-router'

/** URL query 里允许的值类型 */
export type QueryValue = string | number | boolean | null | undefined

/** 读取地址栏里的字符串参数，空值统一按 undefined 处理 */
export function queryString(source: LocationQuery, key: string): string | undefined {
  const raw = source[key]
  const value = Array.isArray(raw) ? raw[0] : raw
  if (value === null || value === undefined || value === '') return undefined
  return String(value)
}

/** 读取数字参数，非法数字返回 undefined */
export function queryNumber(source: LocationQuery, key: string): number | undefined {
  const raw = queryString(source, key)
  if (raw === undefined) return undefined
  const value = Number(raw)
  return Number.isFinite(value) ? value : undefined
}

/** 读取布尔参数：1 / true 视为 true */
export function queryBoolean(source: LocationQuery, key: string): boolean | undefined {
  const raw = queryString(source, key)
  if (raw === undefined) return undefined
  return raw === '1' || raw === 'true'
}

/**
 * 把筛选条件整理成路由 query：
 * 空值和默认值不写进地址栏，保证链接短且可分享
 */
export function toRouteQuery(
  values: Record<string, QueryValue>,
  defaults: Record<string, QueryValue> = {}
): Record<string, string> {
  const result: Record<string, string> = {}
  Object.entries(values).forEach(([key, value]) => {
    if (value === undefined || value === null || value === '') return
    const fallback = defaults[key]
    if (fallback !== undefined && fallback !== null && String(fallback) === String(value)) return
    result[key] = String(value)
  })
  return result
}

/** 比较地址栏参数与目标参数是否一致，避免 watch 与 URL 同步互相触发 */
export function matchesRouteQuery(source: LocationQuery, values: Record<string, string>): boolean {
  const keys = new Set([...Object.keys(source), ...Object.keys(values)])
  for (const key of keys) {
    const raw = source[key]
    const urlValue = Array.isArray(raw) ? raw[0] : raw
    if ((urlValue ?? undefined) !== values[key]) return false
  }
  return true
}
