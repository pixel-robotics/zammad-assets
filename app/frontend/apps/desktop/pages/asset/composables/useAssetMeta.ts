// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

import { computed, reactive, ref } from 'vue'

import { i18n } from '#shared/i18n.ts'

import { fetchAssetAttributes, fetchAssetTypes } from '../api.ts'

import type {
  AssetAttribute,
  AssetCollections,
  AssetFilterOption,
  AssetFilterType,
  AssetRecord,
  AssetTypeRecord,
  OrganizationRecord,
} from '../types.ts'

// Fields every asset has, whatever its type selects (see App.Asset.baseFields).
export const BASE_FIELDS = [
  'name',
  'asset_type_id',
  'organization_id',
  'serial_number',
  'note',
  'active',
]

// Shown above the field list on the asset page and in the sidebar, not as a field.
const DETAIL_SKIP = ['name', 'asset_type_id', 'organization_id', 'note', 'active']

export const DEFAULT_COLUMNS = ['name', 'asset_type_id', 'organization_id', 'serial_number']

export const NO_VALUE = 'none'

const FILTER_TYPES: Record<string, AssetFilterType> = {
  input: 'text',
  textarea: 'text',
  richtext: 'text',
  integer: 'text',
  select: 'list',
  tree_select: 'list',
  boolean: 'list',
  active: 'list',
}

// Not an object manager attribute, but a column of the legacy list as well.
const UPDATED_AT: AssetAttribute = {
  name: 'updated_at',
  display: __('Updated'),
  data_type: 'datetime',
  data_option: {},
  screens: {},
  position: 100000,
}

const attributes = ref<AssetAttribute[]>([])
const assetTypes = reactive(new Map<number, AssetTypeRecord>())
const organizations = reactive(new Map<number, OrganizationRecord>())
const loaded = ref(false)

let loading: Promise<void> | undefined

export const loadAssetCollections = (collections?: AssetCollections) => {
  Object.values(collections?.AssetType || {}).forEach((type) => assetTypes.set(type.id, type))
  Object.values(collections?.Organization || {}).forEach((organization) =>
    organizations.set(organization.id, organization),
  )
}

const load = async () => {
  const [attributeList, typeList] = await Promise.all([fetchAssetAttributes(), fetchAssetTypes()])

  attributes.value = [...attributeList].sort((a, b) => a.position - b.position)
  typeList.forEach((type) => assetTypes.set(type.id, type))
  loaded.value = true
}

export const loadAssetMeta = (force = false) => {
  if (!loading || force) {
    loading = load().catch((error) => {
      loading = undefined
      throw error
    })
  }

  return loading
}

type Translatable = string | number | boolean

const translated = (value: Translatable, translate: unknown) =>
  translate ? i18n.t(String(value)) : String(value)

interface TreeOption {
  name: string
  value: string
  children?: TreeOption[]
}

const flattenOptions = (options: unknown, translate: unknown, prefix = ''): AssetFilterOption[] => {
  if (!options) return []

  if (!Array.isArray(options)) {
    return Object.entries(options as Record<string, string>).map(([value, name]) => ({
      value: String(value),
      label: prefix + translated(name, translate),
    }))
  }

  return (options as TreeOption[]).flatMap((option) => {
    const label = prefix + translated(option.name, translate)

    return [
      { value: String(option.value), label },
      ...flattenOptions(option.children, translate, `${label} › `),
    ]
  })
}

