<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { computed, ref } from 'vue'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'

import type { AssetAttribute } from '../types.ts'

interface Props {
  attributes: AssetAttribute[]
  columns: string[]
  canSetDefault: boolean
}

const props = defineProps<Props>()

const emit = defineEmits<{
  change: [columns: string[]]
  reset: []
  'set-default': [columns: string[]]
}>()

// Shown columns first, in their order, then the hidden ones (see asset/columns_popover).
const order = ref<string[]>([
  ...props.columns.filter((name) => props.attributes.some((attribute) => attribute.name === name)),
  ...props.attributes
    .map((attribute) => attribute.name)
    .filter((name) => !props.columns.includes(name)),
])
const shown = ref<string[]>([...props.columns])

const entries = computed(() =>
  order.value
    .map((name) => props.attributes.find((attribute) => attribute.name === name))
    .filter((attribute): attribute is AssetAttribute => !!attribute),
)

const selectedColumns = () => order.value.filter((name) => shown.value.includes(name))

const emitChange = () => {
  const columns = selectedColumns()
  if (columns.length) emit('change', columns)
}

const toggle = (name: string, checked: boolean) => {
  if (!checked && shown.value.length === 1 && shown.value.includes(name)) return

  shown.value = checked ? [...shown.value, name] : shown.value.filter((item) => item !== name)
  emitChange()
}

const dragged = ref<string>()

const dragOver = (name: string) => {
  if (!dragged.value || dragged.value === name) return

  const list = order.value.filter((item) => item !== dragged.value)
  list.splice(order.value.indexOf(name), 0, dragged.value)
  order.value = list
}

const dragEnd = () => {
  dragged.value = undefined
  emitChange()
}

const move = (name: string, offset: number) => {
  const index = order.value.indexOf(name)
  const target = index + offset
  if (target < 0 || target >= order.value.length) return

  const list = [...order.value]
  list.splice(index, 1)
  list.splice(target, 0, name)
  order.value = list
  emitChange()
}
</script>

<template>
  <div class="flex w-64 flex-col gap-2 p-3" role="group" :aria-label="$t('Columns')">
    <ul class="flex max-h-80 flex-col gap-0.5 overflow-y-auto">
      <li
        v-for="attribute in entries"
        :key="attribute.name"
        class="flex items-center gap-2 rounded-md px-1 py-0.5"
        :class="{ 'bg-blue-600 dark:bg-blue-900': dragged === attribute.name }"
        draggable="true"
        @dragstart="dragged = attribute.name"
        @dragover.prevent="dragOver(attribute.name)"
        @dragend="dragEnd"
        @keydown.alt.up.prevent="move(attribute.name, -1)"
        @keydown.alt.down.prevent="move(attribute.name, 1)"
      >
        <CommonIcon
          name="grip-vertical"
          size="xs"
          class="shrink-0 cursor-grab text-muted"
          decorative
        />
        <label class="flex grow cursor-pointer items-center gap-2">
          <input
            type="checkbox"
            class="accent-blue-800"
            :checked="shown.includes(attribute.name)"
            @change="toggle(attribute.name, ($event.target as HTMLInputElement).checked)"
          />
          <CommonLabel class="truncate">{{ $t(attribute.display) }}</CommonLabel>
        </label>
      </li>
    </ul>
    <div class="flex flex-wrap gap-2">
      <CommonButton variant="subtle" size="small" @click="emit('reset')">
        {{ $t('Reset to default') }}
      </CommonButton>
      <CommonButton
        v-if="canSetDefault"
        variant="subtle"
        size="small"
        @click="emit('set-default', selectedColumns())"
      >
        {{ $t('Use for all users') }}
      </CommonButton>
    </div>
  </div>
</template>
