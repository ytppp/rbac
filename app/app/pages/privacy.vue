<template>
  <legal-doc
    :eyebrow="$t('legal.eyebrow')"
    :title="$t('legal.privacy.title')"
    :updated="$t('legal.updatedAt', { date: $t('legal.privacy.date') })"
    :intro="$t('legal.privacy.intro')"
    :sections="sections"
    :back="$t('legal.back')"
  />
</template>

<script setup lang="ts">
const { t, tm } = useI18n()

// i18n 里的段落数组直接渲染，避免把长文案写进模板
const sections = computed(
  () => tm('legal.privacy.sections') as unknown as Array<{ heading: string; paragraphs: string[] }>,
)

useSeoMeta({
  title: () => `${t('legal.privacy.title')} · ${t('brand.name')}`,
  description: () => t('legal.privacy.intro'),
  ogTitle: () => `${t('legal.privacy.title')} · ${t('brand.name')}`,
  ogDescription: () => t('legal.privacy.intro'),
})
</script>
