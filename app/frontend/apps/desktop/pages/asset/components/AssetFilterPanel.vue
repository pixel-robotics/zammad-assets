<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { useDebounceFn } from '@vueuse/core'
import { onMounted, ref, useTemplateRef } from 'vue'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'

import type { AssetFilterOption, AssetFilterType } from '../types.ts'

interface Props {
  type: AssetFilterType
  label: string
  options: AssetFilterOption[]
  value?: string | string[]
}

const props = defineProps<Props>()

const emit = defineEmits<{
  change: [value: string | string[] | undefined]
}>()

const text = ref(typeof props.value === 'string' ? props.value : '')
const selected = ref<string[]>(Array.isArray(props.value) ? [...props.value] : [])

const textInput = useTemplateRef('text-input')

// The popover moves the focus into itself once it is shown.
onMounted(() => setTimeout(() => textInput.value?.focus(), 50))

const emitText = useDebounceFn(() => emit('change', text.value.trim() || undefined), 300)

const toggle = (value: string, checked: boolean) => {
  selected.value = checked
    ? [...selected.value, value]
    : selected.value.filter((item) => item !== value)

  emit('change', selected.value.length ? [...selected.value] : undefined)
}

const clear = () => {
  text.value = ''
  selected.value = []
  emit('change', undefined)
}
</script>

<template>
  <div class="flex w-64 flex-col gap-2 p-3" role="group" :aria-label="$t('Filter: %s', $t(label))">
    <input
      v-if="type === 'text'"
      ref="text-input"
      v-model="text"
      type="text"
      autocomplete="off"
      class="w-full rounded-md border border-neutral-100 bg-blue-200 px-2.5 py-1.5 text-sm text-black outline-hidden focus:outline-1 focus:outline-blue-800 dark:border-gray-900 dark:bg-gray-700 dark:text-white"
      :placeholder="$t('Contains')"
      :aria-label="$t('Contains')"
      @input="emitText"
    />
    <CommonLabel v-else-if="!options.length" class="text-muted!">
      {{ $t('No entries') }}
    </CommonLabel>
    <ul v-else class="flex max-h-64 flex-col gap-1 overflow-y-auto">
      <li v-for="option in options" :key="option.value">
        <label class="flex cursor-pointer items-center gap-2 py-0.5">
          <input
            type="checkbox"
            class="accent-blue-800"
            :value="option.value"
            :checked="selected.includes(option.value)"
            @change="toggle(option.value, ($event.target as HTMLInputElement).checked)"
          />
          <CommonLabel class="truncate">{{ option.label }}</CommonLabel>
        </label>
      </li>
    </ul>
    <CommonButton variant="subtle" size="small" class="self-start" @click="clear">
      {{ $t('Clear') }}
    </CommonButton>
  </div>
</template>
