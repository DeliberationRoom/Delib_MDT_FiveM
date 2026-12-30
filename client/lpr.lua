DelibMdt = DelibMdt or {}

local LprClient = {}
DelibMdt.LprClient = LprClient

local Lpr = DelibMdt.Lpr
local Lookup = DelibMdt.Lookup
local World = DelibMdt.World

local state = {
    frontOn = true,
    rearOn = true,
    locked = false,
    lockedPlate = '',
    frontPlate = '',
    rearPlate = '',
    frontVehicle = '',
    rearVehicle = '',
    frontAlerts = {},
    rearAlerts = {},
    lastFront = 0,
    lastRear = 0,
}

local lastScan = 0
local hotlist = {}

function LprClient.State()
    return state
end

function LprClient.SetHotlist(list)
    hotlist = list or {}
end

function LprClient.ToggleFront()
    state.frontOn = not state.frontOn
    if not state.frontOn then
        state.frontPlate = ''
        state.frontAlerts = {}
    end
end

function LprClient.ToggleBoth()
    local on = not (state.frontOn or state.rearOn)
    state.frontOn = on
    state.rearOn = on
    if not on then
        state.frontPlate = ''
        state.rearPlate = ''
        state.frontAlerts = {}
        state.rearAlerts = {}
    end
    return on
end

function LprClient.ToggleRear()
    state.rearOn = not state.rearOn
    if not state.rearOn then
        state.rearPlate = ''
        state.rearAlerts = {}
    end
end

function LprClient.ToggleLock()
    if state.locked then
        state.locked = false
        state.lockedPlate = ''
        return true
    end
    if state.frontPlate == '' then
        return false
    end
    state.locked = true
    state.lockedPlate = state.frontPlate
    return true
end

local function offsetOf(playerVeh, other)
    local origin = GetEntityCoords(playerVeh)
    local target = GetEntityCoords(other)
    local heading = math.rad(GetEntityHeading(playerVeh))
    local dx = target.x - origin.x
    local dy = target.y - origin.y
    local dz = target.z - origin.z
    local forwardX = -math.sin(heading)
    local forwardY = math.cos(heading)
    local rightX = math.cos(heading)
    local rightY = math.sin(heading)
    local localY = dx * forwardX + dy * forwardY
    local localX = dx * rightX + dy * rightY
    return localX, localY, dz
end

local function scanDirection(playerVeh, rear)
    local best, bestDist = nil, 9999.0
    local handle, vehicle = FindFirstVehicle()
    local ok = true
    while ok do
        if vehicle ~= playerVeh and DoesEntityExist(vehicle) then
            local lx, ly, lz = offsetOf(playerVeh, vehicle)
            if Lpr.InLane(lx, ly, lz, rear, Config.LprRange or 20.0, Config.LprLaneHalfWidth or 2.0) then
                local dist = math.abs(ly)
                if dist < bestDist then
                    bestDist = dist
                    best = vehicle
                end
            end
        end
        ok, vehicle = FindNextVehicle(handle)
    end
    EndFindVehicle(handle)
    return best
end

local function applyHit(vehicle, camera)
    local info = World.DescribeVehicle(vehicle)
    if not info then
        return '', '', {}
    end
    local onHotlist = false
    for i = 1, #hotlist do
        if Lookup.NormalizePlate(hotlist[i]) == Lookup.NormalizePlate(info.plate) then
            onHotlist = true
            break
        end
    end
    local alerts = Lpr.FilterAlerts(Lpr.Alerts(info, { hotlist = onHotlist }))
    local lastKey = camera == 'REAR' and state.rearPlate or state.frontPlate
    if Lookup.NormalizePlate(lastKey) ~= Lookup.NormalizePlate(info.plate) then
        TriggerServerEvent('delib_mdt:server:rememberWorld', { vehicles = { info } })
        TriggerServerEvent('delib_mdt:server:lprHit', {
            plate = info.plate,
            vehicle = info.model,
            camera = camera,
            alerts = alerts,
            owner = info.owner,
        })
    end
    return info.plate, info.model, alerts
end

function LprClient.Tick(now)
    local veh = World.PlayerVehicle()
    if veh == 0 or not World.IsEmergencyVehicle(veh) then
        if not state.locked then
            state.frontPlate = ''
            state.rearPlate = ''
            state.frontAlerts = {}
            state.rearAlerts = {}
        end
        return
    end
    if now - lastScan < (Config.LprScanMs or 200) then
        return
    end
    lastScan = now
    if state.frontOn and not state.locked then
        local target = scanDirection(veh, false)
        if target then
            local plate, model, alerts = applyHit(target, 'FRONT')
            state.frontPlate, state.frontVehicle, state.frontAlerts = plate, model, alerts
            state.lastFront = now
        elseif now - state.lastFront > (Config.LprHoldMs or 1500) then
            state.frontPlate, state.frontVehicle, state.frontAlerts = '', '', {}
        end
    end
    if state.rearOn then
        local target = scanDirection(veh, true)
        if target then
            local plate, model, alerts = applyHit(target, 'REAR')
            state.rearPlate, state.rearVehicle, state.rearAlerts = plate, model, alerts
            state.lastRear = now
        elseif now - state.lastRear > (Config.LprHoldMs or 1500) then
            state.rearPlate, state.rearVehicle, state.rearAlerts = '', '', {}
        end
    end
end

function LprClient.FrontDisplay()
    return Lpr.DisplayPlate(state.frontPlate, state.lockedPlate, state.locked)
end

function LprClient.LivePlate()
    if state.frontPlate and state.frontPlate ~= '' then
        return state.frontPlate
    end
    if state.rearPlate and state.rearPlate ~= '' then
        return state.rearPlate
    end
    return ''
end

function LprClient.Chip()
    local alerts = {}
    for i = 1, #state.frontAlerts do alerts[#alerts + 1] = state.frontAlerts[i] end
    for i = 1, #state.rearAlerts do alerts[#alerts + 1] = state.rearAlerts[i] end
    return Lpr.StatusChip(state.frontOn, state.rearOn, alerts)
end
