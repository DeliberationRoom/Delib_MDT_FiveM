DelibMdt = DelibMdt or {}

local World = DelibMdt.World
local LprClient = DelibMdt.LprClient
local RadarClient = DelibMdt.RadarClient
local Nui = DelibMdt.Nui
local Notify = DelibMdt.Notify

local workspaceOpen = false
local expanded = false
local interactHeld = false
local monitorUserHidden = false
local card = nil
local documents = nil
local docIndex = 1
local lastState = {}
local lastTab = 'dispatch'
local dismissRawDown = false
local location = { street = '', postal = '', describe = '', x = 0.0, y = 0.0 }
local publishDockState

RegisterCommand('delib_mdt_open', function()
    TriggerEvent('delib_mdt:client:toggleWorkspace')
end, false)
RegisterKeyMapping('delib_mdt_open', 'Open DELIB MDT workspace', 'keyboard', Config.OpenKey or 'F11')

RegisterCommand('delib_mdt_expand', function()
    TriggerEvent('delib_mdt:client:toggleExpanded')
end, false)
RegisterKeyMapping('delib_mdt_expand', 'Expand DELIB MDT', 'keyboard', '')

RegisterCommand('delib_mdt_lpr_toggle', function()
    LprClient.ToggleBoth()
end, false)

RegisterCommand('+delib_mdt_interact', function()
    if expanded then
        return
    end
    interactHeld = true
    Nui.Focus(true)
end, false)
RegisterCommand('-delib_mdt_interact', function()
    interactHeld = false
    if not expanded and not card and not documents then
        Nui.Focus(false)
    end
end, false)
RegisterKeyMapping('+delib_mdt_interact', 'Hold to interact with compact MDT', 'keyboard', Config.OpenKey or 'F11')
RegisterKeyMapping('delib_mdt_lpr_toggle', 'Toggle MDT plate readers', 'keyboard', Config.LprToggleKey or 'F16')

RegisterCommand('delib_mdt_radar', function()
    RadarClient.Toggle()
    publishDockState()
end, false)
RegisterKeyMapping('delib_mdt_radar', 'Toggle MDT radar', 'keyboard', Config.RadarToggleKey or 'F19')

RegisterCommand('delib_mdt_radar_lock', function()
    RadarClient.ToggleLock()
end, false)
RegisterKeyMapping('delib_mdt_radar_lock', 'Lock MDT radar reading', 'keyboard', Config.RadarLockKey or 'F21')

RegisterCommand('delib_mdt_radar_reset', function()
    RadarClient.Reset()
end, false)
RegisterKeyMapping('delib_mdt_radar_reset', 'Reset MDT radar peaks', 'keyboard', Config.RadarResetKey or 'F23')

RegisterCommand('delib_mdt_tab_overview', function()
    TriggerEvent('delib_mdt:client:openTab', 'overview')
end, false)
RegisterKeyMapping('delib_mdt_tab_overview', 'MDT Overview', 'keyboard', Config.OverviewKey or 'F1')

RegisterCommand('delib_mdt_tab_lpr', function()
    TriggerEvent('delib_mdt:client:openTab', 'lpr')
end, false)
RegisterKeyMapping('delib_mdt_tab_lpr', 'MDT LPR', 'keyboard', Config.LprKey or 'F2')

RegisterCommand('delib_mdt_tab_lookup', function()
    TriggerEvent('delib_mdt:client:openTab', 'lookup')
end, false)
RegisterKeyMapping('delib_mdt_tab_lookup', 'MDT Lookup', 'keyboard', Config.LookupKey or 'F5')

RegisterCommand('delib_mdt_tab_records', function()
    TriggerEvent('delib_mdt:client:openTab', 'records')
end, false)
RegisterKeyMapping('delib_mdt_tab_records', 'MDT Records', 'keyboard', Config.RecordsKey or 'F6')

RegisterCommand('delib_mdt_tab_dispatch', function()
    TriggerEvent('delib_mdt:client:openTab', 'dispatch')
end, false)
RegisterKeyMapping('delib_mdt_tab_dispatch', 'MDT Dispatch', 'keyboard', Config.DispatchKey or 'F7')

