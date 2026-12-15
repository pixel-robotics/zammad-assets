// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

// Ticket sidebar of the AssetManagement package (see ticket_zoom/sidebar_asset.coffee).

import TicketSidebarAsset from '#desktop/pages/asset/components/TicketSidebarAsset.vue'
import { TicketSidebarScreenType } from '#desktop/pages/ticket/types/sidebar.ts'

import type { TicketSidebarPlugin } from './types.ts'

export default <TicketSidebarPlugin>{
  title: __('Assets'),
  component: TicketSidebarAsset,
  permissions: ['ticket.agent'],
  screens: [TicketSidebarScreenType.TicketDetailView],
  views: ['agent'],
  icon: 'asset-box-seam',
  order: 2500,
}
