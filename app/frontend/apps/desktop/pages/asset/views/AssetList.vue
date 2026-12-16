<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { refDebounced } from '@vueuse/core'
import { computed, nextTick, onActivated, ref, shallowRef, useTemplateRef, watch } from 'vue'
import { useRouter } from 'vue-router'

import { NotificationTypes } from '#shared/components/CommonNotifications/types.ts'
import { useApplicationStore } from '#shared/stores/application.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import CommonActionMenu from '#desktop/components/CommonActionMenu/CommonActionMenu.vue'
import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import CommonInputSearch from '#desktop/components/CommonInputSearch/CommonInputSearch.vue'
import CommonLoader from '#desktop/components/CommonLoader/CommonLoader.vue'
import CommonPopover from '#desktop/components/CommonPopover/CommonPopover.vue'
import { usePopover } from '#desktop/components/CommonPopover/usePopover.ts'
import CommonPopoverMenu from '#desktop/components/CommonPopoverMenu/CommonPopoverMenu.vue'
import type { MenuItem } from '#desktop/components/CommonPopoverMenu/types.ts'
import CommonSimpleTable from '#desktop/components/CommonTable/CommonSimpleTable.vue'
import type { TableItem, TableSimpleHeader } from '#desktop/components/CommonTable/types.ts'
import LayoutContent from '#desktop/components/layout/LayoutContent.vue'

import {
  fetchAssetFacets,
  fetchOrganizations,
  saveDefaultAssetColumns,
  saveUserAssetColumns,
  searchAssets,
} from '../api.ts'
import AssetColumnsPanel from '../components/AssetColumnsPanel.vue'
import AssetFilterPanel from '../components/AssetFilterPanel.vue'
import { errorMessage, useAssetActions } from '../composables/useAssetActions.ts'
import {
  DEFAULT_COLUMNS,
  loadAssetCollections,
  loadAssetMeta,
  useAssetMeta,
} from '../composables/useAssetMeta.ts'

import type { AssetFilters, AssetRecord } from '../types.ts'

const PER_PAGE = 50

const router = useRouter()
const session = useSessionStore()
const application = useApplicationStore()

const { allAttributes, attributeByName, displayValue, filterType, filterOptions, loaded } =
  useAssetMeta()

const { canManage, openCreate, openEdit, openLinkAsset, confirmDelete, notify, notifyError } =
  useAssetActions()

// Columns: own choice, admin default, package default (see App.AssetIndex#userColumns).
const userColumns = () => {
  const names = allAttributes.value.map((attribute) => attribute.name)
  const candidates = [
    session.user?.preferences?.asset_columns,
    (application.config as unknown as Record<string, unknown>).asset_default_columns,
    DEFAULT_COLUMNS,
  ]

  for (const candidate of candidates) {
    const columns = ((candidate as string[] | undefined) || []).filter((name) =>
      names.includes(name),
    )
    if (columns.length) return columns
  }

  return ['name']
}

const columns = ref<string[]>(['name'])

const query = ref('')
const debouncedQuery = refDebounced(query, 300)
const page = ref(1)
const sortBy = ref('name')
const orderBy = ref<'ASC' | 'DESC'>('ASC')
const filters = ref<AssetFilters>({})
const facets = ref<Record<string, string[]>>({})

const assets = ref<AssetRecord[]>([])
const totalCount = ref(0)
const loading = ref(true)
const error = ref<string | null>(null)

let requestId = 0

const load = async () => {
  requestId += 1
  const current = requestId

  try {
    await loadAssetMeta()

    const data = await searchAssets({
      query: debouncedQuery.value,
      page: page.value,
      perPage: PER_PAGE,
      sortBy: sortBy.value,
      orderBy: orderBy.value,
      filters: filters.value,
    })
    if (current !== requestId) return

    const maxPage = Math.max(1, Math.ceil(data.total_count / PER_PAGE))
    if (page.value > maxPage) {
      page.value = maxPage
      return
    }

    loadAssetCollections(data.assets)
    assets.value = data.record_ids
      .map((id) => data.assets.Asset?.[id])
      .filter((asset): asset is AssetRecord => !!asset)
    totalCount.value = data.total_count
    error.value = null
  } catch (loadError) {
    if (current !== requestId) return
    error.value = errorMessage(loadError, __('The assets could not be loaded.'))
  } finally {
    if (current === requestId) loading.value = false
  }
}

