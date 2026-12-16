<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { computed, onActivated, ref, watch } from 'vue'
import { useRouter } from 'vue-router'

import useMetaTitle from '#shared/composables/useMetaTitle.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import CommonLoader from '#desktop/components/CommonLoader/CommonLoader.vue'
import CommonSectionContainer from '#desktop/components/CommonSectionContainer/CommonSectionContainer.vue'
import LayoutContent from '#desktop/components/layout/LayoutContent.vue'

import { AssetApiError, fetchAssetLinks, unlinkAsset } from '../api.ts'
import { errorMessage, useAssetActions } from '../composables/useAssetActions.ts'
import { loadAssetCollections, loadAssetMeta, useAssetMeta } from '../composables/useAssetMeta.ts'

import type {
  AssetCollections,
  AssetLink,
  AssetLinkType,
  AssetRecord,
  TicketRecord,
} from '../types.ts'

interface Props {
  internalId: string
}

const props = defineProps<Props>()

const router = useRouter()

const { assetType, organization, detailAttributes, displayValue } = useAssetMeta()

const { canManage, openEdit, openLinkAsset, confirmDelete, notifyError } = useAssetActions()

const assetId = computed(() => Number(props.internalId))

const links = ref<AssetLink[]>([])
const collections = ref<AssetCollections>({})
const loading = ref(true)
const error = ref<string | null>(null)

const load = async () => {
  try {
    await loadAssetMeta()
    const data = await fetchAssetLinks(assetId.value)

    loadAssetCollections(data.assets)
    collections.value = data.assets
    links.value = data.links
    error.value = null
  } catch (loadError) {
    error.value =
      loadError instanceof AssetApiError && [403, 404].includes(loadError.status)
        ? __('This asset does not exist or was deleted.')
        : errorMessage(loadError, __('The asset could not be loaded.'))
  } finally {
    loading.value = false
  }
}

load()
watch(assetId, () => {
  loading.value = true
  load()
})

let activatedBefore = false
onActivated(() => {
  if (activatedBefore) load()
  activatedBefore = true
})

const asset = computed(() => collections.value.Asset?.[assetId.value])

// The router sets the route title ("Asset") on navigation; show the asset name once it is loaded.
const { setViewTitle } = useMetaTitle()
watch(asset, (current) => {
  if (current) setViewTitle(current.name, false)
})

const linksOf = (object: string) => links.value.filter((link) => link.link_object === object)

const GROUPS: Array<{ type: AssetLinkType; label: string }> = [
  { type: 'parent', label: __('Parent assets') },
  { type: 'child', label: __('Child assets') },
  { type: 'normal', label: __('Related assets') },
]

const assetGroups = computed(() =>
  GROUPS.map((group) => ({
    ...group,
    assets: linksOf('Asset')
      .filter((link) => link.link_type === group.type)
      .map((link) => collections.value.Asset?.[link.link_object_value])
      .filter((item): item is AssetRecord => !!item)
      .sort((a, b) => a.name.localeCompare(b.name)),
  })).filter((group) => group.assets.length),
)

const SHOW_MAX = 20
const showAllTickets = ref(false)

const tickets = computed(() =>
  linksOf('Ticket')
    .map((link) => collections.value.Ticket?.[link.link_object_value])
    .filter((ticket): ticket is TicketRecord => !!ticket)
    .sort((a, b) => b.created_at.localeCompare(a.created_at)),
)

const shownTickets = computed(() =>
  showAllTickets.value ? tickets.value : tickets.value.slice(0, SHOW_MAX),
)

const ticketState = (ticket: TicketRecord) => collections.value.TicketState?.[ticket.state_id]?.name

const details = computed(() => (asset.value ? detailAttributes(asset.value) : []))

const unlink = async (object: 'Ticket' | 'Asset', id: number, linkType: AssetLinkType) => {
  try {
    await unlinkAsset(assetId.value, object, id, linkType)
    await load()
  } catch (unlinkError) {
    notifyError(unlinkError, __('The link could not be removed.'))
  }
}

const linkAsset = () => {
  if (!asset.value) return

  openLinkAsset(
    asset.value,
    linksOf('Asset').map((link) => link.link_object_value),
    load,
  )
}

const breadcrumbItems = computed(() => [
  { label: __('Assets'), icon: 'asset-box-seam', route: '/assets' },
  { label: asset.value?.name || __('Asset'), noOptionLabelTranslation: true },
])
</script>

