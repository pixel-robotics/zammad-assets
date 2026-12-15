// Copyright (C) 2026 Logivations GmbH. AGPL-3.0, see LICENSE.

import type { FormSchemaField } from '#shared/components/Form/types.ts'
import getFieldFromAttribute, {
  transformResolvedFieldForScreen,
} from '#shared/entities/core/attributes/form/getFieldFromAttribute.ts'
import type { ScreenConfig } from '#shared/entities/core/attributes/types/resolver.ts'
import type { EntityAttribute } from '#shared/entities/core/attributes/types/store.ts'
import type { EnumObjectManagerObjects } from '#shared/graphql/types.ts'
import log from '#shared/utils/log.ts'

import { useAssetMeta } from './useAssetMeta.ts'

import type { AssetAttribute } from '../types.ts'

// `Asset` is an object of this package: the generated GraphQL enum does not know it.
export const ASSET_OBJECT = 'Asset' as EnumObjectManagerObjects

export type AssetFormScreen = 'create' | 'edit'

const toEntityAttribute = (attribute: AssetAttribute): EntityAttribute => ({
  name: attribute.name,
  display: attribute.display,
  dataType: attribute.data_type,
  dataOption: attribute.data_option as EntityAttribute['dataOption'],
  isInternal: false,
  screens: attribute.screens,
})

export const useAssetFormSchema = () => {
  const { attributes, attributeAllowed, sortedAssetTypes, organization } = useAssetMeta()

  const typeField = (attribute: AssetAttribute, currentTypeId?: number): FormSchemaField => ({
    type: 'select',
    name: attribute.name,
    label: attribute.display,
    props: {
      noOptionsLabelTranslation: true,
      noAutoPreselect: true,
      clearable: false,
      options: sortedAssetTypes.value
        .filter((type) => type.active || type.id === currentTypeId)
        .map((type) => ({ value: type.id, label: type.name })),
    },
  })

  const organizationField = (
    attribute: AssetAttribute,
    currentOrganizationId?: number | null,
  ): FormSchemaField => {
    const current = organization(currentOrganizationId)

    return {
      type: 'organization',
      name: attribute.name,
      label: attribute.display,
      props: {
        clearable: true,
        options: current
          ? [
              {
                value: current.id,
                label: current.name,
                organization: { active: current.active ?? true },
              },
            ]
          : [],
      },
    }
  }

  const resolveField = (attribute: AssetAttribute, values: Record<string, unknown>) => {
    if (attribute.name === 'asset_type_id') {
      return typeField(attribute, values.asset_type_id as number | undefined)
    }

    if (attribute.name === 'organization_id') {
      return organizationField(attribute, values.organization_id as number | null | undefined)
    }

    try {
      const field = getFieldFromAttribute(ASSET_OBJECT, toEntityAttribute(attribute))

      // Relations are resolved by the core workflow, which does not know assets.
      delete field.relation

      return field
    } catch (error) {
      log.warn(`Asset field ${attribute.name} is not supported in this view.`, error)
      return undefined
    }
  }

  // The fields of the create/edit form for the given asset type
  //   (see App.Asset.formAttributes and the screens of the legacy form).
  const buildSchema = (screen: AssetFormScreen, values: Record<string, unknown>) =>
    attributes.value.reduce<FormSchemaField[]>((schema, attribute) => {
      const screenConfig = attribute.screens?.[screen]
      if (screenConfig?.shown === false) return schema
      if (!attributeAllowed(attribute, values.asset_type_id as number | undefined)) return schema

      const field = resolveField(attribute, values)
      if (!field) return schema

      if (screenConfig) transformResolvedFieldForScreen(screenConfig as ScreenConfig, field)

      if (attribute.name === 'name' || attribute.name === 'asset_type_id') field.required = true

      schema.push(field)
      return schema
    }, [])

  return { buildSchema }
}