RegisterCommand('delib_mdt_tab_map', function()
    TriggerEvent('delib_mdt:client:openTab', 'map')
end, false)
RegisterKeyMapping('delib_mdt_tab_map', 'MDT Map', 'keyboard', Config.MapKey or 'F8')

RegisterCommand('delib_mdt_lock', function()
    LprClient.ToggleLock()
end, false)
RegisterKeyMapping('delib_mdt_lock', 'MDT lock front plate', 'keyboard', Config.LockKey or 'L')

RegisterCommand('delib_mdt_dismiss_card', function()
    TriggerEvent('delib_mdt:client:dismissCard')
end, false)
RegisterKeyMapping('delib_mdt_dismiss_card', 'Dismiss MDT ID card', 'keyboard', '\\')

local function canUseWorkspace()
    local veh = World.PlayerVehicle()
    return veh ~= 0 and World.IsEmergencyVehicle(veh)
end

local cardSeat = 'ON FOOT'
local cardPed = 0

local function cardInteractive()
    return expanded == true
end

local function pushCard()
    if not card and not documents then
        return
    end
    Nui.Send({
        action = 'card',
        card = card,
        documents = documents,
        docIndex = docIndex,
        draggable = cardInteractive(),
        interactive = cardInteractive(),
        seat = cardSeat,
        photoTxd = (documents and documents[docIndex] and documents[docIndex].photoTxd) or (card and card.photoTxd),
    })
end

publishDockState = function()
    if not DelibMdt.DockClient then
        return
    end
    local inVehicle = canUseWorkspace()
    local radar = RadarClient.State()
    local monitorHidden = DelibMdt.Dock.MonitorHidden(DelibMdt.MonitorVisible(), inVehicle, monitorUserHidden)
    DelibMdt.DockClient.Update({
        radarUp = DelibMdt.Dock.RadarUp(inVehicle, radar and radar.on, expanded, monitorHidden),
        expanded = expanded,
        monitorHidden = monitorHidden,
    })
end

local function pushHud()
    local lpr = LprClient.State()
    local inVehicle = canUseWorkspace()
    Nui.Send({
        action = 'hud',
        workspaceOpen = workspaceOpen or (DelibMdt.MonitorVisible() and inVehicle and not monitorUserHidden),
        expanded = expanded,
        monitorVisible = DelibMdt.MonitorVisible() and inVehicle and not monitorUserHidden,
        inVehicle = inVehicle,
        location = location,
        lpr = {
            front = LprClient.FrontDisplay(),
            rear = lpr.rearPlate,
            frontOn = lpr.frontOn,
            rearOn = lpr.rearOn,
            locked = lpr.locked,
            chip = LprClient.Chip(),
            frontAlerts = lpr.frontAlerts,
            rearAlerts = lpr.rearAlerts,
            frontVehicle = lpr.frontVehicle,
            rearVehicle = lpr.rearVehicle,
        },
        radar = RadarClient.Hud(inVehicle, expanded),
        radarStyle = lastState.settings and lastState.settings.radarStyle or 'slim',
        duty = lastState.duty,
        activeCall = lastState.activeCall,
        newCall = lastState.newCall,
        lprHit = lastState.lprHit,
        officer = lastState.officer,
        card = card,
        documents = documents,
        docIndex = docIndex,
        interactive = cardInteractive(),
        cardInteractive = cardInteractive(),
        draggable = cardInteractive(),
        player = { x = location.x, y = location.y },
        deadNearby = World.ClosestDeadPed(8.0) ~= 0,
        tab = lastTab,
    })
end

