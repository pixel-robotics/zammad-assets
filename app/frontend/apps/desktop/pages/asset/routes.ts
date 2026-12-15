// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

import type { RouteRecordRaw } from 'vue-router'

const routes: RouteRecordRaw[] = [
  {
    path: '/assets',
    name: 'AssetList',
    component: () => import('./views/AssetList.vue'),
    meta: {
      title: __('Assets'),
      icon: 'asset-box-seam',
      requiresAuth: true,
      requiredPermission: ['ticket.agent', 'admin.asset'],
      mainNavigation: true,
      order: 400,
      pageKey: 'assets',
      level: 1,
    },
  },
  {
    path: '/assets/:internalId(\\d+)',
    alias: '/asset/:internalId(\\d+)',
    name: 'AssetDetailView',
    props: true,
    component: () => import('./views/AssetDetail.vue'),
    meta: {
      title: __('Asset'),
      requiresAuth: true,
      requiredPermission: ['ticket.agent', 'admin.asset'],
      level: 2,
    },
  },
]

export default routes
