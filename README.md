# DELIB MDT (FiveM)

Standalone patrol monitor and police computer for FiveM, ported from Hanson's revamped LSPDFR `LSPDFRPoliceComputer` MDT.

Compact in-car monitor, full landscape workspace, LPR, lookup, records, dispatch, map, San Andreas ID / driver documents, and server-authoritative JSON persistence. Zero framework dependencies: no ESX, QBCore, `ox_lib`, `ox_target`, or `oxmysql`.

The full export, event, and config contract lives in [`docs/API_CONTRACT.md`](docs/API_CONTRACT.md). Docked HUDs such as `DELIB_Radio` can read `GetDockState()` and listen for `delib_mdt:client:dockState`, including live `compactRect` and `radarRect` viewport fractions.

## Installation

1. Place this folder in the FiveM server `resources/` directory. The resource name can be `DELIB_MDT` or `delib_mdt`.
2. Add it to `server.cfg`:

```cfg
ensure DELIB_MDT
```

3. Optional: start `DELIB_Core` / `Delib_Core`, `DELIB_Interactions` / `Delib_Interact_FiveM`, and `DELIB_Notifications` / `Delib_Notifications_FiveM`. The MDT auto-detects those resources by common casing and stays 100% standalone when they are absent.

## Using it

Sit in an emergency vehicle.

- **Compact patrol monitor:** a dedicated ~540 px Toughbook readout in the bottom-right corner with crisp 13–15 px text. It shows unit/status, the active call, live LPR, and quick actions (`En Route`, `On Scene`, `Traffic Stop`, `Clear / Avail`, `Req Backup`). Hold `F11` to interact. `Alt+F11` expands it even while the interaction wheel has Left Alt disabled. The docked radar slides up above the bezel when radar is on. The default fly-up is a slim one-row strip; Settings can switch `radarStyle` back to the full table.
- **Full workspace:** the expanded 3-column Toughbook is unchanged. `F11` closes it back to compact. Tabs: `F7` Dispatch, `F5` Lookup, `F6` Records, `F8` Map.
- **LPR lock:** `L` holds the front plate after it leaves view.
- **ID / documents card:** San Andreas driver license / ID stays up until `\` (backslash). The card never takes NUI focus or player controls. Driver documents cycle with Left/Right arrows; `<` / `>` and drag work while the expanded MDT is open.

Overview is **Active Call First**: call type, location/postal, advisory and CAUTION text, ON CALL timer, Waypoint, End + Available, and **New Report** in the middle of the call card. Default officer is Unit `923`, `Jack Villa`, `LSPD`.

## Records

Incident reports number as `LSPD20260001`. Citations, warnings, and arrests use `CIT`, `WRN`, and `ARR` numbers. Incident reports keep separate Suspect, Victim, and Complainant sections, a charges picker, and attached Arrest Reports. Drafts autosave to the server store. VOID keeps the number; RESTORE brings the record back. PRINT writes a numbered receipt and plays a Web Audio printer sound. Simulated court records a roleplay outcome only.

Lookup auto-fill uses only a live LPR hit or a vehicle currently within `Config.LookupNearbyRange` (25 m). Historical registry plates stay searchable after the officer types a query. Search results open as compact rows; Cite / Warn / Arrest / Incident stay on the person detail. The map uses a bundled GTA V satellite image with drag-pan, scroll zoom, postal lookup, and **Center on Unit**. Officer profile fields live on Settings. F11 closes the large MDT while it is open and reopens on the last tab.

LPR History lists **only non-clean plates**: STOLEN, BOLO, WANTED, HOTLIST, REG EXPIRED, UNINSURED, LIC SUSPENDED.

## Persistence

The server owns records, cases, evidence, local hotlist, officer-safety flags, drafts, tow log, and officer profiles in `data/mdt_store.json`, saved with `SaveResourceFile` / `LoadResourceFile` and a short debounce.

## Keybinds

Letter, number, and F-keys only. The approved exception is backslash (`\`) for dismissing the ID/documents card.

## Developer commands

When `Config.DevCommands = true`:

```
/delib_mdt
/delib_mdt_monitor
/delib_mdt_id
/delib_mdt_docs
/delib_mdt_seed
```

## Tests

From the resource root:

```bash
luac5.4 -p config.lua fxmanifest.lua shared/*.lua client/*.lua server/*.lua tests/*.lua
lua5.4 tests/run_tests.lua
node --check html/app.js
```

Open `html/index.html?preview=dispatch` (or `compact`, `radar`, `radar-full`, `lookup`, `records`, `incident`, `map`, `id`, `docs`) in a browser to preview the NUI.

## Credits

- Postal data: "new postals" by BlockBa5her (MIT). See `data/POSTALS-LICENSE.txt`.
- Satellite map: CreepPork/GTAV-Maps by Ralfs Garkaklis (MIT). See `html/map/MAP-LICENSE.txt`.
- Original MDT design: Hanson's LSPDFR Police Computer.