local function setWorkspace(open, tab, expand)
    if open and not canUseWorkspace() then
        Notify.Send('MDT', 'Sit in an emergency vehicle to open the MDT.', 'warning')
        return
    end
    workspaceOpen = open and true or false
    expanded = workspaceOpen and (expand ~= false)
    DelibMdt.SetWorkspaceOpen(expanded)
    Nui.Focus(expanded or interactHeld)
    if workspaceOpen then
        World.ScanNearby()
        TriggerServerEvent('delib_mdt:server:ready')
        lastTab = tab or lastTab or 'dispatch'
        if expanded then
            Nui.Send({ action = 'open', tab = lastTab, state = lastState, expanded = true })
        else
            Nui.Send({ action = 'compact', tab = lastTab, state = lastState })
        end
    else
        expanded = false
        Nui.Send({ action = 'close' })
        if not card and not documents then
            Nui.Focus(false)
        end
    end
    pushHud()
    pushCard()
    publishDockState()
end

RegisterNetEvent('delib_mdt:client:openWorkspace', function()
    if workspaceOpen then
        -- Keep the current tab. Interactions may call OpenWorkspace after Run Plate.
        if expanded then
            Nui.Send({ action = 'tab', tab = lastTab or 'lookup' })
        else
            Nui.Send({ action = 'compact', tab = lastTab or 'lookup', state = lastState })
        end
        return
    end
    setWorkspace(true, lastTab or 'dispatch', true)
end)

RegisterNetEvent('delib_mdt:client:closeWorkspace', function()
    if expanded then
        setWorkspace(true, lastTab or 'dispatch', false)
        return
    end
    setWorkspace(false)
end)

RegisterNetEvent('delib_mdt:client:collapseWorkspace', function()
    setWorkspace(true, lastTab or 'dispatch', false)
end)

RegisterNetEvent('delib_mdt:client:expandWorkspace', function()
    setWorkspace(true, lastTab or 'dispatch', true)
end)

RegisterNetEvent('delib_mdt:client:toggleExpanded', function()
    if expanded then
        setWorkspace(true, lastTab or 'dispatch', false)
    else
        setWorkspace(true, lastTab or 'dispatch', true)
    end
end)

RegisterNetEvent('delib_mdt:client:toggleWorkspace', function()
    if expanded then
        setWorkspace(true, lastTab or 'dispatch', false)
    else
        setWorkspace(true, lastTab or 'dispatch', true)
    end
end)

function DelibMdt.SetLastTab(tab)
    if type(tab) == 'string' and tab ~= '' then
        lastTab = tab
    end
    return lastTab
end

RegisterNetEvent('delib_mdt:client:openTab', function(tab)
    lastTab = tab or lastTab
    if not expanded then
        setWorkspace(true, lastTab, true)
    else
        Nui.Send({ action = 'tab', tab = lastTab })
    end
end)

RegisterNetEvent('delib_mdt:client:toggleMonitor', function()
    monitorUserHidden = not monitorUserHidden
    Notify.Send('MDT', monitorUserHidden and 'Patrol monitor hidden.' or 'Patrol monitor shown.', 'info')
    pushHud()
    publishDockState()
end)

RegisterNetEvent('delib_mdt:client:monitorChanged', function(hidden)
    monitorUserHidden = hidden and true or false
    pushHud()
    publishDockState()
end)

RegisterNetEvent('delib_mdt:client:state', function(state)
    lastState = state or {}
    LprClient.SetHotlist(lastState.hotlist)
    Nui.Send({ action = 'state', state = lastState })
    pushHud()
end)

RegisterNetEvent('delib_mdt:client:searchResult', function(result)
    Nui.Send({ action = 'searchResult', result = result })
end)

RegisterNetEvent('delib_mdt:client:recordSaved', function(record)
    Nui.Send({ action = 'recordSaved', record = record })
end)

RegisterNetEvent('delib_mdt:client:draftCleared', function()
    if lastState then
        lastState.draft = false
    end
    Nui.Send({ action = 'draftCleared' })
end)

RegisterNetEvent('delib_mdt:client:location', function(info)
    location = info or location
    pushHud()
end)

RegisterNetEvent('delib_mdt:client:postal', function(found)
    if found and found.x and found.y then
        SetNewWaypoint(found.x + 0.0, found.y + 0.0)
        Notify.Send('MDT', 'Waypoint set to postal ' .. tostring(found.code), 'success')
        Nui.Send({ action = 'postal', postal = found })
    else
        Notify.Send('MDT', 'Postal not found.', 'error')
    end
end)