loadAssetMeta()
  .then(() => {
    columns.value = userColumns()
  })
  .catch(() => undefined)

load()

watch(debouncedQuery, () => {
  page.value = 1
  load()
})
watch([page, sortBy, orderBy], () => load())

let activatedBefore = false
onActivated(() => {
  if (activatedBefore) load()
  activatedBefore = true
})

// Table

const headers = computed<TableSimpleHeader[]>(() =>
  columns.value.map((name) => ({
    key: name,
    label: attributeByName.value.get(name)?.display || name,
    // truncate limits a column to max-w-32, too narrow for asset names.
    truncate: name !== 'name',
  })),
)

const items = computed<TableItem[]>(() =>
  assets.value.map((asset) => {
    const item: TableItem = { id: asset.id, asset }

    columns.value.forEach((name) => {
      item[name] = displayValue(attributeByName.value.get(name), asset)
    })

    return item
  }),
)

const assetOf = (item?: TableItem | Record<string, unknown>) => item?.asset as AssetRecord

const openAsset = (asset: AssetRecord) => router.push(`/assets/${asset.id}`)

const sortColumn = (name: string) => {
  if (sortBy.value === name) {
    orderBy.value = orderBy.value === 'ASC' ? 'DESC' : 'ASC'
    return
  }

  sortBy.value = name
  orderBy.value = 'ASC'
}

const actions = computed<MenuItem[]>(() => [
  {
    key: 'open',
    label: __('Open'),
    icon: 'box-arrow-in-up-right',
    onClick: (item) => openAsset(assetOf(item)),
  },
  {
    key: 'edit',
    label: __('Edit'),
    icon: 'pencil',
    show: () => canManage(),
    onClick: (item) => openEdit(assetOf(item), reload),
  },
  {
    key: 'link',
    label: __('Link asset'),
    icon: 'link-45deg',
    show: () => canManage(),
    onClick: (item) => openLinkAsset(assetOf(item), [], reload),
  },
  {
    key: 'delete',
    label: __('Delete'),
    icon: 'trash3',
    variant: 'danger',
    show: () => canManage(),
    onClick: (item) => confirmDelete(assetOf(item), reload),
  },
])

// Context menu on a right click on a row.

const { popover: contextPopover, popoverTarget: contextTarget, open: openContext } = usePopover()
const contextItem = shallowRef<TableItem>()
const contextPosition = ref({ left: 0, top: 0 })

const showContextMenu = async (event: MouseEvent) => {
  const row = (event.target as HTMLElement).closest('tbody tr[data-item-id]')
  if (!row) return

  const item = items.value.find((entry) => String(entry.id) === row.getAttribute('data-item-id'))
  if (!item) return

  event.preventDefault()
  contextItem.value = item
  contextPosition.value = { left: event.clientX, top: event.clientY }

  await nextTick()
  openContext()
}

// Column filters (see App.AssetIndex): the funnel in the header, Ctrl+click on
//   the header opens it and Shift+click clears it.

const {
  popover: filterPopover,
  popoverTarget: filterTarget,
  open: openFilterPopover,
} = usePopover()
const filterColumn = ref<string>()

const isFiltered = (name: string) => {
  const value = filters.value[name]
  return Array.isArray(value) ? value.length > 0 : !!value
}

const refreshFacets = async () => {
  facets.value = await fetchAssetFacets()

  let changed = false
  const next: AssetFilters = { ...filters.value }

  Object.entries(next).forEach(([name, value]) => {
    if (filterType(name) !== 'list' || !Array.isArray(value)) return

    const kept = value.filter((item) => (facets.value[name] || []).includes(item))
    if (kept.length === value.length) return

    changed = true
    if (kept.length) next[name] = kept
    else delete next[name]
  })

  if (changed) {
    filters.value = next
    page.value = 1
    load()
  }
}

const reload = () => {
  load()
  if (Object.keys(facets.value).length) refreshFacets()
}

let organizationsLoaded = false

const openFilter = async (name: string, owner: HTMLElement) => {
  filterTarget.value = owner as HTMLDivElement
  filterColumn.value = undefined

  if (filterType(name) === 'list') {
    try {
      if (name === 'organization_id' && !organizationsLoaded) {
        loadAssetCollections(await fetchOrganizations())
        organizationsLoaded = true
      }
      await refreshFacets()
    } catch (facetError) {
      notifyError(facetError, __('The filter values could not be loaded.'))
      return
    }
  }

  filterColumn.value = name
  await nextTick()
  openFilterPopover()
}