export const useAssetMeta = () => {
  const allAttributes = computed(() => [...attributes.value, UPDATED_AT])

  const attributeByName = computed(
    () => new Map(allAttributes.value.map((attribute) => [attribute.name, attribute])),
  )

  const sortedAssetTypes = computed(() =>
    [...assetTypes.values()].sort((a, b) => a.name.localeCompare(b.name)),
  )

  const assetType = (id?: number | null) => (id ? assetTypes.get(Number(id)) : undefined)

  const organization = (id?: number | null) => (id ? organizations.get(Number(id)) : undefined)

  const customAttributes = computed(() =>
    attributes.value.filter((attribute) => !BASE_FIELDS.includes(attribute.name)),
  )

  const attributeAllowed = (attribute: AssetAttribute, assetTypeId?: number | null) => {
    if (BASE_FIELDS.includes(attribute.name)) return true

    return !!assetType(assetTypeId)?.field_names?.includes(attribute.name)
  }

  const isEmpty = (value: unknown) =>
    value === null ||
    value === undefined ||
    value === '' ||
    (Array.isArray(value) && value.length === 0)

  // The fields of the asset page and the sidebar (see App.Asset#detailAttributes).
  const detailAttributes = (asset: AssetRecord) =>
    attributes.value.filter((attribute) => {
      if (DETAIL_SKIP.includes(attribute.name)) return false
      if (attribute.screens?.view?.shown === false) return false
      if (!attributeAllowed(attribute, asset.asset_type_id)) return false

      return !isEmpty(asset[attribute.name])
    })

  const optionLabel = (attribute: AssetAttribute, value: unknown) => {
    const options = flattenOptions(attribute.data_option.options, attribute.data_option.translate)
    const option = options.find((item) => item.value === String(value))
    if (option) return option.label

    const historical = attribute.data_option.historical_options as
      | Record<string, string>
      | undefined
    if (historical?.[String(value)]) {
      return translated(historical[String(value)], attribute.data_option.translate)
    }

    return String(value)
  }

  // Display value of an asset field (see the @P helper of the legacy UI).
  const displayValue = (attribute: AssetAttribute | undefined, asset: AssetRecord): string => {
    if (!attribute) return ''

    const value = asset[attribute.name]

    if (attribute.name === 'asset_type_id') return assetType(asset.asset_type_id)?.name || ''
    if (attribute.name === 'organization_id') return organization(asset.organization_id)?.name || ''

    if (attribute.data_type === 'active') {
      return i18n.t(value === false ? __('inactive') : __('active'))
    }

    if (isEmpty(value)) return ''

    switch (attribute.data_type) {
      case 'boolean': {
        const options = (attribute.data_option.options || {}) as Record<string, string>
        const label = options[String(value)]

        if (label) return translated(label, attribute.data_option.translate ?? true)

        return i18n.t(value ? __('yes') : __('no'))
      }
      case 'select':
      case 'tree_select':
      case 'multiselect':
      case 'multi_tree_select':
        return (Array.isArray(value) ? value : [value])
          .map((item) => optionLabel(attribute, item))
          .join(', ')
      case 'date':
        return i18n.date(String(value))
      case 'datetime':
        return i18n.dateTime(String(value))
      default:
        return Array.isArray(value) ? value.join(', ') : String(value)
    }
  }

  const filterType = (column: string): AssetFilterType | undefined => {
    if (column === 'updated_at') return undefined

    const attribute = attributeByName.value.get(column)
    if (!attribute) return undefined

    if (attribute.name === 'asset_type_id' || attribute.name === 'organization_id') return 'list'

    return FILTER_TYPES[attribute.data_type]
  }

  // Options of a list filter, reduced to the values assets actually use.
  const filterOptions = (column: string, facets: string[]): AssetFilterOption[] => {
    const attribute = attributeByName.value.get(column)
    if (!attribute) return []

    let options: AssetFilterOption[]

    if (column === 'asset_type_id') {
      options = sortedAssetTypes.value.map((type) => ({ value: String(type.id), label: type.name }))
    } else if (column === 'organization_id') {
      options = [...organizations.values()]
        .sort((a, b) => a.name.localeCompare(b.name))
        .map((item) => ({ value: String(item.id), label: item.name }))
    } else if (attribute.data_type === 'active') {
      options = [
        { value: 'true', label: i18n.t(__('active')) },
        { value: 'false', label: i18n.t(__('inactive')) },
      ]
    } else if (attribute.data_type === 'boolean') {
      const labels = (attribute.data_option.options || {}) as Record<string, string>

      options = ['true', 'false'].map((value) => ({
        value,
        label: labels[value]
          ? translated(labels[value], attribute.data_option.translate ?? true)
          : i18n.t(value === 'true' ? __('yes') : __('no')),
      }))
    } else {
      options = flattenOptions(attribute.data_option.options, attribute.data_option.translate)
    }

    // Values that are used but have no option any more (e.g. an unknown organization).
    facets.forEach((value) => {
      if (value === NO_VALUE || options.some((option) => option.value === value)) return

      if (column === 'asset_type_id' || column === 'organization_id') return

      options.push({ value, label: optionLabel(attribute, value) })
    })

    options.push({
      value: NO_VALUE,
      label: i18n.t(column === 'organization_id' ? __('No organization') : __('No value')),
    })

    return options.filter((option) => facets.includes(option.value))
  }

  return {
    loaded,
    attributes,
    allAttributes,
    attributeByName,
    customAttributes,
    sortedAssetTypes,
    assetType,
    organization,
    attributeAllowed,
    detailAttributes,
    displayValue,
    filterType,
    filterOptions,
  }
}
