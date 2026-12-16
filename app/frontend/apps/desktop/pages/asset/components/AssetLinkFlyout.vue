<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'

import Form from '#shared/components/Form/Form.vue'
import type { FormSchemaField, FormSubmitData } from '#shared/components/Form/types.ts'
import { useForm } from '#shared/components/Form/useForm.ts'
import UserError from '#shared/errors/UserError.ts'

import CommonFlyout from '#desktop/components/CommonFlyout/CommonFlyout.vue'
import { closeFlyout } from '#desktop/components/CommonFlyout/useFlyout.ts'
import CommonLoader from '#desktop/components/CommonLoader/CommonLoader.vue'

import { fetchAllAssets } from '../api.ts'
import { loadAssetCollections, useAssetMeta } from '../composables/useAssetMeta.ts'

import type { AssetLinkType, AssetRecord } from '../types.ts'

interface Props {
  exclude?: number[]
  organizationId?: number | null
  withLinkType?: boolean
  onLink: (assetId: number, linkType: AssetLinkType) => Promise<unknown>
}

const props = defineProps<Props>()

const flyoutName = 'asset-link'

const { form } = useForm()

const { organization } = useAssetMeta()

const assets = ref<AssetRecord[]>([])
const loading = ref(true)
const error = ref<string | null>(null)

onMounted(async () => {
  try {
    const { ids, collections } = await fetchAllAssets()

    loadAssetCollections(collections)
    assets.value = ids.map((id) => collections.Asset?.[id]).filter((asset) => !!asset)
  } catch (fetchError) {
    error.value =
      fetchError instanceof Error ? fetchError.message : __('The assets could not be loaded.')
  } finally {
    loading.value = false
  }
})

// Assets of the same organization first (see App.AssetLinkModal#assetOptions).
const assetOptions = computed(() => {
  const exclude = (props.exclude || []).map(Number)

  const sortKey = (asset: AssetRecord) =>
    [
      props.organizationId && asset.organization_id === props.organizationId ? 0 : 1,
      organization(asset.organization_id)?.name || '',
      asset.name,
    ].join('\u0000')

  return assets.value
    .filter((asset) => asset.active && !exclude.includes(asset.id))
    .sort((a, b) => sortKey(a).localeCompare(sortKey(b)))
    .map((asset) => {
      const organizationName = organization(asset.organization_id)?.name

      return {
        value: asset.id,
        label: organizationName ? `${asset.name} (${organizationName})` : asset.name,
      }
    })
})

const schema = computed(() => {
  const fields: FormSchemaField[] = [
    {
      type: 'select',
      name: 'asset_id',
      label: __('Asset'),
      required: true,
      props: {
        options: assetOptions.value,
        noOptionsLabelTranslation: true,
        noAutoPreselect: true,
        sorting: undefined,
      },
    },
  ]

  if (props.withLinkType) {
    fields.push({
      type: 'select',
      name: 'link_type',
      label: __('Relation'),
      required: true,
      value: 'child',
      props: {
        options: [
          { value: 'child', label: __('Child of this asset') },
          { value: 'parent', label: __('Parent of this asset') },
          { value: 'normal', label: __('Related asset') },
        ],
      },
    })
  }

  return fields
})

const submit = async (data: FormSubmitData) => {
  try {
    await props.onLink(Number(data.asset_id), (data.link_type as AssetLinkType) || 'normal')
  } catch (linkError) {
    throw new UserError([
      {
        message:
          linkError instanceof Error ? linkError.message : __('The link could not be saved.'),
      },
    ])
  }

  return () => closeFlyout(flyoutName)
}
</script>

<template>
  <CommonFlyout
    :name="flyoutName"
    :header-title="__('Link asset')"
    header-icon="link-45deg"
    no-close-on-action
    :form="form"
    :footer-action-options="{
      actionLabel: __('Link'),
      actionButton: { type: 'submit', variant: 'submit', disabled: loading || !!error },
    }"
  >
    <CommonLoader :loading="loading" :error="error">
      <Form
        ref="form"
        class="pt-4 pb-6"
        should-autofocus
        :schema="schema"
        @submit="submit($event)"
      />
    </CommonLoader>
  </CommonFlyout>
</template>