const setFilter = (name: string, value?: string | string[]) => {
  const next = { ...filters.value }

  if (value === undefined || (Array.isArray(value) && !value.length)) delete next[name]
  else next[name] = value

  filters.value = next
  page.value = 1
  load()
}

const headerClick = (event: MouseEvent, name: string) => {
  if (filterType(name) && event.shiftKey) {
    setFilter(name, undefined)
    return
  }

  if (filterType(name) && (event.ctrlKey || event.metaKey)) {
    const owner = (event.currentTarget as HTMLElement)
      .closest('th')
      ?.querySelector('[data-asset-filter]') as HTMLElement | null
    if (owner) openFilter(name, owner)
    return
  }

  sortColumn(name)
}

// Columns

const { popover: columnsPopover, toggle: toggleColumns } = usePopover()
const columnsButton = useTemplateRef('columns-button')

const setColumns = (next: string[]) => {
  columns.value = next

  const kept = { ...filters.value }
  Object.keys(kept).forEach((name) => {
    if (!next.includes(name)) delete kept[name]
  })

  if (Object.keys(kept).length !== Object.keys(filters.value).length) {
    filters.value = kept
    load()
  }
}

const changeColumns = (next: string[]) => {
  setColumns(next)
  session.setUserPreference('asset_columns', next)
  saveUserAssetColumns(next).catch((saveError) =>
    notifyError(saveError, __('The columns could not be saved.')),
  )
}

const resetColumns = () => {
  const preferences = { ...session.user?.preferences }
  delete preferences.asset_columns
  session.updateUser({ preferences })

  columnsPopover.value?.closePopover()
  setColumns(userColumns())
  saveUserAssetColumns(null).catch((saveError) =>
    notifyError(saveError, __('The columns could not be saved.')),
  )
}

const setDefaultColumns = async (next: string[]) => {
  try {
    const result = await saveDefaultAssetColumns(next)
    ;(application.config as unknown as Record<string, unknown>).asset_default_columns =
      result.columns
    notify({
      type: NotificationTypes.Success,
      message: __('These columns are now the default for all users.'),
    })
  } catch (saveError) {
    notifyError(saveError, __('The columns could not be saved.'))
  }
}

// Pager

const pageCount = computed(() => Math.max(1, Math.ceil(totalCount.value / PER_PAGE)))
const rangeStart = computed(() => (totalCount.value ? (page.value - 1) * PER_PAGE + 1 : 0))
const rangeEnd = computed(() => Math.min(page.value * PER_PAGE, totalCount.value))

const breadcrumbItems = [{ label: __('Assets'), icon: 'asset-box-seam' }]

const hasFilters = computed(() => Object.keys(filters.value).length > 0)
</script>

