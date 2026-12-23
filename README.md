# AssetManagement – Zammad package

[![Build Status](https://drone.logivations.com/api/badges/pixel-robotics/zammad-assets/status.svg?ref=refs/heads/master)](https://drone.logivations.com/pixel-robotics/zammad-assets)

Assets (robots, chargers, sensors, …) for Zammad. Admins create asset types and assets in the
UI, agents link assets to tickets, and assets can be linked to each other as parent, child or related asset.

Built for Zammad 7.3.1, commit `0ea7dd4f` (the image `ghcr.io/zammad/zammad:7.3.1-0033`), for the legacy (CoffeeScript)
agent UI and the new (Vue) desktop UI.

## What it adds

| Where | What |
|---|---|
| Admin → System → Objects → **Asset** | The asset fields, edited like ticket fields: any field type, required, default, position, screens. Name, Type, Organization and Active are system fields; Serial number and Note can be changed or removed. |
| Admin → Manage → Asset Types | Types and the asset fields each type shows (**Fields**). Fields that no type selects stay hidden except the system fields, Serial number and Note. |
| Left navigation → Assets | List and search. Every column has a filter (funnel; Ctrl+click on the header opens it, Shift+click clears it). **Columns** chooses and orders the columns per user; admins can make their choice the default for everybody. Right click on a row: Open, Edit, Link asset, Delete. Admins see **New Asset**. |
| Asset page (`#asset/<id>`) | Fields, parent/child/related assets, linked tickets. Admins: Edit, Delete, Link asset. |
| Ticket → Assets sidebar | Linked assets with their fields. Agents link and unlink assets. |
| Ticket field **Asset** | Tree select (organization → asset) on ticket create and edit, for agents and customers, in every UI and the API. The package keeps its options in sync with the active assets; the asset chosen there is linked to the ticket, a changed choice moves the link. |
| Password fields | An eye button in every password field of the legacy UI shows or hides the typed password. The new UI has it already. |
| Permission `admin.asset` | Manage assets and types, link assets to each other. Included in the Admin role. |

Agents (`ticket.agent`) can read assets and link them to tickets they may update. Customers see no asset pages, only the names in the ticket field.

Links are stored in Zammad's own `links` table (`Link::Object` `Asset`). The core ticket link widgets of the legacy and
the new UI only show ticket and knowledge base links, so asset links stay out of them. The mobile UI does not show assets.

### New desktop UI (Vue)

The same functions for agents, in `app/frontend/apps/desktop/` (picked up by the plugin directories of the new UI, no core
file is changed):

| Where | What |
|---|---|
| Left navigation → **Assets** (`/assets`) | List and search, sorting by a click on the column header. Every column has a filter (funnel; Ctrl+click on the header opens it, Shift+click clears it). **Columns** chooses and orders the columns (drag and drop, or Alt+↑/↓), stored in the same user preference as in the legacy UI; admins can make their choice the default. Row menu and right click: Open, Edit, Link asset, Delete. Admins see **New Asset**. |
| Asset page (`/assets/<id>`, also `/asset/<id>`) | Fields, parent/child/related assets, linked tickets. Admins: Edit, Delete, Link asset. |
| Ticket → **Assets** sidebar | Linked assets with their fields. Agents link and unlink assets. |
| Ticket field **Asset** | A regular object attribute, works without anything else. |

The admin settings (Objects → Asset, Manage → Asset Types) stay in the legacy admin interface, as all admin settings of
Zammad 7.3. The Vue pages use the REST API below (`GET /assets/attributes` gives them the asset fields), the forms use the
field types of the new UI. Asset pages are not kept as taskbar tabs: the taskbar of the new UI knows only core objects.

## REST API

All under `/api/v1`, token auth (`Authorization: Token token=…`).

| Method | Path | Permission |
|---|---|---|
| GET | `/asset_types`, `/asset_types/:id`, `/asset_types/search?query=` | `ticket.agent` or `admin.asset` |
| POST, PUT, DELETE | `/asset_types`, `/asset_types/:id` | `admin.asset` |
| GET | `/assets`, `/assets/:id`, `/assets/search?query=` | `ticket.agent` or `admin.asset` |
| POST, PUT, DELETE | `/assets`, `/assets/:id` | `admin.asset` |
| GET | `/assets/:id/links` | `ticket.agent` or `admin.asset` |
| POST, DELETE | `/assets/:id/links` | ticket: update access to the ticket; asset: `admin.asset` |
| GET | `/assets/facets` (values of the list fields that assets use) | `ticket.agent` or `admin.asset` |
| GET | `/assets/attributes` (asset fields with their screens for the current user) | `ticket.agent` or `admin.asset` |
| PUT | `/assets/default_columns` `{ "columns": [...] }` | `admin.asset` |

Asset fields are plain attributes of the asset, named as in Objects. `/assets/search` also filters by them:
`{ "query": "...", "forks": ["short"], "serial_number": "PR-" }` (text fields: contains, list fields: any of, `none` =
empty).

```json
POST /api/v1/assets
{ "name": "AMR10", "asset_type_id": 1, "organization_id": 2, "serial_number": "PR-0010",
  "hardware_version": "V3", "forks": "short" }

POST /api/v1/assets/1/links
{ "link_object": "Ticket", "link_object_value": 42 }
{ "link_object": "Asset", "link_object_value": 7, "link_type": "child" }
```

`link_type` says what the other object is for this asset: `child`, `parent` or `normal` (related). Ticket links are
always `normal`. A type that is still used by assets cannot be deleted (422).

## Build and deploy

The `Dockerfile` starts from the official Zammad image (`ZAMMAD_IMAGE`, now `ghcr.io/zammad/zammad:7.3.1-0033`), puts
the `.zpm` into `packages/install/`, unpacks it, installs the node modules of the base image's `package.json` and
precompiles both UIs: the legacy assets and the new (Vite) UI with the Vue pages of the package. `zammad-init` registers
the package and runs its migrations when the stack starts.

```bash
docker build -t zammad-assets:dev .
docker build --build-arg ZAMMAD_IMAGE=ghcr.io/zammad/zammad:<tag> -t zammad-assets:dev .   # another Zammad version
```

Drone (`.drone.yml`) builds `quay.io/logivations/hardware-helpdesk`: `latest` and `latest_<commit>` from `master`,
`<version>` from a tag `v<version>`, and a build without push for pull requests.

In `zammad-docker-compose`, point the stack at the image and recreate it:

```bash
IMAGE_REPO=quay.io/logivations/hardware-helpdesk
VERSION=1.0.0
docker compose up -d
```

Only the Zammad containers use this image; PostgreSQL, Redis, Memcached and Elasticsearch stay the standard images.

## Development

Against a running `zammad-docker-compose` stack (project `zammad-local`, override with `COMPOSE_PROJECT`):

```bash
./script/dev_sync.sh            # Ruby changes: copy files, run package migrations, restart
./script/dev_sync.sh --assets   # also CoffeeScript/eco/CSS: precompile the legacy UI assets
./script/dev_sync.sh --vite     # also the Vue pages: build the new UI (installs node modules once)
```

`dev_assets.sh` copies a `node` binary into the Rails container (the runtime image has none) and runs
`assets:precompile` (with `--vite` including the Vite build), then copies the new files to the nginx container. Everything is lost when the
containers are recreated; the image build is the real install path.

## Zammad upgrades

Zammad has no extension point for new Objects, so the package hooks into internals that a new Zammad version may
change. Before an upgrade, build the image with the new Zammad commit and check these locally:

- `ObjectManager.list_objects` / `list_frontend_objects` (prepended in `config/initializers/asset_management.rb`)
- `App.UiElement.object_manager_attribute.dataScreens` (screens of new Asset fields, `asset_object_manager.coffee`)
- `App.ControllerTable#renderEmptyList` and the `.js-sort` header click (asset list filters)
- `Transaction::Backend::Sync` (linking the asset of the ticket field)
- New UI: the plugin directories (`pages/*/routes.ts`, `TicketSidebar/plugins/`, `initializer/assets/*.svg`), the route
  meta `mainNavigation`, and the components the Vue pages use (`CommonSimpleTable`, `CommonFlyout`, `CommonPopover`,
  `Form`, `getFieldFromAttribute`). The image build fails on a broken import; `pnpm exec vue-tsc --noEmit` in a Zammad
  checkout with `app/frontend` of this package copied in finds the rest.

## Uninstall

Move the `.zpm` from `packages/install/` to `packages/uninstall/` and build again: `zammad-init` runs the down
migration, which drops `assets` and `asset_types`, removes the asset links and the `admin.asset` permission.

## License

AGPL-3.0, like Zammad: users of the instance are entitled to the source of this package.
