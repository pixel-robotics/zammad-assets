<!-- Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE. -->

<script setup lang="ts">
import { computed, ref } from 'vue'

import Form from '#shared/components/Form/Form.vue'
import type { FormFieldValue, FormSubmitData } from '#shared/components/Form/types.ts'
import { useForm } from '#shared/components/Form/useForm.ts'
import UserError from '#shared/errors/UserError.ts'

import CommonFlyout from '#desktop/components/CommonFlyout/CommonFlyout.vue'
import { closeFlyout } from '#desktop/components/CommonFlyout/useFlyout.ts'

import { createAsset, updateAsset } from '../api.ts'
import { useAssetFormSchema } from '../composables/useAssetFormSchema.ts'

import type { AssetRecord } from '../types.ts'

interface Props {
  asset?: AssetRecord
  initialValues?: Record<string, unknown>
  onSaved?: (asset: AssetRecord) => void
}

const props = defineProps<Props>()

const flyoutName = 'asset-edit'

const { form } = useForm()

const { buildSchema } = useAssetFormSchema()

const screen = props.asset ? 'edit' : 'create'

// The fields depend on the asset type: a changed type renders the form again
//   with the values entered so far (see App.AssetEdit#typeChanged).
const values = ref<Record<string, unknown>>({ ...(props.asset || props.initialValues) })
const formKey = ref(0)

const schema = computed(() => buildSchema(screen, values.value))

const changed = (fieldName: string, newValue: FormFieldValue) => {
  if (fieldName !== 'asset_type_id') return
  if (String(newValue ?? '') === String(values.value.asset_type_id ?? '')) return

  values.value = { ...values.value, ...form.value?.values, asset_type_id: newValue }
  formKey.value += 1
}

const submit = async (data: FormSubmitData) => {
  const payload = { ...data }

  if (payload.organization_id === undefined || payload.organization_id === '') {
    payload.organization_id = null
  }

  try {
    const saved = props.asset
      ? await updateAsset(props.asset.id, payload)
      : await createAsset(payload)

    props.onSaved?.(saved)
  } catch (error) {
    throw new UserError([
      { message: error instanceof Error ? error.message : __('The asset could not be saved.') },
    ])
  }

  return () => closeFlyout(flyoutName)
}
</script>

<template>
  <CommonFlyout
    :name="flyoutName"
    :header-title="asset ? __('Edit Asset') : __('New Asset')"
    header-icon="asset-box-seam"
    size="large"
    no-close-on-action
    :form="form"
    :footer-action-options="{
      actionLabel: asset ? __('Update') : __('Create'),
      actionButton: { type: 'submit', variant: 'submit' },
    }"
  >
    <Form
      :id="`asset-edit-${formKey}`"
      :key="formKey"
      ref="form"
      class="pt-4 pb-6"
      should-autofocus
      :schema="schema"
      :initial-values="values as Record<string, FormFieldValue>"
      @changed="changed"
      @submit="submit($event)"
    />
  </CommonFlyout>
</template>