local function attachHeadshot(ped)
    cardPed = ped or 0
    CreateThread(function()
        local txd = World.CaptureHeadshot(cardPed)
        if not txd or (not card and not documents) then
            return
        end
        if card then
            card.photoTxd = txd
        end
        if documents then
            for i = 1, #documents do
                documents[i].photoTxd = txd
            end
        end
        Nui.Send({
            action = 'card',
            card = card,
            documents = documents,
            docIndex = docIndex,
            draggable = cardInteractive(),
            interactive = cardInteractive(),
            seat = cardSeat,
            photoTxd = txd,
        })
    end)
end

local function showCardPayload(payload, docs, seat, ped)
    card = docs and nil or payload
    documents = docs and DelibMdt.Documents.AsList(docs) or nil
    docIndex = 1
    cardSeat = seat or 'ON FOOT'
    DelibMdt.SetCardOpen(true)
    -- Cards never take NUI focus. Expanded MDT keeps its own focus.
    Nui.Focus(expanded or interactHeld)
    Nui.Send({
        action = 'card',
        card = card,
        documents = documents,
        docIndex = docIndex,
        draggable = cardInteractive(),
        interactive = cardInteractive(),
        seat = cardSeat,
    })
    attachHeadshot(ped)
    pushHud()
end

RegisterNetEvent('delib_mdt:client:idcard', function(payload, seat)
    showCardPayload(payload, nil, seat or cardSeat, cardPed)
end)

RegisterNetEvent('delib_mdt:client:documents', function(cards, seat)
    showCardPayload(nil, cards, seat or cardSeat, cardPed)
end)

RegisterNetEvent('delib_mdt:client:cycleDocs', function(direction, index)
    if not documents then
        return
    end
    local count = DelibMdt.Documents.Count(documents)
    if type(index) == 'number' and index >= 1 and index <= count then
        docIndex = math.floor(index)
    else
        docIndex = DelibMdt.Documents.Cycle(docIndex, count, direction or 1)
    end
    pushCard()
end)

RegisterNetEvent('delib_mdt:client:dismissCard', function()
    card = nil
    documents = nil
    cardPed = 0
    World.ReleaseHeadshot()
    DelibMdt.SetCardOpen(false)
    Nui.Send({ action = 'dismissCard' })
    if not expanded and not interactHeld then
        Nui.Focus(false)
    end
    pushHud()
end)

local function resolveCheckTarget(primary, secondary)
    local ped, vehicle = World.ResolvePed(primary)
    if ped == 0 and secondary ~= nil then
        ped, vehicle = World.ResolvePed(secondary)
    end
    if ped == 0 then
        local closest = World.ClosestPed(6.0)
        if closest then
            ped, vehicle = World.ResolvePed(closest)
        end
    end
    if ped == 0 then
        local nearbyVeh = World.ClosestVehicle(8.0)
        if nearbyVeh then
            ped, vehicle = World.ResolvePed(nearbyVeh)
        end
    end
    return ped, vehicle
end

RegisterNetEvent('delib_mdt:client:showId', function(ped, kind)
    local resolved = resolveCheckTarget(ped)
    if resolved == 0 then
        Notify.Send('MDT', 'No person nearby.', 'warning')
        return
    end
    local person = World.DescribePed(resolved)
    if not person then
        Notify.Send('MDT', 'No person nearby.', 'warning')
        return
    end
    cardPed = resolved
    cardSeat = World.SeatLabel(resolved)
    TriggerServerEvent('delib_mdt:server:rememberWorld', { people = { person } })
    TriggerServerEvent('delib_mdt:server:idcard', person, kind, cardSeat)
end)

