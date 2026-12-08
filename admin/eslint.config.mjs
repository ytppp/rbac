// @ts-check
// 管理后台的 ESLint 扁平配置：JS 推荐规则 + TS 推荐规则 + Vue 推荐规则。
// 风格类规则整体放宽，lint 只用来兜住真实问题（未使用变量、错误用法等）。
import js from '@eslint/js'
import globals from 'globals'
import tseslint from 'typescript-eslint'
import pluginVue from 'eslint-plugin-vue'

export default tseslint.config(
  {
    ignores: ['dist/**', 'node_modules/**'],
  },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  ...pluginVue.configs['flat/recommended'],
  {
    files: ['**/*.{ts,js,vue}'],
    languageOptions: {
      globals: { ...globals.browser, ...globals.node },
    },
    rules: {
      // 路由视图多为 index.vue / App.vue，不强制多词命名
      'vue/multi-word-component-names': 'off',
      // 接口错误对象类型不完整，业务里允许显式 any
      '@typescript-eslint/no-explicit-any': 'off',
      // 未定义变量交给 TypeScript 检查（高德地图 SDK 的全局类型在 d.ts 里声明）
      'no-undef': 'off',
      'no-console': 'off',
      // 纯排版类规则关闭，避免与现有代码风格产生大量噪音
      'vue/max-attributes-per-line': 'off',
      'vue/singleline-html-element-content-newline': 'off',
      'vue/multiline-html-element-content-newline': 'off',
      'vue/html-self-closing': 'off',
      'vue/html-closing-bracket-newline': 'off',
      'vue/html-closing-bracket-spacing': 'off',
      'vue/html-indent': 'off',
      'vue/first-attribute-linebreak': 'off',
      'vue/attributes-order': 'off',
    },
  },
  {
    files: ['**/*.vue'],
    languageOptions: {
      parserOptions: {
        parser: tseslint.parser,
      },
    },
  },
)