<template>
  <LayoutContent name="assets" :breadcrumb-items="breadcrumbItems" width="full">
    <template #headerRight>
      <div class="flex items-center gap-2">
        <CommonButton
          ref="columns-button"
          prefix-icon="asset-columns"
          size="medium"
          variant="secondary"
          :aria-expanded="columnsPopover?.isOpen"
          @click="toggleColumns(true)"
        >
          {{ $t('Columns') }}
        </CommonButton>
        <CommonButton
          v-if="canManage()"
          prefix-icon="plus-square-fill"
          size="medium"
          variant="submit"
          @click="openCreate({}, reload)"
        >
          {{ $t('New Asset') }}
        </CommonButton>
      </div>
    </template>

    <div>
      <div class="flex flex-col gap-3 px-4 pb-4">
        <CommonInputSearch
          v-model="query"
          wrapper-class="max-w-md"
          :placeholder="__('Search by name, serial number, type or organization')"
        />

        <CommonLoader :loading="loading || !loaded" :error="error">
          <div class="overflow-x-auto" @contextmenu="showContextMenu">
            <CommonSimpleTable
              class="w-full"
              :caption="__('Assets')"
              :headers="headers"
              :items="items"
              :actions="actions"
              @click-row="openAsset(assetOf($event))"
            >
              <template
                v-for="header in headers"
                :key="header.key"
                #[`column-header-${header.key}`]
              >
                <div class="flex items-center gap-1">
                  <button
                    type="button"
                    class="flex items-center gap-0.5 rounded-xs focus-visible:outline-1 focus-visible:outline-blue-800"
                    :title="
                      filterType(header.key)
                        ? $t('Ctrl+click: filter, Shift+click: clear filter')
                        : undefined
                    "
                    @mousedown="$event.shiftKey && $event.preventDefault()"
                    @click="headerClick($event, header.key)"
                  >
                    <CommonLabel class="font-normal text-muted!" size="small">
                      {{ $t(header.label) }}
                    </CommonLabel>
                    <CommonIcon
                      v-if="sortBy === header.key"
                      :name="orderBy === 'ASC' ? 'arrow-up-short' : 'arrow-down-short'"
                      size="xs"
                      class="text-muted"
                      decorative
                    />
                  </button>
                  <button
                    v-if="filterType(header.key)"
                    type="button"
                    data-asset-filter
                    class="flex items-center rounded-xs p-0.5 focus-visible:outline-1 focus-visible:outline-blue-800"
                    :class="
                      isFiltered(header.key)
                        ? 'text-blue-800'
                        : 'text-muted opacity-50 hover:opacity-100'
                    "
                    :aria-label="$t('Filter')"
                    @click.stop="openFilter(header.key, $event.currentTarget as HTMLElement)"
                  >
                    <CommonIcon
                      :name="isFiltered(header.key) ? 'asset-funnel-fill' : 'asset-funnel'"
                      size="xs"
                      decorative
                    />
                  </button>
                </div>
              </template>
              <template #column-cell-name="{ item, isRowSelected }">
                <CommonLink
                  :link="`/assets/${item.id}`"
                  internal
                  size="medium"
                  class="truncate"
                  :class="{ 'text-white!': isRowSelected }"
                  @click.stop
                >
                  {{ item.name }}
                </CommonLink>
              </template>
              <template #actions="{ item }">
                <!-- Keep the click away from the row, which would open the asset. -->
                <div class="flex items-center justify-center" @click.stop @keydown.stop>
                  <CommonActionMenu
                    :actions="actions"
                    :entity="item"
                    button-size="medium"
                    no-single-action-mode
                  />
                </div>
              </template>
            </CommonSimpleTable>

            <CommonLabel v-if="!items.length" class="block py-5 text-center text-muted!">
              {{ hasFilters || query ? $t('No entries') : $t('No assets yet.') }}
            </CommonLabel>
          </div>

          <div v-if="totalCount > PER_PAGE" class="flex items-center justify-end gap-2">
            <CommonLabel size="small" class="text-muted!">
              {{ $t('%s–%s of %s', rangeStart, rangeEnd, totalCount) }}
            </CommonLabel>
            <CommonButton
              icon="chevron-left"
              size="small"
              variant="secondary"
              :disabled="page <= 1"
              :aria-label="$t('Previous page')"
              @click="page -= 1"
            />
            <CommonButton
              icon="chevron-right"
              size="small"
              variant="secondary"
              :disabled="page >= pageCount"
              :aria-label="$t('Next page')"
              @click="page += 1"
            />
          </div>
        </CommonLoader>
      </div>

      <div
        ref="contextTarget"
        class="pointer-events-none fixed size-0"
        :style="{ left: `${contextPosition.left}px`, top: `${contextPosition.top}px` }"
      />
      <CommonPopover
        ref="contextPopover"
        :owner="contextTarget"
        orientation="autoVertical"
        placement="start"
      >
        <CommonPopoverMenu :popover="contextPopover" :items="actions" :entity="contextItem" />
      </CommonPopover>

      <CommonPopover
        ref="filterPopover"
        :owner="filterTarget"
        orientation="autoVertical"
        placement="start"
      >
        <AssetFilterPanel
          v-if="filterColumn && filterType(filterColumn)"
          :key="filterColumn"
          :type="filterType(filterColumn)!"
          :label="attributeByName.get(filterColumn)?.display || filterColumn"
          :options="filterOptions(filterColumn, facets[filterColumn] || [])"
          :value="filters[filterColumn]"
          @change="setFilter(filterColumn, $event)"
        />
      </CommonPopover>

      <CommonPopover
        ref="columnsPopover"
        :owner="columnsButton?.$el"
        orientation="autoVertical"
        placement="end"
      >
        <AssetColumnsPanel
          :attributes="allAttributes"
          :columns="columns"
          :can-set-default="canManage()"
          @change="changeColumns"
          @reset="resetColumns"
          @set-default="setDefaultColumns"
        />
      </CommonPopover>
    </div>
  </LayoutContent>
</template>