RegisterNetEvent('delib_mdt:client:showDocuments', function(driver, vehicle)
    local resolved, resolvedVehicle = resolveCheckTarget(driver, vehicle)
    if resolvedVehicle == 0 and vehicle then
        local _, fromVehicle = World.ResolvePed(vehicle)
        resolvedVehicle = fromVehicle
    end
    if resolved ~= 0 and (resolvedVehicle == 0) and IsPedInAnyVehicle(resolved, false) then
        resolvedVehicle = GetVehiclePedIsIn(resolved, false)
    end
    local person = resolved ~= 0 and World.DescribePed(resolved) or nil
    local veh = resolvedVehicle ~= 0 and World.DescribeVehicle(resolvedVehicle) or nil
    if not person then
        Notify.Send('MDT', 'No driver nearby.', 'warning')
        return
    end
    cardPed = resolved
    cardSeat = World.SeatLabel(resolved)
    TriggerServerEvent('delib_mdt:server:rememberWorld', { people = { person }, vehicles = veh and { veh } or {} })
    TriggerServerEvent('delib_mdt:server:documents', person, veh, cardSeat)
end)

RegisterNetEvent('delib_mdt:client:checkId', function(ctx)
    ctx = type(ctx) == 'table' and ctx or { entity = ctx }
    local ped, vehicle = resolveCheckTarget(ctx)
    if ped ~= 0 and ((vehicle and vehicle ~= 0) or IsPedInAnyVehicle(ped, false) or ctx.seated) then
        TriggerEvent('delib_mdt:client:showDocuments', ped, vehicle ~= 0 and vehicle or GetVehiclePedIsIn(ped, false))
    else
        TriggerEvent('delib_mdt:client:showId', ped ~= 0 and ped or ctx)
    end
end)

local function resolveRunPlate(plate, vehicle)
    local vehiclePlate = ''
    if type(plate) == 'table' then
        vehicle = plate.entity or plate.vehicle or vehicle
        plate = plate.plate
    end
    if vehicle and vehicle ~= 0 then
        vehiclePlate = World.PlateFromVehicle(vehicle)
        if vehiclePlate ~= '' then
            local info = World.DescribeVehicle(vehicle)
            if info then
                TriggerServerEvent('delib_mdt:server:rememberWorld', { vehicles = { info } })
            end
        end
    end
    local nearby = World.ClosestVehicle(8.0)
    local nearbyPlate = nearby and World.PlateFromVehicle(nearby) or ''
    local lprPlate = LprClient.LivePlate and LprClient.LivePlate() or ''
    return DelibMdt.RunPlate.ResolvePlate(plate, vehiclePlate, nearbyPlate, lprPlate)
end

local function focusLookup(plate)
    lastTab = 'lookup'
    if not canUseWorkspace() then
        return false
    end
    if not workspaceOpen then
        workspaceOpen = true
        expanded = false
        DelibMdt.SetWorkspaceOpen(false)
        Nui.Send({ action = 'compact', tab = 'lookup', state = lastState })
    else
        Nui.Send({ action = 'tab', tab = 'lookup' })
    end
    Nui.Send({ action = 'runPlatePending', plate = plate })
    pushHud()
    publishDockState()
    return true
end

RegisterNetEvent('delib_mdt:client:runPlate', function(plate, vehicle)
    local resolved = resolveRunPlate(plate, vehicle)
    if resolved == '' then
        Notify.Send('MDT', 'No plate to run. Target a vehicle or pass a plate.', 'warning')
        return
    end
    local inVehicle = canUseWorkspace()
    if inVehicle then
        focusLookup(resolved)
    end
    TriggerServerEvent('delib_mdt:server:runPlate', resolved, inVehicle)
end)

