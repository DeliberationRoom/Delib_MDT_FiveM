# DELIB MDT Resource Communication Contract

This document is the `v1.0.0` contract for resources that talk to `DELIB_MDT`. The resource is standalone Lua 5.4 with vanilla HTML/CSS/JS NUI. It has zero ESX, QBCore, `ox_lib`, `ox_target`, or `oxmysql` dependencies.

`DELIB_MDT` owns the patrol monitor, MDT workspace, records, LPR history, ID/document cards, and `data/mdt_store.json`. `DELIB_Core` remains the optional source of live officer duty, incidents, registered peds/vehicles, traffic stops, and pursuits.

## Integration guide

1. `ensure DELIB_MDT` (or `delib_mdt`).
2. Optional: start `DELIB_Core` / `Delib_Core`, `DELIB_Interactions` / `Delib_Interact_FiveM`, and `DELIB_Notifications` / `Delib_Notifications_FiveM`.
3. Call the client or server exports below. Missing optional resources never block MDT startup.
4. Do not write `data/mdt_store.json` from another resource.

## Optional suite detection

Runtime detection tries the configured name plus common casing variants:

| Suite piece | Names tried |
| --- | --- |
| Core | `Config.CoreResourceName`, `DELIB_Core`, `Delib_Core`, `delib_core` |
| Interactions | `Config.InteractionsResourceName`, `DELIB_Interactions`, `Delib_Interact_FiveM`, `delib_interactions`, `delib_interact_fivem` |
| Notifications | `Config.NotificationsResourceName`, `DELIB_Notifications`, `Delib_Notifications_FiveM`, `delib_notifications`, `delib_notifications_fivem` |

When Interactions is running, the MDT registers `Open Police Computer` and `Toggle Patrol Monitor` vehicle actions through `WorldInteractionApi` (`RegisterAction`). `Run Plate`, `Check ID`, and `Hand Paperwork` stay on the Interactions built-in wheel so those labels appear once.

When Notifications is running, LPR hits and print confirmations go through the `Notify` export.

When Core is running, the client reads `GetLocalOfficer`, `GetSyncedIncident`, and `GetSyncedNpcs`. Duty buttons map MDT labels to Core snake_case availability (`available`, `enroute`, `on_scene`, `busy`) and `Off Duty` calls `RequestDuty(false)`. Backup / EMS / Tow buttons call Core `RequestBackup`. Call Coroner uses the Core client export `CallCoroner(ped, ctx)` (pcall-guarded) and falls back to `delib_core:client:callCoroner`. The matching server export is `CallCoroner(officerSource, { netId, x, y, z, dead })` and the server event is `delib_core:server:callCoroner`. Check ID keeps listening for `delib_mdt:client:checkId`, `delib_mdt:client:showDocuments`, and `delib_mdt:client:showId`, including when Core fires those events with a seated driver.

## Config

| Key | Default | Notes |
| --- | --- | --- |
| `OpenKey` | `F11` | Full workspace |
| `OverviewKey` / `LprKey` / `LookupKey` / `RecordsKey` / `DispatchKey` / `MapKey` | `F1` `F2` `F5` `F6` `F7` `F8` | Tab shortcuts |
| `LockKey` | `L` | Lock front plate |
| `IdCardDismissKey` | `BACKSLASH` | Approved exception to letter/number/F-key binds |
| `DevCommands` | `true` | Enables `/delib_mdt*` commands |
| `StoreFile` | `data/mdt_store.json` | Server JSON store |
| `SaveDebounceMs` | `1500` | Debounced disk writes |
| `DefaultOfficer` | Jack Villa / 923 / LSPD | Copied onto new records |
| `LprRange` | `20.0` | Metres ahead/behind |
| `LookupNearbyRange` | `25.0` | Metres for Lookup auto-suggest / nearby quick-fill |
| `WorldScanRange` | `80.0` | Metres for remembering nearby peds/vehicles into the registry |
| `RequireEmergencyVehicle` | `true` | Monitor and workspace need an emergency vehicle |

## Client exports (`PoliceComputerApi` / `PoliceComputerAppApi`)

| Export | Arguments | Result |
| --- | --- | --- |
| `ToggleMonitor` | | boolean hidden |
| `SetMonitorSuppressed` | `owner, suppressed` | none |
| `MonitorHidden` | | boolean |
| `MonitorSuppressed` | | boolean |
| `OpenWorkspace` | | boolean |
| `IsWorkspaceOpen` | | boolean |
| `GetDockState` | | `{ radarUp, scale, expanded, monitorHidden, radarHeight, compactRect, radarRect }` |
| `ShowIdCard` | `ped` | boolean |
| `ShowStateIdCard` | `ped` | boolean |
| `ShowDocuments` | `driver, vehicle` | boolean |
| `RunPlate` | `plate?` | boolean |
| `LogTow` | `plate, model, color, x, y, z, source` | boolean |
| `RegisterApp` | `id, title` | boolean |
| `CreateCase` | `summary, location, narrative` | case number (server authoritative) |
| `AttachEvidence` | `caseNumber, evidenceId, description, location, handler, action` | boolean |
| `AddFinding` | `caseNumber, heading, text` | boolean |
| `GetCaseDisposition` | `caseNumber` | `outcome\|reviewed-at` or `""` |

## Server exports (`TowLogApi` / case API)

| Export | Arguments | Result |
| --- | --- | --- |
| `LogTow` | `plate, model, color, x, y, z, source` | `{ ok, data }` |
| `CreateCase` | `summary, location, narrative` | case number |
| `AttachEvidence` | `caseNumber, evidenceId, description, location, handler, action` | boolean |
| `AddFinding` | `caseNumber, heading, text` | boolean |
| `GetCaseDisposition` | `caseNumber` | string |
| `CaseExists` | `caseNumber` | boolean |
| `GetPendingHandover` | `name` | `Citation` / `Warning` / `Report` or nil |
| `MarkHandoverDelivered` | `name` | boolean |