<template>
  <LayoutContent
    name="asset-detail"
    :breadcrumb-items="breadcrumbItems"
    background-variant="primary"
  >
    <template v-if="asset && canManage()" #headerRight>
      <div class="flex items-center gap-2">
        <CommonButton
          prefix-icon="pencil"
          size="medium"
          variant="secondary"
          @click="openEdit(asset, load)"
        >
          {{ $t('Edit') }}
        </CommonButton>
        <CommonButton
          prefix-icon="trash3"
          size="medium"
          variant="danger"
          @click="confirmDelete(asset, () => router.push('/assets'))"
        >
          {{ $t('Delete') }}
        </CommonButton>
      </div>
    </template>

    <CommonLoader class="w-full" :loading="loading" :error="error">
      <section v-if="asset" class="mx-auto flex w-full max-w-5xl flex-col gap-6 px-5.5 py-3">
        <div class="flex items-center gap-4">
          <div
            class="flex size-16 shrink-0 items-center justify-center rounded-full bg-blue-200 text-blue-800 dark:bg-gray-700"
          >
            <CommonIcon name="asset-box-seam" size="medium" decorative />
          </div>
          <div class="flex flex-col gap-1">
            <CommonLabel tag="h2" size="xl" class="text-black! dark:text-white!">
              {{ asset.name }}
            </CommonLabel>
            <CommonLabel v-if="!asset.active" class="text-muted!">
              {{ $t('Inactive') }}
            </CommonLabel>
          </div>
        </div>

        <CommonSectionContainer :label="__('Details')">
          <dl class="grid grid-cols-1 gap-x-6 gap-y-3 md:grid-cols-2 @md:grid-cols-2">
            <div class="flex flex-col gap-0.5">
              <dt>
                <CommonLabel size="small" class="text-muted!">{{ $t('Type') }}</CommonLabel>
              </dt>
              <dd>
                <CommonLabel>{{ assetType(asset.asset_type_id)?.name || '-' }}</CommonLabel>
              </dd>
            </div>
            <div class="flex flex-col gap-0.5">
              <dt>
                <CommonLabel size="small" class="text-muted!">{{ $t('Organization') }}</CommonLabel>
              </dt>
              <dd>
                <CommonLink
                  v-if="organization(asset.organization_id)"
                  :link="`/organizations/${asset.organization_id}`"
                  internal
                  size="medium"
                >
                  {{ organization(asset.organization_id)?.name }}
                </CommonLink>
                <CommonLabel v-else>-</CommonLabel>
              </dd>
            </div>
            <div v-for="attribute in details" :key="attribute.name" class="flex flex-col gap-0.5">
              <dt>
                <CommonLabel size="small" class="text-muted!">{{
                  $t(attribute.display)
                }}</CommonLabel>
              </dt>
              <dd>
                <CommonLabel class="wrap-break-word">{{
                  displayValue(attribute, asset)
                }}</CommonLabel>
              </dd>
            </div>
            <div v-if="asset.note" class="flex flex-col gap-0.5 md:col-span-2">
              <dt>
                <CommonLabel size="small" class="text-muted!">{{ $t('Note') }}</CommonLabel>
              </dt>
              <dd>
                <CommonLabel class="whitespace-pre-wrap">{{ asset.note }}</CommonLabel>
              </dd>
            </div>
          </dl>
        </CommonSectionContainer>

        <CommonSectionContainer :label="__('Linked assets')">
          <div class="flex flex-col items-start">
            <CommonLabel v-if="!assetGroups.length" class="text-muted!">
              {{ $t('This asset is not linked to other assets.') }}
            </CommonLabel>
            <div
              v-for="group in assetGroups"
              :key="group.type"
              class="mb-3 flex w-full flex-col gap-1.5"
            >
              <CommonLabel tag="h3" size="small" class="text-muted!">{{
                $t(group.label)
              }}</CommonLabel>
              <ul class="flex flex-col gap-1">
                <li
                  v-for="linked in group.assets"
                  :key="linked.id"
                  class="group flex items-center gap-2"
                >
                  <CommonIcon
                    name="asset-box-seam"
                    size="xs"
                    class="shrink-0 text-muted"
                    decorative
                  />
                  <CommonLink :link="`/assets/${linked.id}`" internal size="medium">
                    {{ linked.name }}
                  </CommonLink>
                  <CommonLabel size="small" class="grow truncate text-muted!">
                    {{
                      [
                        assetType(linked.asset_type_id)?.name,
                        organization(linked.organization_id)?.name,
                      ]
                        .filter(Boolean)
                        .join(', ')
                    }}
                  </CommonLabel>
                  <CommonButton
                    v-if="canManage()"
                    v-tooltip="$t('Remove link')"
                    icon="x-lg"
                    size="small"
                    variant="remove"
                    class="opacity-0 group-hover:opacity-100 focus-visible:opacity-100"
                    :aria-label="$t('Remove link')"
                    @click="unlink('Asset', linked.id, group.type)"
                  />
                </li>
              </ul>
            </div>
            <CommonButton
              v-if="canManage()"
              prefix-icon="link-45deg"
              size="small"
              variant="secondary"
              class="mt-1"
              @click="linkAsset"
            >
              {{ $t('Link asset') }}
            </CommonButton>
          </div>
        </CommonSectionContainer>

        <CommonSectionContainer :label="__('Tickets')">
          <div>
            <CommonLabel v-if="!tickets.length" class="block text-muted!">
              {{
                $t(
                  'No tickets are linked to this asset yet. Link it from the Assets sidebar of a ticket.',
                )
              }}
            </CommonLabel>
            <ul v-else class="flex flex-col gap-1">
              <li
                v-for="ticket in shownTickets"
                :key="ticket.id"
                class="group flex items-center gap-2"
              >
                <CommonLink :link="`/tickets/${ticket.id}`" internal size="medium" class="truncate">
                  #{{ ticket.number }} {{ ticket.title }}
                </CommonLink>
                <CommonLabel v-if="ticketState(ticket)" size="small" class="grow text-muted!">
                  {{ $t(ticketState(ticket)!) }}
                </CommonLabel>
                <span v-else class="grow" />
                <CommonButton
                  v-tooltip="$t('Remove link')"
                  icon="x-lg"
                  size="small"
                  variant="remove"
                  class="opacity-0 group-hover:opacity-100 focus-visible:opacity-100"
                  :aria-label="$t('Remove link')"
                  @click="unlink('Ticket', ticket.id, 'normal')"
                />
              </li>
            </ul>
            <CommonButton
              v-if="tickets.length > SHOW_MAX"
              size="small"
              variant="secondary"
              class="mt-2"
              @click="showAllTickets = !showAllTickets"
            >
              {{ showAllTickets ? $t('Show less') : $t('Show all (%s)', tickets.length) }}
            </CommonButton>
          </div>
        </CommonSectionContainer>
      </section>
    </CommonLoader>
  </LayoutContent>
</template>
