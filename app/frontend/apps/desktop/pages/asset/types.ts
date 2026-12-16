// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

export type AssetValue = string | number | boolean | null | undefined | string[]

export interface AssetRecord {
  id: number
  name: string
  asset_type_id: number
  organization_id: number | null
  active: boolean
  note?: string | null
  updated_at?: string
  [attribute: string]: AssetValue
}

export interface AssetTypeRecord {
  id: number
  name: string
  field_names: string[]
  note?: string | null
  active: boolean
}

export interface OrganizationRecord {
  id: number
  name: string
  active?: boolean
}

export interface TicketRecord {
  id: number
  number: string
  title: string
  state_id: number
  created_at: string
}

export interface TicketStateRecord {
  id: number
  name: string
}

export interface AssetCollections {
  Asset?: Record<string, AssetRecord>
  AssetType?: Record<string, AssetTypeRecord>
  Organization?: Record<string, OrganizationRecord>
  Ticket?: Record<string, TicketRecord>
  TicketState?: Record<string, TicketStateRecord>
  [model: string]: Record<string, unknown> | undefined
}

export interface AssetScreen {
  shown?: boolean
  required?: boolean
  null?: boolean
  [key: string]: unknown
}

export interface AssetAttribute {
  name: string
  display: string
  data_type: string
  data_option: Record<string, unknown>
  screens: Record<string, AssetScreen>
  position: number
}

export type AssetLinkType = 'normal' | 'parent' | 'child'

export interface AssetLink {
  link_type: AssetLinkType
  link_object: 'Ticket' | 'Asset' | string
  link_object_value: number
}

export interface AssetLinksResponse {
  links: AssetLink[]
  assets: AssetCollections
}

export interface AssetSearchResponse {
  record_ids: number[]
  assets: AssetCollections
  total_count: number
}

export type AssetFilterType = 'text' | 'list'

export type AssetFilters = Record<string, string | string[]>

export interface AssetFilterOption {
  value: string
  label: string
}