`HandoverApi` pending items last `Config.HandoverLifetimeSec` (default 600). Printed citations, warnings, and incident reports register a pending handover.

`GetDockState()` and `delib_mdt:client:dockState` share one table for `DELIB_Radio` (and any other docked HUD):

| Field | Type | Notes |
| --- | --- | --- |
| `radarUp` | boolean | Fly-up radar is visible above the compact MDT |
| `scale` | number | Compact MDT scale field kept for docked HUDs, `0.22`–`0.70` (default `0.46`) |
| `expanded` | boolean | Full Toughbook workspace is open |
| `monitorHidden` | boolean | Compact patrol monitor is not showing |
| `radarHeight` | number | `#radar-dock` layout height in CSS pixels above the compact patrol monitor, measured from the DOM. The dock overlaps the compact bezel by 10 pixels (`bottom: calc(100% - 10px)`). |
| `compactRect` | `{ x, y, w, h }` or nil | Live `#compact-monitor` box as fractions of the viewport (`getBoundingClientRect()`, top-left origin, 0..1). Nil until the NUI reports the first layout. |
| `radarRect` | `{ x, y, w, h }` or nil | Live `#radar-dock` box in the same viewport fractions while the fly-up radar is up and its 280 ms transition has finished. Nil when the radar is down. Slim radar is the default, so this box is shorter than the full table. |

The event fires when the compact monitor opens or closes, expands or collapses (including `toggleExpanded`), scale changes, the fly-up radar toggles, the window resizes, or the measured dock rectangles change by more than `0.001`. Stack a docked HUD on `compactRect` when `radarUp` is false, on `radarRect` when `radarUp` is true, and hide it when `expanded` or `monitorHidden` is true. Read `GetDockState()` on resource start or vehicle entry so the first paint does not wait for the next event.

## Events

| Event | Side | Payload |
| --- | --- | --- |
| `delib_mdt:server:ready` | client → server | none |
| `delib_mdt:client:state` | server → client | Bounded MDT snapshot (flat copies, no registry dump, under 50 KB) |
| `delib_mdt:client:dockState` | local client | `{ radarUp, scale, expanded, monitorHidden, radarHeight, compactRect, radarRect }` |
| `delib_mdt:server:search` | client → server | `query, mode, nearbyVehicles, lprPlate` |
| `delib_mdt:server:attachArrest` | client → server | `incidentId, arrestId` |
| `delib_mdt:server:detachArrest` | client → server | `incidentId, arrestId` |
| `delib_mdt:server:linkArrestIncident` | client → server | `arrestId, incidentId` |
| `delib_mdt:client:searchResult` | server → client | `{ people, vehicles, label }` flat copies, under 50 KB |
| `delib_mdt:server:saveRecord` | client → server | record table |
| `delib_mdt:server:saveDraft` | client → server | draft snapshot |
| `delib_mdt:client:lprAlert` | server → client | plate hit |
| `delib_mdt:client:printed` | server → client | numbered receipt |
| `delib_mdt:client:runPlate` | Interactions / export → client | `plate?, vehicle?` |
| `delib_mdt:server:runPlate` | client → server | `plate, inVehicle` |
| `delib_mdt:client:runPlateResult` | server → client | plate lookup result |
| `delib_mdt:client:handPaperwork` | Interactions → client | interaction ctx; opens the printed-paperwork picker |
| `delib_mdt:server:listPaperwork` | client → server | `{ name, handle }` |
| `delib_mdt:client:paperworkList` | server → client | `{ items, recipient, message }` printed Citation / Warning / Incident report rows |
| `delib_mdt:server:handPaperwork` | client → server | `{ id, name, handle }` |
| `delib_mdt:client:checkId` | Core / Interactions → client | seated or on-foot ctx (`entity`, `netId`, `vehicle`) |
| `delib_mdt:client:showId` | Core → client | ped handle, net id, or ctx |
| `delib_mdt:client:showDocuments` | Core → client | driver ped and vehicle |
| `delib_mdt:client:callCoroner` | MDT NUI → client | optional ctx; calls Core `CallCoroner` |
| `delib_mdt:server:deleteRecord` | client → server | record id |
| `delib_mdt:server:rememberWorld` | client → server | `{ people, vehicles }` (duty-checked, sanitized, bounded) |
| `delib_mdt:server:requestBackup` | client → server | backup kind (`Code 2`, `Code 3`, `EMS`, `Tow`, …); forwards to Core `RequestBackup` |
| `delib_mdt:server:setDuty` | client → server | MDT status label; stored as a display label |

## Store schema

`data/mdt_store.json` holds `records`, `hotlist`, `safetyFlags`, `drafts`, `towLog`, `officers`, `people`, `registryPeople`, `registryVehicles`, `customCharges`, `sequences`, `callLog`, `recentSearches`, and per-player `settings` (`radarStyle` is `slim` or `full`, default `slim`).

Incident numbers are `LSPD` + year + four-digit sequence. Other records use `CIT` / `WRN` / `ARR` prefixes. Incident reports store `suspect`, `victim`, `complainant`, `charges`, and `attachedArrestIds`. Arrest reports store `linkedIncidentId`. Evidence custody is append-only. Empty Lookup queries return nearby vehicles only; typed queries may search the historical registry.

## NUI preview

`html/index.html?preview=monitor|overview|lpr|lookup|records|incident|id|docs` renders demo state without FiveM.