RegisterNetEvent('delib_mdt:client:runPlateResult', function(result, inVehicle)
    result = result or {}
    if inVehicle then
        lastTab = 'lookup'
        Nui.Send({ action = 'runPlate', plate = result.plate, result = result })
        Notify.Send('MDT', result.status or ('Plate ' .. tostring(result.plate or '')), (#(result.alerts or {}) > 0) and 'warning' or 'success', 5000)
        return
    end
    Notify.Send('PLATE CHECK', result.status or 'No record returned.', (#(result.alerts or {}) > 0) and 'warning' or 'info', 6500)
end)

local paperworkTarget = nil

local function openPaperworkPicker(ctx)
    local ped = World.ResolvePed(ctx)
    if ped == 0 then
        ped = World.ClosestPed(6.0) or 0
        if ped ~= 0 then
            ped = World.ResolvePed(ped)
        end
    end
    local person = ped ~= 0 and World.DescribePed(ped) or nil
    paperworkTarget = {
        name = person and person.name or (type(ctx) == 'table' and ctx.name) or '',
        handle = ped or 0,
        id = person and person.id or (type(ctx) == 'table' and ctx.id) or '',
    }
    TriggerServerEvent('delib_mdt:server:listPaperwork', paperworkTarget)
end

RegisterNetEvent('delib_mdt:client:handPaperwork', function(ctx)
    openPaperworkPicker(ctx)
end)

RegisterNetEvent('delib_mdt:client:paperworkList', function(payload)
    payload = payload or {}
    Nui.Focus(true)
    Nui.Send({
        action = 'paperwork',
        items = payload.items or {},
        recipient = payload.recipient or (paperworkTarget and paperworkTarget.name) or '',
        recipientId = payload.recipientId or (paperworkTarget and paperworkTarget.id) or '',
        handle = payload.handle or (paperworkTarget and paperworkTarget.handle) or 0,
        message = payload.message,
    })
end)

RegisterNetEvent('delib_mdt:client:paperworkClosed', function()
    paperworkTarget = nil
    if not expanded and not interactHeld and not card and not documents then
        Nui.Focus(false)
    end
end)

RegisterNetEvent('delib_mdt:client:handPaperworkResult', function(payload)
    payload = payload or {}
    if payload.ok then
        Notify.Send('MDT', payload.message or 'Paperwork handed over.', 'success', 5000)
        Nui.Send({ action = 'paperworkDone' })
        TriggerEvent('delib_mdt:client:paperworkClosed')
    else
        Notify.Send('MDT', payload.message or 'Print a citation, warning, or incident report for this person first.', 'warning', 5500)
    end
end)

local function callCoreCoroner(ped, ctx)
    local core = World.CoreResource()
    ctx = type(ctx) == 'table' and ctx or {}
    if core then
        local ok, result = pcall(function()
            return exports[core]:CallCoroner(ped, ctx)
        end)
        if ok then
            return result
        end
        TriggerEvent('delib_core:client:callCoroner', {
            ped = ped,
            entity = ped,
            netId = ctx.netId,
            x = ctx.x,
            y = ctx.y,
            z = ctx.z,
            dead = true,
        })
        return { ok = true, via = 'event' }
    end
    TriggerEvent('delib_core:client:callCoroner', {
        ped = ped,
        entity = ped,
        netId = ctx.netId,
        dead = true,
    })
    return { ok = false, reason = 'core_missing' }
end

RegisterNetEvent('delib_mdt:client:callCoroner', function(ctx)
    ctx = type(ctx) == 'table' and ctx or {}
    local ped = World.ResolvePed(ctx)
    if ped == 0 or not World.IsDeadPed(ped) then
        ped = World.ClosestDeadPed(12.0)
    end
    if ped == 0 or not World.IsDeadPed(ped) then
        Notify.Send('MDT', 'No dead person or body nearby to send the coroner.', 'warning')
        return
    end
    local coords = GetEntityCoords(ped)
    local netId = 0
    if type(NetworkGetNetworkIdFromEntity) == 'function' then
        netId = NetworkGetNetworkIdFromEntity(ped) or 0
    end
    local payload = {
        ped = ped,
        entity = ped,
        netId = netId,
        x = coords.x,
        y = coords.y,
        z = coords.z,
        dead = true,
    }
    if not World.CoreResource() then
        Notify.Send('MDT', 'DELIB_Core is not running, so the coroner cannot be dispatched.', 'warning')
        return
    end
    local result = callCoreCoroner(ped, payload)
    if type(result) == 'table' and result.ok == false then
        Notify.Send('MDT', 'Coroner request failed.', 'warning')
        return
    end
end)

RegisterNetEvent('delib_mdt:client:runSeed', function()
    TriggerServerEvent('delib_mdt:server:seed')
end)

if Config.DevCommands then
    RegisterCommand('delib_mdt', function()
        TriggerEvent('delib_mdt:client:toggleWorkspace')
    end, false)
    RegisterCommand('delib_mdt_monitor', function()
        TriggerEvent('delib_mdt:client:toggleMonitor')
    end, false)
    RegisterCommand('delib_mdt_id', function()
        TriggerEvent('delib_mdt:client:showId')
    end, false)
    RegisterCommand('delib_mdt_docs', function()
        TriggerEvent('delib_mdt:client:showDocuments')
    end, false)
end

CreateThread(function()
    TriggerServerEvent('delib_mdt:server:ready')
    publishDockState()
    while true do
        local now = GetGameTimer()
        LprClient.Tick(now)
        RadarClient.Tick(now)
        local street, coords = World.StreetAndPostal()
        if coords then
            location.x, location.y = coords.x, coords.y
            location.street = street or ''
            if now - (location._asked or 0) > 1000 then
                location._asked = now
                TriggerServerEvent('delib_mdt:server:nearestPostal', coords.x, coords.y, street)
            end
        end
        local officer, incident = World.SyncCoreCall()
        if officer and officer.availability then
            local dutyLabel = DelibMdt.Duty.ToLabel(officer.availability)
            if lastState.duty ~= dutyLabel then
                lastState.duty = dutyLabel
            end
        end
        if incident and (not lastState.activeCall or lastState.activeCall.incidentId ~= incident.incidentId) then
            TriggerServerEvent('delib_mdt:server:setCall', {
                incidentId = incident.incidentId,
                type = incident.title or incident.typeId,
                title = incident.title,
                location = incident.location and ((incident.location.postal or '') .. ' ' .. (incident.location.street or '')) or '',
                postal = incident.location and incident.location.postal,
                street = incident.location and incident.location.street,
                advisory = incident.description or '',
                caution = incident.priority == 1 and 'CAUTION: priority call.' or '',
                x = incident.location and incident.location.x,
                y = incident.location and incident.location.y,
            })
        end
        if documents then
            if IsControlJustPressed(0, 174) or IsDisabledControlJustPressed(0, 174) then
                docIndex = DelibMdt.Documents.Cycle(docIndex, DelibMdt.Documents.Count(documents), -1)
                Nui.Send({ action = 'card', documents = documents, docIndex = docIndex, draggable = cardInteractive(), interactive = cardInteractive(), seat = cardSeat })
            elseif IsControlJustPressed(0, 175) or IsDisabledControlJustPressed(0, 175) then
                docIndex = DelibMdt.Documents.Cycle(docIndex, DelibMdt.Documents.Count(documents), 1)
                Nui.Send({ action = 'card', documents = documents, docIndex = docIndex, draggable = cardInteractive(), interactive = cardInteractive(), seat = cardSeat })
            end
        end
        pushHud()
        publishDockState()
        Wait(200)
    end
end)

CreateThread(function()
    while true do
        -- Hold F11 (control 344) to interact with the compact Toughbook.
        local holding = IsControlPressed(0, 344) or IsDisabledControlPressed(0, 344)
        if holding ~= interactHeld and not expanded then
            interactHeld = holding
            Nui.Focus(interactHeld)
        end
        -- DELIB_Interactions disables Left Alt (control 19) every frame.
        if (IsControlPressed(0, 19) or IsDisabledControlPressed(0, 19))
            and (IsControlJustPressed(0, 344) or IsDisabledControlJustPressed(0, 344)) then
            TriggerEvent('delib_mdt:client:toggleExpanded')
        end
        if (card or documents) and type(IsRawKeyPressed) == 'function' and IsRawKeyPressed(0xDC) then
            if not dismissRawDown then
                dismissRawDown = true
                TriggerEvent('delib_mdt:client:dismissCard')
            end
        else
            dismissRawDown = false
        end
        if expanded then
            DisableControlAction(0, 1, true)
            DisableControlAction(0, 2, true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
            if IsDisabledControlJustPressed(0, 200) or IsControlJustPressed(0, 322) then
                setWorkspace(true, lastTab or 'dispatch', false)
            end
        end
        Wait(0)
    end
end)
