// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

import { NotificationTypes } from '#shared/components/CommonNotifications/types.ts'
import { useNotifications } from '#shared/components/CommonNotifications/useNotifications.ts'
import { useConfirmation } from '#shared/composables/useConfirmation.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import { useFlyout } from '#desktop/components/CommonFlyout/useFlyout.ts'

import { deleteAsset, linkAsset } from '../api.ts'

import type { AssetLinkType, AssetRecord } from '../types.ts'

export const ASSET_MANAGE_PERMISSION = 'admin.asset'

export const ASSET_READ_PERMISSION = ['ticket.agent', 'admin.asset']

export const errorMessage = (error: unknown, fallback: string) =>
  error instanceof Error && error.message ? error.message : fallback

// Must be called in a setup context: it registers the flyouts of the page.
export const useAssetActions = () => {
  const { hasPermission } = useSessionStore()
  const { notify } = useNotifications()
  const { waitForConfirmation } = useConfirmation()

  const canManage = () => hasPermission(ASSET_MANAGE_PERMISSION)

  const editFlyout = useFlyout({
    name: 'asset-edit',
    component: () => import('../components/AssetEditFlyout.vue'),
  })

  const linkFlyout = useFlyout({
    name: 'asset-link',
    component: () => import('../components/AssetLinkFlyout.vue'),
  })

  const openEdit = (asset: AssetRecord | undefined, onSaved?: (asset: AssetRecord) => void) =>
    editFlyout.open({ asset, onSaved })

  const openCreate = (
    initialValues: Record<string, unknown> = {},
    onSaved?: (asset: AssetRecord) => void,
  ) => editFlyout.open({ initialValues: { active: true, ...initialValues }, onSaved })

  const openLink = (options: {
    exclude?: number[]
    organizationId?: number | null
    withLinkType?: boolean
    onLink: (assetId: number, linkType: AssetLinkType) => Promise<unknown>
  }) => linkFlyout.open(options)

  // Link another asset to this one, as parent, child or related asset.
  const openLinkAsset = (asset: AssetRecord, exclude: number[], onDone?: () => void) =>
    openLink({
      exclude: [asset.id, ...exclude],
      organizationId: asset.organization_id,
      withLinkType: true,
      onLink: async (otherId, linkType) => {
        await linkAsset(asset.id, 'Asset', otherId, linkType)
        onDone?.()
      },
    })

  const confirmDelete = async (asset: AssetRecord, onDeleted?: () => void) => {
    const confirmed = await waitForConfirmation(
      __(
        'Do you really want to delete this asset? Its links to tickets and other assets are removed as well.',
      ),
      { buttonLabel: __('Delete'), buttonVariant: 'danger', headerTitle: __('Delete asset') },
    )
    if (!confirmed) return

    try {
      await deleteAsset(asset.id)
      notify({ type: NotificationTypes.Success, message: __('The asset was deleted.') })
      onDeleted?.()
    } catch (error) {
      notify({
        type: NotificationTypes.Error,
        message: errorMessage(error, __('The asset could not be deleted.')),
      })
    }
  }

  const notifyError = (error: unknown, fallback: string) =>
    notify({ type: NotificationTypes.Error, message: errorMessage(error, fallback) })

  return {
    canManage,
    openEdit,
    openCreate,
    openLink,
    openLinkAsset,
    confirmDelete,
    notifyError,
    notify,
  }
}
