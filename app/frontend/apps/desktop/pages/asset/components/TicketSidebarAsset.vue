<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import CommonLoader from '#desktop/components/CommonLoader/CommonLoader.vue'
import type { MenuItem } from '#desktop/components/CommonPopoverMenu/types.ts'
import TicketSidebarContent from '#desktop/pages/ticket/components/TicketSidebar/TicketSidebarContent.vue'
import TicketSidebarWrapper from '#desktop/pages/ticket/components/TicketSidebar/TicketSidebarWrapper.vue'
import { usePersistentStates } from '#desktop/pages/ticket/composables/usePersistentStates.ts'
import {
  TicketSidebarButtonBadgeType,
  type TicketSidebarEmits,
  type TicketSidebarProps,
} from '#desktop/pages/ticket/types/sidebar.ts'

import { fetchTicketLinks, linkAsset, unlinkAsset } from '../api.ts'
import { errorMessage, useAssetActions } from '../composables/useAssetActions.ts'
import { loadAssetCollections, loadAssetMeta, useAssetMeta } from '../composables/useAssetMeta.ts'

import type { AssetRecord } from '../types.ts'

const props = defineProps<TicketSidebarProps>()

const emit = defineEmits<TicketSidebarEmits>()

const { persistentStates } = usePersistentStates()

const { assetType, organization, detailAttributes, displayValue } = useAssetMeta()

const { openLink, notifyError } = useAssetActions()

const ticket = computed(() => props.context.ticket?.value)
const ticketId = computed(() => ticket.value?.internalId)

const isTicketEditable = computed(() => props.context.isTicketEditable?.value ?? false)

const assets = ref<AssetRecord[]>([])
const loading = ref(true)
const error = ref<string | null>(null)

const fetch = async () => {
  if (!ticketId.value) return

  try {
    await loadAssetMeta()
    const data = await fetchTicketLinks(ticketId.value)

    loadAssetCollections(data.assets)
    assets.value = data.links
      .filter((link) => link.link_object === 'Asset')
      .map((link) => data.assets.Asset?.[link.link_object_value])
      .filter((asset): asset is AssetRecord => !!asset)
      .sort((a, b) => a.name.localeCompare(b.name))
    error.value = null
  } catch (fetchError) {
    error.value = errorMessage(fetchError, __('The assets could not be loaded.'))
  } finally {
    loading.value = false
  }
}

onMounted(() => emit('show'))

// The ticket field "Asset" links an asset on save: reload after ticket updates.
watch(
  () => [ticketId.value, ticket.value?.updatedAt],
  () => fetch(),
  { immediate: true },
)

const unlink = async (asset: AssetRecord) => {
  try {
    await unlinkAsset(asset.id, 'Ticket', ticketId.value!, 'normal')
    await fetch()
  } catch (unlinkError) {
    notifyError(unlinkError, __('The link could not be removed.'))
  }
}

const openLinkFlyout = () =>
  openLink({
    exclude: assets.value.map((asset) => asset.id),
    organizationId: ticket.value?.organization?.internalId,
    onLink: async (assetId) => {
      await linkAsset(assetId, 'Ticket', ticketId.value!, 'normal')
      await fetch()
    },
  })

const actions = computed<MenuItem[]>(() => [
  {
    key: 'link-asset',
    label: __('Link asset'),
    icon: 'link-45deg',
    show: () => isTicketEditable.value,
    onClick: openLinkFlyout,
  },
])

const badge = computed(() =>
  assets.value.length
    ? {
        label: __('Linked assets'),
        type: TicketSidebarButtonBadgeType.Default,
        value: assets.value.length,
      }
    : undefined,
)

const subtitle = (asset: AssetRecord) =>
  [assetType(asset.asset_type_id)?.name, organization(asset.organization_id)?.name]
    .filter(Boolean)
    .join(', ')
</script>

<template>
  <TicketSidebarWrapper
    :key="sidebar"
    :sidebar="sidebar"
    :sidebar-plugin="sidebarPlugin"
    :selected="selected"
    :badge="badge"
  >
    <TicketSidebarContent
      v-model="persistentStates.scrollPosition"
      :title="sidebarPlugin.title"
      :icon="sidebarPlugin.icon"
      :actions="actions"
    >
      <CommonLoader :loading="loading" :error="error">
        <div v-if="!assets.length" class="flex flex-col gap-3">
          <CommonLabel class="text-muted!">
            {{
              $t(
                'No assets linked. Use "Link asset" to add the robot or device this ticket is about.',
              )
            }}
          </CommonLabel>
          <CommonButton
            v-if="isTicketEditable"
            size="medium"
            variant="primary"
            class="block w-full"
            @click="openLinkFlyout"
          >
            {{ $t('Link asset') }}
          </CommonButton>
        </div>

        <div v-else class="space-y-6">
          <div v-for="asset in assets" :key="asset.id" class="group space-y-1" role="group">
            <div class="flex items-center gap-2">
              <CommonLink class="grow" :link="`/assets/${asset.id}`" internal size="medium">
                {{ asset.name }}
              </CommonLink>
              <CommonButton
                v-if="isTicketEditable"
                v-tooltip="$t('Remove link')"
                icon="x-lg"
                size="small"
                variant="remove"
                class="opacity-0 group-hover:opacity-100 focus-visible:opacity-100"
                :aria-label="$t('Remove link')"
                @click="unlink(asset)"
              />
            </div>
            <CommonLabel v-if="subtitle(asset)" size="small" class="block text-muted!">
              {{ subtitle(asset) }}
            </CommonLabel>
            <div
              v-for="attribute in detailAttributes(asset)"
              :key="attribute.name"
              class="flex flex-col gap-0.5"
            >
              <CommonLabel size="small" class="block text-muted!">
                {{ $t(attribute.display) }}
              </CommonLabel>
              <CommonLabel class="wrap-break-word">{{
                displayValue(attribute, asset)
              }}</CommonLabel>
            </div>
          </div>
        </div>
      </CommonLoader>
    </TicketSidebarContent>
  </TicketSidebarWrapper>
</template>
