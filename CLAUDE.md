# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Roblox avatar catalog ("Avalog") written in Luau, rebuilt on the Avalog Runway architecture. Toolchain is managed by Rokit (`rokit.toml`): lune, rojo, wally, wally-package-types, selene, darklua, stylua, asphalt, rodeo, luau-lsp, jest-roblox-cli. `scripts/check` is the verification step; `scripts/test` runs the Jest specs in `tests/`.

The conventions in this file override general guidance from installed skills (such as the `roblox-*` skills), especially for UI layout and styling, toolchain and build pipeline, module architecture, and Studio MCP usage.

## Commands

- `lune run scripts/install` — one-time setup: installs tools and Wally packages, generates `sourcemap.json`, then runs wally-package-types on `Packages/`.
- `lune run scripts/dev` — dev loop. Kills any running rojo, clears `dist/`, does one sourcemap + darklua pass, then runs in parallel: `rojo sourcemap --watch`, `darklua process src/ dist/src/ --watch`, and `rojo serve dev.project.json`. Connect Studio to the served project.
- `lune run scripts/model` — like `scripts/dev`, but transpiles only `src/` and serves `model.project.json`: the release model, `ReplicatedStorage.Avalog` without `DevPackages` or `Tests`, to upload from Studio.
- `lune run scripts/publish` — clears `dist/wally/`, regenerates the sourcemap, runs `zap`, transpiles `src/` into `dist/wally/src/`, copies `network/`, `wally.toml`, `wally.lock`, `default.project.json` and the license files next to it, and runs `wally publish` from `dist/wally` (Wally can't rename paths, so this is how transpiled code ships as `src`). It also builds `dist/Avalog.rbxm` from `release.project.json` and, after the Wally publish, drafts a GitHub release tagged with the `wally.toml` version, with the model attached and generated notes to edit before publishing it. It stops first if there are uncommitted changes, the commit isn't pushed, `gh` isn't logged in or the release exists. `--list` prints the packaged files instead.
- `lune run scripts/studio` — `rodeo run` against the place ID in the script (detached). The ID isn't set yet.
- `lune run scripts/check` — regenerates `sourcemap.json`, then runs `luau-lsp analyze` (strict typecheck of `src/`, `model/` and `tests/`), `stylua --check src model scripts tests`, and `darklua process` on `src/` and `tests/`. Every check runs even if an earlier one fails; the script exits 1 if any failed. On first run it downloads the Roblox type definitions to `.luau-lsp/globalTypes.d.luau` (gitignored). Delete that folder to get newer definitions.
- `lune run scripts/test` — runs the `tests/**/*.spec.luau` specs with Jest Roblox in the open Studio, through `jest-roblox-cli` (config in `jest.config.luau`). Needs `scripts/dev` running and synced, and the `JestRobloxRunner.rbxm` plugin installed. It starts a Run session in Studio. Specs get Jest from `@devPackages/JestGlobals`. Game output (`print`, `warn`, errors) is printed after the results. Arguments are passed on, e.g. `lune run scripts/test -t "name"`.
- `stylua src` — format (configs in `stylua.toml`; `.luaurc` disables Luau lint, strict mode on).
- `asphalt` — uploads/codegens `assets/**/*` into `src/` (see `asphalt.toml`).

## Code style

- **Name things so the code explains itself.** Use full, descriptive names for variables, fields, parameters and functions (`selectedCategory`, `isPurchasePending`, `bodyPartColors`), not abbreviations or vague names (`cat`, `flag`, `data`, `tmp`). Short names are fine for loop indices, `_` placeholders, and names used so widely in the codebase that they need no explanation: `v` for Vide, `tag`, `props`, `self`. Booleans read as questions (`isOpen`, `hasItems`, `canUndo`).
- **Don't comment unless it's genuinely necessary.** The reader is an experienced engineer who reads code fluently, so the default is no comment. Never explain what code does, restate a name, summarise a block, label sections, or narrate a change ("Added X", "Now uses Y"); if code seems to need that, rename or restructure it. Comment only when a competent reader would otherwise get it wrong: a Roblox or Tilly quirk, a workaround for an engine bug, an invariant that isn't enforced in code, or a choice that looks like a mistake but isn't. Keep those to the shortest sentence that does the job. When editing existing code, delete comments that don't meet this bar.
- **Never comment variables, constants or fields.** No comment goes above a variable or constant declaration, a table or type field, or a function parameter, even one that meets the bar above. Make the name carry the meaning instead.
- **Document functions with Luau doc comments.** When a function needs a comment, put a `--[[ ... ]]` block directly above it (no blank line) instead of `--` line comments, so luau-lsp shows it on hover and autocomplete. This applies only where the comment rules above say a comment is warranted.

    ```luau
    --[[
    Shown when autocompleting myFunction.
    ]]
    const function myFunction()
    	return nil
    end
    ```

## Testing

**Write Jest tests for every new feature, utility and helper**, as part of the same change. The work isn't done until its specs are written.

- Put specs in `tests/`, mirroring the path under `src/`: `src/utils/deepEquals.luau` → `tests/utils/deepEquals.spec.luau`. Add to the existing spec if one already covers that module or area.
- Cover the normal behavior, edge cases and failure paths (nil results, failed web requests, invalid client data).
- Reuse the fakes and mocks in `tests/support/` before writing new ones, and put new shared ones there.
- When changing existing behavior, update its specs to match.

## Architecture

### Build pipeline (important)

Source in `src/` uses non-standard Luau syntax (`const`, `@packages/...` / `@src/vendor/...` / `@src/...` aliases from `.luaurc`) and cannot be synced directly. Pipeline:

1. `darklua` (`.darklua.json`) transpiles `src/` → `dist/src/`, converting aliased requires into Roblox instance-path requires using `sourcemap.json`.
2. Rojo syncs `dist/src/` as the `avalog` ModuleScript (`src/init.luau`). `LICENSE.md` and the two licenses ship with every build: `scripts/lib/licenses.luau` writes them as ModuleScripts holding the text in a comment, which sync as a `Licenses` folder (in `Avalog`, or in `avalog` itself in the Wally package). The Wally package also includes the Markdown files. Config fields and `init.luau` methods are the license's "Public API", which games may use freely even where it would otherwise breach the license, so don't add any that turn off analytics, the backend or cosmetics. There are two hand-written project files:
    - `dev.project.json` — served by `scripts/dev`. Self-contained under `ReplicatedStorage.Avalog`, a folder built from `model/` (the `client` and `server` bootloaders) that wraps `Packages/` as `Avalog.Packages`, with `avalog` inside it. Uses `emitLegacyScripts: false`, so `*.client.luau` / `*.server.luau` files become `Script`s with `RunContext = Client` / `Server` and run from `ReplicatedStorage`.
    - `default.project.json` — the Wally package's project, written for the staged package layout: `avalog` is `src` (darklua's output) + `network` + `licenses`. `scripts/publish` stages it.
