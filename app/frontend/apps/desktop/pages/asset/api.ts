// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

// The asset package has no GraphQL schema of its own: the new UI talks to the
// same REST API as the legacy UI, with the session cookie and the CSRF token
// the GraphQL client keeps up to date.

import { getCSRFToken, setCSRFToken } from '#shared/server/apollo/utils/csrfToken.ts'
import { useApplicationStore } from '#shared/stores/application.ts'

import type {
  AssetAttribute,
  AssetFilters,
  AssetLinkType,
  AssetLinksResponse,
  AssetRecord,
  AssetSearchResponse,
  AssetTypeRecord,
  AssetCollections,
} from './types.ts'

export class AssetApiError extends Error {
  status: number

  constructor(message: string, status: number) {
    super(message)
    this.status = status
  }
}

type QueryValue = string | number | boolean | null | undefined | Array<string | number>

interface RequestOptions {
  method?: 'GET' | 'POST' | 'PUT' | 'DELETE'
  query?: Record<string, QueryValue>
  body?: unknown
}

const apiPath = () => useApplicationStore().config.api_path || '/api/v1'

const buildUrl = (path: string, query?: Record<string, QueryValue>) => {
  const url = new URL(`${apiPath()}${path}`, window.location.origin)

  Object.entries(query || {}).forEach(([key, value]) => {
    if (value === undefined || value === null) return

    if (Array.isArray(value)) {
      value.forEach((item) => url.searchParams.append(`${key}[]`, String(item)))
      return
    }

    url.searchParams.set(key, String(value))
  })

  return url.toString()
}

export const assetRequest = async <T>(path: string, options: RequestOptions = {}) => {
  const { method = 'GET', query, body } = options

  const response = await fetch(buildUrl(path, query), {
    method,
    credentials: 'same-origin',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      'X-Requested-With': 'XMLHttpRequest',
      'X-CSRF-Token': getCSRFToken() || '',
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  })

  const csrfToken = response.headers.get('CSRF-Token')
  if (csrfToken) setCSRFToken(csrfToken)

  const data = await response.json().catch(() => ({}))

  if (!response.ok) {
    throw new AssetApiError(
      data?.error_human || data?.error || __('The request could not be processed.'),
      response.status,
    )
  }

  return data as T
}

export interface AssetSearchParams {
  query: string
  page: number
  perPage: number
  sortBy: string
  orderBy: 'ASC' | 'DESC'
  filters: AssetFilters
}

export const searchAssets = ({
  query,
  page,
  perPage,
  sortBy,
  orderBy,
  filters,
}: AssetSearchParams) => {
  // Same request as the legacy list: a stable secondary order by id.
  const stableSort = sortBy === 'id'

  return assetRequest<AssetSearchResponse>('/assets/search', {
    method: 'POST',
    body: {
      ...filters,
      query,
      page,
      per_page: perPage,
      sort_by: stableSort ? sortBy : `${sortBy}, id`,
      order_by: stableSort ? orderBy : `${orderBy}, ASC`,
      full: true,
    },
  })
}

export const fetchAssetTypes = async () => {
  const data = await assetRequest<{ record_ids: number[]; assets: AssetCollections }>(
    '/asset_types',
    { query: { full: true } },
  )

  return Object.values(data.assets.AssetType || {}) as AssetTypeRecord[]
}

export const fetchAssetAttributes = () => assetRequest<AssetAttribute[]>('/assets/attributes')

export const fetchOrganizations = async () => {
  const data = await assetRequest<{ record_ids: number[]; assets: AssetCollections }>(
    '/organizations',
    { query: { full: true, per_page: 1000, page: 1 } },
  )

  return data.assets
}

export const fetchAssetFacets = () => assetRequest<Record<string, string[]>>('/assets/facets')

export const fetchAllAssets = async () => {
  const data = await assetRequest<{ record_ids: number[]; assets: AssetCollections }>('/assets', {
    query: { full: true, per_page: 1000, page: 1 },
  })

  return { ids: data.record_ids, collections: data.assets }
}

export const createAsset = (values: Record<string, unknown>) =>
  assetRequest<AssetRecord>('/assets', { method: 'POST', body: values })

export const updateAsset = (id: number, values: Record<string, unknown>) =>
  assetRequest<AssetRecord>(`/assets/${id}`, { method: 'PUT', body: values })

export const deleteAsset = (id: number) =>
  assetRequest<unknown>(`/assets/${id}`, { method: 'DELETE' })

export const fetchAssetLinks = (id: number | string) =>
  assetRequest<AssetLinksResponse>(`/assets/${id}/links`)

export const fetchTicketLinks = (ticketId: number) =>
  assetRequest<AssetLinksResponse>('/links', {
    query: { link_object: 'Ticket', link_object_value: ticketId },
  })

const linkRequest = (
  method: 'POST' | 'DELETE',
  assetId: number,
  linkObject: 'Ticket' | 'Asset',
  linkObjectValue: number,
  linkType: AssetLinkType,
) =>
  assetRequest<unknown>(`/assets/${assetId}/links`, {
    method,
    body: {
      link_object: linkObject,
      link_object_value: linkObjectValue,
      link_type: linkType,
    },
  })

export const linkAsset = (
  assetId: number,
  linkObject: 'Ticket' | 'Asset',
  linkObjectValue: number,
  linkType: AssetLinkType = 'normal',
) => linkRequest('POST', assetId, linkObject, linkObjectValue, linkType)

export const unlinkAsset = (
  assetId: number,
  linkObject: 'Ticket' | 'Asset',
  linkObjectValue: number,
  linkType: AssetLinkType = 'normal',
) => linkRequest('DELETE', assetId, linkObject, linkObjectValue, linkType)

export const saveUserAssetColumns = (columns: string[] | null) =>
  assetRequest<unknown>('/users/preferences', {
    method: 'PUT',
    body: { asset_columns: columns },
  })

export const saveDefaultAssetColumns = (columns: string[]) =>
  assetRequest<{ columns: string[] }>('/assets/default_columns', {
    method: 'PUT',
    body: { columns },
  })
