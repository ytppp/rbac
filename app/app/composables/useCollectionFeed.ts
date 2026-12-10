import type { Ref } from 'vue'
import { computed, ref, watch } from 'vue'
import type { Note, PageMeta } from '~/composables/useNotes'

/** 聚合页排序：latest 走首页默认顺序，hot 按点赞数 */
export type CollectionSort = 'latest' | 'hot'

interface CollectionFeedOptions {
  tag?: Ref<string>
  channel?: Ref<string>
  sort: Ref<CollectionSort>
}

const PER_PAGE = 12

/**
 * 标签页 / 频道页共用的内容列表：
 * 第 1 页在 SSR 阶段直出，滚动到底后由页面调用 loadMore 追加下一页。
 */
export async function useCollectionFeed(options: CollectionFeedOptions) {
  const { authHeaders } = useAuth()

  const notes = ref<Note[]>([])
  const meta = ref<PageMeta | null>(null)
  const pending = ref(false)
  const error = ref(false)

  const hasMore = computed(() => !!meta.value && meta.value.page < meta.value.total_pages)

  async function fetchPage(page: number) {
    pending.value = true
    error.value = false

    try {
      const result = await $fetch<{ items: Note[], meta: PageMeta }>('/notes', {
        baseURL: useApiBase(),
        headers: authHeaders(),
        query: {
          tag: options.tag?.value || undefined,
          channel: options.channel?.value || undefined,
          // 只有「热门」需要显式传参，默认顺序由后端决定
          sort: options.sort.value === 'hot' ? 'hot' : undefined,
          page,
          per_page: PER_PAGE
        }
      })

      meta.value = result.meta
      notes.value = page === 1 ? result.items : notes.value.concat(result.items)
    } catch {
      error.value = true
    } finally {
      pending.value = false
    }
  }

  async function loadMore() {
    if (pending.value || !hasMore.value) return

    await fetchPage((meta.value?.page ?? 0) + 1)
  }

  await fetchPage(1)

  // 标签 / 频道 / 排序变化时清空列表并回到第一页
  const sources = [options.sort, options.tag, options.channel]
    .filter((item): item is Ref => Boolean(item))

  watch(sources, () => {
    meta.value = null
    notes.value = []
    fetchPage(1)
  })

  return { notes, meta, pending, error, hasMore, loadMore }
}