3. The sourcemap is built from `sourcemap.project.json`, a gitignored copy of `dev.project.json` with `dist/` paths mapped back to their sources, so luau-lsp and darklua see `src/` files. `scripts/lib/sourcemap.luau` generates both; don't edit it by hand.

`avalog` sits next to its Wally dependencies in both projects (dev: `ReplicatedStorage.Avalog.Packages`; Wally: the package's `_Index` folder), so darklua emits relative requires like `script.Parent.Parent.Parent.vide` that work in both. Keep it that way: if `avalog`'s nearest common ancestor with `Packages` becomes a service, darklua emits `game:GetService(...)` paths and the Wally export breaks. `src/vendor/horseman` hardcodes the same layout (`script.Parent.Parent.Parent.Parent.vide`).

So after editing `src/`, changes only reach Studio via darklua's watch output; run `scripts/dev` rather than serving manually.

### Module & bootloading

`src/` is a single module. `src/init.luau` is the public API and requires only the current realm's loader, so client code is never required on the server. It defines every method itself and forwards to `src/loader/client.luau` (`start`/`destroy` mount `ViewportGui` into `PlayerGui`, run `state` and, unless `config.disableTopbarButton` is true, add the TopbarPlus button with `utils/createTopbarButton`, synced both ways with `avalogState.open`; `open`/`setOpen`/`toggle` wrap `avalogState`) or `src/loader/server.luau` (`start`/`destroy` the server features in `src/avatar/`). Client-only methods (`isOpen`, `setOpen`, `toggle`) error on the server. `tokens` is plain data, exposed in both realms. `config` (`src/config.luau`) is the developer-facing settings table, exposed as `Avalog.config` in both realms and read at `start()`; fixed internal values go in `constants` instead. `config.themeTokens` (Tilly token name to value) is merged over the default theme when `styling/tilly` is first required, so `loader/client` requires `ViewportGui` inside `start()`: keep `styling/` and anything that requires it, including components required only for their types, out of everything the loader requires at the top level, such as `avatarState` and `promptsState`. The theme is fixed after the first `start()`. Add new API to `init.luau` and implement it in the loaders. Keep client-only requires (UI, `LocalPlayer`) out of anything `loader/server` reaches. Everything else (`components`, `guis`, `state`, `styling`, `brand`, `constants`, `config`, `assets`, `utils`, `storybook.storybook`) sits directly under `src/` and is shared.

`src/utils/` holds UI-free helpers, mostly one function per module named after it (`deepCopy`, `getProductInfo`, `playerOwnsItem`, `createPager`, ...). Those that call Roblox web APIs yield, cache per session and return nil/false on failure. Libraries are the exception: `avatarAssetTypes` (asset type groups) and `HumanoidDescriber`, a class that wraps a `HumanoidDescription` in plain, serializable `Data` (camelCase groups; accessories and equipped emotes keep Roblox's shapes). Edit through its methods (`setAssetEquipped`, `setBundleEquipped` with `getBundleAssets`, `setScale`, `setBodyPartColors`, emote slots, ...); each edit writes the description and notifies `onUpdated` listeners, and applying it to a Humanoid is up to the caller. Makeup is kept as `MakeupDescription` children of the description. It doesn't handle gear yet.

`model/client.client.luau` and `model/server.server.luau` are the bundled entry points: each requires its sibling `Packages.avalog` and calls `start()` in its realm. These scripts aren't transpiled, so use plain Luau and instance-path requires (`script.Parent.Packages.*`). Games that install the Wally package call `start()` themselves.

### UI

Built with Vide (`@packages/vide`) and Tilly (`@src/vendor/tilly`). `src/loader/client.luau` mounts `ViewportGui`; the rest lives at the top of `src/`:

- `components/` — reusable pieces. `Avalog` is the whole menu: `Catalog` plus one panel (`AvatarPanel`, `ItemPanel` or `SearchPanel`) in a shared slot. `Catalog` creates its pages when the menu first opens and keeps them while it's closed, so it reopens at the same scroll position. Panels are named `*Panel`. `AvatarPanel` is a transparent frame: while its `isStageActive` prop is true in a running game (`Avalog` passes its `isOpen` prop, so the menu can stay mounted, hidden, while closed), `utils/createAvatarStage` puts a still clone of the local character at `constants.avatarStage.position` (100k, 100k, 100k) and takes over the camera with `Scriptable`, framing the clone inside the frame's screen rect. It doesn't use a ViewportFrame, which limits resolution, lighting, physics and particles. Stories have no stage, so the preview area is empty there. `ItemSections` is the virtualized, scrolling list of item sections behind `HomePage` and `ItemsPage`; sectioned tabs should pass it their sections rather than lay out items themselves. Its row heights are computed, so they must be updated when `ItemButton`'s layout changes. `Toast` and `EmoteButton` are built from the Figma Components page but aren't used yet. `Bevel` draws the Figma bottom-only stroke by injecting a `UIGradient` into its parent that multiplies the bottom `Lip` pixels by `Color`; it adds no frames, so the parent sets its own surface, size and any padding that keeps content off the lip. `Button` owns the variants (colors, pressed, disabled); `IconButton` and `EmoteButton` wrap it.
- `guis/` — top-level GUIs and `*.story.luau` stories. `ViewportGui` mounts every non-story module here. `AvalogGui` lays `PromptOverlay` over the menu for the first prompt queued in `promptsState`, so prompts are hidden while the menu is closed. `Components.story` lays out every component variant for comparison with the Figma Components page.
- `state/` — UI state: `avalogState` (open, category, subcategory, search, sort, filters, search panel), `catalogState` (catalog search, mock items; reopening the menu keeps the loaded items unless the search changed or found nothing, and refreshes the inventory only after `markInventoryStale`, called when a purchase goes through), `avatarState` (the preview avatar as `HumanoidDescriber` data, loaded from the character on open; worn items, Customize sliders, undo, reset, purchase), `itemInfoState` (asset info for worn items, looked up in the background), `promptsState` (a queue of confirmation prompts, whose `bodyOverride` function can create custom UI in place of the `body` text: `push` returns a guid for `pop`; pressing an action pops its prompt unless `popOnPress = false`), `updatePromptState` (tells developers in Studio when Avalog is out of date)
- `styling/` — `tilly` (the shared `Tilly.new` instance, built from `brand/defaultTheme` with `config.themeTokens` merged over it: GUI roots call `tilly:mount(root)`, and `tilly:getTokens()` reads raw token values), `tag` (Vide action that applies Tilly tags through `tilly:addTags`, reactive or static)

Every component function takes a single `props` argument, even small utility components. Don't add extra positional parameters.

When passing in props to a Vide component, write props in this order:

1. Props the component defines in its `Props` type
2. A catch-all table with fields in this order:
   2.1. The Tilly `tag(...)` function
   2.2. Roblox-native properties not supported by the component
   2.3. Whitespace gap
   2.4. Vide primitives (like actions) and everything else
   2.5. Whitespace gap
   2.6. Children

When passing in props to `Vide.create` or `Vide.apply`, use the same order but without a catch-all table wrapping those fields.

Never write a props table inline, even with one item. This applies to the component's own table and to the nested `{}` of instance properties, and overrides the general rule that one-item tables may stay inline.

```luau
Button {
	variant = "primary",
	onPress = buy,
	{
		tag("w-full"),
		Name = "BuyButton",
		v.action(trackPress),
		Icon {
			icon = "cart",
		},
	},
}
```

Size with flex and tags, not `Size`. Only full-screen roots (`Avalog`, the story root) set `Size = UDim2.fromScale(1, 1)`. Tilly defaults every GuiObject to `AutomaticSize = XY`, so elements hug their content unless flex or a tag sizes them. These Roblox flex behaviours have been checked in Studio:

- Cross-axis stretch needs the layout's cross-axis flex too: `flex flex-row items-stretch content-stretch` or `flex flex-col items-stretch justify-stretch`. `items-stretch` or `self-stretch` alone stretch to the _line_, which is only as tall as its tallest item, so they do nothing. Likewise `items-center` centers within the line, so add `content-center` (rows) or `justify-center` (columns) to center in the container.
- `flex-1` (Fill) grows _and_ shrinks an item along the main axis. A `flex-1` text box or scrolling frame shrinks to the space left, so it truncates or scrolls instead of widening its parent.
- Non-wrapping text in a fixed-width parent still widens it unless the label has a `max-w-*` cap.
- A `UISizeConstraint` (`max-w-*`) doesn't cap an auto-sized `ScrollingFrame`. Cap a wrapping frame instead and make the scrolling frame `flex-1` inside it (see `ItemReel`). A scrolling frame in a flex row also needs an `h-*`.
- `flex flex-wrap gap-*` wraps items, and the gap applies between lines too (see `LoadingScroller.story`).
- A `ViewportFrame` draws GUI children and can be a flex container.

Tilly's base style rules override class defaults, and Roblox ignores an explicit property that equals the class default. So these explicit values have no effect:

- `AutomaticSize = None` (Tilly sets `XY`). Size things with flex and tags instead, or use the `auto-none` / `auto-x` / `auto-y` / `auto-xy` tags. Explicit `X`/`Y` values still work.
- `BackgroundTransparency = 0` (Tilly sets `1`). Use a `bg-*` tag; non-zero transparencies still work. To darken a surface (like a bevel lip) without a token, multiply it with a constant `UIGradient` color.
- `TextYAlignment = Center` (Tilly sets `Top`). Use the `align-middle` tag, with an `h-*` tag for the Figma line height (`h-6` for 16px text, `h-7` for 18px).

Style text with tags (`text-base text-gray-100 font-semibold`), not `FontFace`/`TextColor3`. The vendored Tilly supports composite properties: tags that set one component (`font-*` family and weight, `w-*`/`h-*`, `min-*`/`max-*`, insets) combine through a generated compound-selector rule, and a lone `h-6` leaves the width automatic. It also resolves multi-token values like `shadow-lg`.

- `brand/` — Avalog's branding: `defaultTheme`, the default theme tokens. Everything in it is covered by `BRAND-AND-SERVICES-LICENSE.md` instead of the MPL, so put only brand material there, start each file with the same license notice, and keep other code out

Catalog search uses `AvatarEditorService:SearchCatalog` when the game is running. Stories, edit mode and the `useMockCatalog` dev flag use mock items instead.

### Networking

All client-server networking goes through [Zap](https://zap.redblox.dev). Don't create `RemoteEvent`s or `RemoteFunction`s by hand.

- `net.zap` is the schema. `zap` (run by `scripts/dev`) generates `network/client.lua` and `network/server.lua` (gitignored), required as `@net/client` and `@net/server`. Rerun `zap` after editing `net.zap`.
- Keep `@net/server` out of anything the client requires, and `@net/client` out of anything `loader/server` reaches.
- Zap has no Roblox `Enum` type, so enums are sent as their `Value` (`u16`) and turned back with `Enum.X:FromValue`, rejecting unknown values.
- Server handlers live in `src/avatar/` as modules with `start`/`destroy`, started by `loader/server`. Treat client data as untrusted: give arrays and strings bounds in the schema and check the rest (enums, ranges, NaN) before using it.
- Current events: `getAppConfig` and `appConfigUpdated` (`cloud/server`, see below), `promptPurchase` (`avatar/checkout`: the server opens every purchase prompt, single or bulk, so it knows which sales came from Avalog), `reportPurchases` (`avatar/salesTracking`: the client reports which prompted items were bought, since the server can't listen to `PromptBulkPurchaseFinished`), `requestCosmetic` (`avatar/cosmeticModels`: loads a cosmetic's model for the client preview), `setLocked` (`avatar/avatarLock`, server to client: a locked player can't open the menu and their `updateAvatar` is ignored), `recordMenuOpen` (`cloud/usageReporting`), `getPermissions` (`permissions/server`: third-party asset loading (probed by loading the model of the app config's `avalogSparkles` cosmetic (`constants.permissions.probeCosmeticId`) with `AssetService:LoadAssetAsync` in live servers; the first try waits for the app config unless HTTP is off, the callback waits for the first try, and failures are retried forever, firing `permissionsUpdated` once it works; it's skipped in Studio, where group-owned games can't load group-owned public assets and each failed load warns, so there `canVerifyThirdPartyAssets` is false and the blocker shows the row as a reminder that doesn't block), HTTP, Studio DataStore access when persistence is on, and whether Avalog is sandboxed; third-party sales can't be read, since the Game Settings toggle doesn't change `Workspace.AllowThirdPartySales`, so the blocker only shows it as an unchecked reminder; the client stores them in `src/permissions` from `state/permissionsState`, and `AvalogGui` lays `PermissionBlocker` over the open menu while any is missing) and `updateAvatar`. The client sends the preview avatar when the menu closes, if it changed since it loaded (`avatar/uploadAvatar`, from `avatarState`); `avatar/avatarSync` clamps scales to `constants.avatar.scaleLimits` and applies it to the character with `ApplyDescriptionReset`, one at a time per player, keeping only the latest pending one. It waits for the first permission check (`permissions.awaitChecked`), and while `permissions.canApplyAvatars` is false (third-party assets known to be off) it still saves avatars but withholds them, applying each player's latest one once the permission is granted; the client preview (`avatarState.previewAvatar`) shows the character as it is meanwhile.
- `src/cloud` holds the app config served by avalog-cloud (`/app-config.json` under `constants.cloud.baseUrl`: localhost:5173 in Studio sessions of the development place, getavalog.com otherwise), typed to match its `AppConfigSchema`, in a Vide source. `cloud/server` (server only) fetches it on start and every 15 minutes, and fires `appConfigUpdated` when it changes; the client's `state/appConfigState` calls `getAppConfig` on start and on each `appConfigUpdated`. The server needs HTTP requests enabled. Analytics (`cloud/usageReporting` and `cloud/salesReporting`, server only) run while `cloud/isAnalyticsEnabled` is true: everywhere except Studio outside the development place, so Studio reports go only to localhost. Analytics is required by `BRAND-AND-SERVICES-LICENSE.md`, so don't add a setting to turn it off. `cloud/usageReporting` posts usage to `/api/usage` every 15 minutes and on shutdown: menu opens and open seconds (from `recordMenuOpen`, counting at most one open per player per second), player joins and play seconds, and players seen for the first time in the server. It keeps running totals plus the totals last reported, and posts the difference; a successful post advances the reported totals, so a failed one is covered by the next. Time still running is counted up to each report.
- Item sales: `avatar/checkout` opens every purchase prompt (at most one request per player every 3 seconds) and hands its items to `avatar/salesTracking`, which checks their prices and then whether the player owns them, while the prompt is open. Limiteds (`IsLimited`, `IsLimitedUnique` or `CollectiblesItemDetails.IsLimited`) and items without a `UserBasePriceInRobux` are skipped; normal UGC items also have collectible fields, so those don't mark a limited. The price is `UserBasePriceInRobux` (bundle product info has no `PriceInRobux`), minus the `RobloxPlusSubscription` discount's `AmountInRobux` when the player has Plus. When the client's `reportPurchases` says a tracked item was bought (waiting for those checks first, and taking one report per prompt), it's a sale if the player owns it a second later. The report can't be trusted, so the ownership checks either side are the proof, and they also dedupe: an owned item is never tracked again. Studio test purchases don't grant ownership, so in Studio `constants.cloud.isSaleOwnershipSpoofed` (`RunService:IsStudio() and true`; change `true` to test real checks) treats prompted items as unowned before and owned after. Each sale also reports the item's `Enum.AssetType`/`Enum.BundleType` name (from the same product info, `"Unknown"` if missing) and where in the catalog it was last picked (`state/itemOriginState`: category, subcategory, search query, whether featured), sent with `promptPurchase` and checked against `constants.categories` on the server; items not picked this session report empty values. `cloud/salesReporting` posts each sale to `/api/sales` once, without retrying. Both reports send `avalogVersion`.
- Cosmetics are the app config's `cosmeticItems` plus the built-in `groupCosmetic`, from `config.groupCosmetic` (`groupId` defaults to the game's group, and without one there's no group cosmetic; `modelId` is an asset id). The catalog lists the group cosmetic first, then the app config's required `shownCosmetics` in order (`cloud.getShownCosmetics`); unlisted cosmetics can still be worn. Cosmetics are keyed by their `id` (stored in `Data.cosmetics`); read the numeric ids through `cloud.modelAssetId`, `linkedAssetId` and `groupId`. The app config's `featuredItems` lead home sections with `withFeaturedItems` ("Featured"); `config.promotedItems` fill the "By this developer" section (`promoted`, first by default and hidden while empty; the client loader reloads it on `start()`, after games set the config), the app config's optional `homeSectionOrdering` (section ids from `constants.homeSections`) orders the Home page unless `config.homeSectionOrdering` is set (`utils/orderHomeSections`: listed ids first, the rest after in default order), and `latestVersion` and the optional `latestFeatures` drive the out-of-date prompt (`state/updatePromptState`): in Studio only, it pushes a prompt listing the features once per newer version, on start or whenever a refreshed config brings one. Catalog-less cosmetics take their name from the model's asset info. Bundle-linked cosmetics are skipped for now. Each is an `Accessory` model loaded on demand with `AssetService:LoadAssetAsync` by `avatar/cosmeticModels` into the replicated `AvalogCosmetics` folder (cached, retried on failure), and worn as an extra `AccessoryDescription` with `Instance` set (`HumanoidDescriber.createDescription(data, accessories)`). Linked cosmetics apply while their catalog asset is worn; catalog-less ones are ids in `Data.cosmetics`. `SetAccessories` deletes instance-based `AccessoryDescription`s, so they're added after it, and reads skip accessories with `AssetId` 0. The server applies only cosmetics the player can use (group member, or owner of the linked asset); a locked linked cosmetic leaves its catalog asset off too. It lists worn locked ones in the Humanoid's `AvalogLockedCosmetics` attribute, so the client puts them (and their linked assets) back when it reads the avatar from the character. The saved avatar keeps everything. The client preview gets models through `requestCosmetic` (`avatar/cosmeticPreviewModels`) and can try on locked cosmetics. In Studio outside the development place (`constants.cosmetics.isLoadingDisabled`), no cosmetic models load: worn ones are listed on the Humanoid with the locked ones so saving keeps them, and equipping a catalog-less cosmetic pushes a prompt instead.
- `src/playerData/` (server only, started by `loader/server` right after `permissions/server`) saves player data with Skilift in the `Avalog2PlayerData` DataStore, one session per player, pulling every 120 seconds to save DataStore calls. Data must be JSON, so `savedAvatar` stores enums as their `Value` and colors as hex. `avatarSync` saves each avatar it receives and applies the saved one on every `CharacterAppearanceLoaded`. Skilift's `updated` also fires on every pull, so don't apply data from it. `config.persistenceEnabled = false` turns it off entirely. There's deliberately no session locking, since games install this as a package; a bad Skilift session must `warn()` whenever a load or save is dropped.

### Packages

- `Packages/` — Wally dependencies (`wally.toml`; gitignored, realm shared), aliased as `@packages/...`.
- `DevPackages/` — Wally dev dependencies (Jest; gitignored), aliased as `@devPackages/...`. Only `dev.project.json` mounts it and `tests/`, so neither is in the Wally export.
- `src/vendor/` — vendored in-repo libraries (`horseman`, `stator`, `tilly`) aliased as `@src/vendor/...`. `tilly` applies tag-based styling through a Roblox `StyleSheet` using tokens; `horseman` provides Vide components.

## MCP servers

### Roblox Studio

Use it to check runtime behavior, which `scripts/check` can't cover: run play tests, read console output, and inspect the live DataModel.

- **`src/` is the source of truth for code.** Studio shows the transpiled `dist/` output synced by Rojo, so make script fixes in `src/`. Script edits made in Studio can be overwritten and won't reach git.
- **Check the sync first.** Runtime results only reflect your edits if `lune run scripts/dev` is running and Studio is connected to it. Otherwise you may be testing stale code.
- **Map instance paths back to source** using the tree in `dev.project.json`, e.g. `ReplicatedStorage.Avalog.Packages.avalog.components` → `src/components`, `ReplicatedStorage.Avalog.client` → `model/client.client.luau`.
- **Unsynced content lives only in the place.** Rojo manages only the mapped folders under `ReplicatedStorage`, `ServerScriptService`, and `StarterPlayer`. Anything else, such as `Workspace`, isn't in git, and changes last only if the place is saved. Ask before saving or publishing.
- **Clean up.** Stop any play test you started, and revert temporary instances or attribute changes.
- **Report what was verified.** If Studio isn't available, say the change wasn't tested at runtime.

### Figma

The design file is [Avalog](https://www.figma.com/design/5ZzMNxX5m1KUfWWpYaQUba/Avalog?node-id=4107-264) (file key `5ZzMNxX5m1KUfWWpYaQUba`). The `Avalog` page holds the screens; the `Components` page holds their component variants. Use it when given a figma.com link or asked to implement or compare against a design.

- **Treat Figma output as a reference.** Never paste generated code. Rebuild the design with Vide, Tilly, and existing components (see UI).
- **Map design values to tokens.** Use `src/brand/defaultTheme.luau` and the Tilly defaults instead of hardcoding values. If a value has no matching token, ask whether to add one.
- **Reuse before creating.** Check `src/components` and `src/vendor/horseman` first.
- **Assets go through `assets/` and `asphalt`.** Don't hardcode new `rbxassetid://` IDs. `src/assets.luau` is a placeholder with empty IDs until `asphalt sync cloud` is run.
- **Check the result.** Use a story or the Roblox Studio MCP to compare the UI with the design at more than one viewport size.
