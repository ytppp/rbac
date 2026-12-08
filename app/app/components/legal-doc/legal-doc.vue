<template>
  <!-- 隐私政策 / 用户协议共用的正文排版 -->
  <article class="legal">
    <p class="travel-eyebrow mt-0 mb-8px">{{ eyebrow }}</p>
    <h1 class="legal__title">{{ title }}</h1>
    <p class="legal__updated">{{ updated }}</p>
    <p v-if="intro" class="legal__intro">{{ intro }}</p>

    <section v-for="(section, i) in sections" :key="i" class="legal__section">
      <h2 class="legal__heading">{{ section.heading }}</h2>
      <p v-for="(text, j) in section.paragraphs" :key="j" class="legal__text">{{ text }}</p>
    </section>

    <NuxtLink :to="localePath('/')" class="legal__back">
      <icon name="i-carbon:arrow-left" />
      <span>{{ back }}</span>
    </NuxtLink>
  </article>
</template>

<script setup lang="ts">
defineProps<{
  eyebrow: string
  title: string
  updated: string
  intro?: string
  sections: Array<{ heading: string; paragraphs: string[] }>
  back: string
}>()

const localePath = useLocalePath()
</script>

<style scoped>
.legal {
  max-width: 760px;
  padding: 8px 4px 24px;
}

.legal__title {
  margin: 0 0 6px;
  color: var(--c-ink-1);
  font-size: 28px;
  font-weight: 600;
  line-height: 1.35;
}

.legal__updated {
  margin: 0 0 20px;
  color: var(--c-ink-3);
  font-size: 12px;
}

.legal__intro {
  margin: 0 0 26px;
  padding: 16px 18px;
  border-left: 3px solid var(--c-accent);
  border-radius: 0 14px 14px 0;
  background: var(--c-accent-soft);
  color: var(--c-ink-2);
  font-size: 14px;
  line-height: 1.85;
}

.legal__section + .legal__section {
  margin-top: 22px;
}

.legal__heading {
  margin: 0 0 8px;
  color: var(--c-ink-1);
  font-size: 17px;
  font-weight: 600;
  line-height: 1.5;
}

.legal__text {
  margin: 8px 0;
  color: var(--c-ink-2);
  font-size: 14px;
  line-height: 1.9;
}

.legal__back {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  margin-top: 28px;
  color: var(--c-ink-3);
  font-size: 12px;
  text-decoration: none;
  transition: color 0.15s ease;
}

.legal__back:hover {
  color: var(--el-color-primary);
}
</style>
