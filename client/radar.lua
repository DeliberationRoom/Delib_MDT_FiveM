DelibMdt = DelibMdt or {}

local RadarClient = {}
DelibMdt.RadarClient = RadarClient

local Radar = DelibMdt.Radar
local World = DelibMdt.World
local Lookup = DelibMdt.Lookup

local state = {
    on = false,
    locked = false,
    patrol = 0,
    limit = 35,
    front = Radar.EmptyAntenna(),
    rear = Radar.EmptyAntenna(),
    lockedReading = nil,
    lockedAntenna = nil,
}

local lastScan = 0

function RadarClient.State()
    return state
end

function RadarClient.Toggle()
    state.on = not state.on
    if not state.on then
        state.locked = false
        state.lockedReading = nil
        state.lockedAntenna = nil
    end
    return state.on
end

function RadarClient.ToggleLock()
    if not state.on then
        return false
    end
    if state.locked then
        state.locked = false
        state.lockedReading = nil
        state.lockedAntenna = nil
        return false
    end
    local pick = (state.front.target or 0) >= (state.rear.target or 0) and state.front or state.rear
    if (pick.target or 0) <= 0 then
        return false
    end
    state.locked = true
    state.lockedAntenna = pick == state.front and 'front' or 'rear'
    state.lockedReading = {
        speed = pick.target,
        plate = pick.plate,
        model = pick.model,
        limit = state.limit,
    }
    return true
end

function RadarClient.Reset()
    state.locked = false
    state.lockedReading = nil
    state.lockedAntenna = nil
    state.front.fast = 0
    state.rear.fast = 0
    return true
end

local function scanAntenna(patrol, rear)
    local origin = GetEntityCoords(patrol)
    local heading = math.rad(GetEntityHeading(patrol))
    local dirX = -math.sin(heading)
    local dirY = math.cos(heading)
    if rear then
        dirX, dirY = -dirX, -dirY
    end
    local range = Config.RadarRange or 80.0
    local maxLat = Config.RadarLateral or 8.0
    local minMph = Config.RadarMinMph or 5
    local candidates = {}
    local handle, vehicle = FindFirstVehicle()
    local ok = true
    while ok do
        if vehicle ~= patrol and DoesEntityExist(vehicle) then
            local pos = GetEntityCoords(vehicle)
            local dx, dy = pos.x - origin.x, pos.y - origin.y
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist >= 4.0 and dist <= range then
                local dot = dx * dirX + dy * dirY
                if dot > 0 then
                    local lat = math.sqrt(math.max(0.0, dist * dist - dot * dot))
                    if lat <= maxLat then
                        local mph = Radar.Mph(GetEntitySpeed(vehicle))
                        if mph >= minMph then
                            candidates[#candidates + 1] = {
                                dist = dist,
                                mph = mph,
                                plate = Lookup.NormalizePlate(GetVehicleNumberPlateText(vehicle) or ''),
                                model = GetDisplayNameFromVehicleModel(GetEntityModel(vehicle)),
                            }
                        end
                    end
                end
            end
        end
        ok, vehicle = FindNextVehicle(handle)
    end
    EndFindVehicle(handle)
    return Radar.PickAntenna(candidates)
end

function RadarClient.Tick(now)
    local veh = World.PlayerVehicle()
    if veh == 0 or not World.IsEmergencyVehicle(veh) then
        state.patrol = 0
        if not state.locked then
            state.front = Radar.EmptyAntenna()
            state.rear = Radar.EmptyAntenna()
        end
        return
    end
    state.patrol = Radar.Mph(GetEntitySpeed(veh))
    if not state.on or state.locked then
        return
    end
    if now - lastScan < (Config.RadarScanMs or 200) then
        return
    end
    lastScan = now
    local front = scanAntenna(veh, false)
    local rear = scanAntenna(veh, true)
    front.fast = Radar.HoldFast(state.front.fast, front.fast)
    rear.fast = Radar.HoldFast(state.rear.fast, rear.fast)
    state.front = front
    state.rear = rear
end

function RadarClient.Hud(inVehicle, expanded)
    return {
        visible = Radar.ShouldShow(inVehicle, state.on, expanded),
        on = state.on,
        locked = state.locked,
        lockedAntenna = state.locked and state.lockedAntenna or '',
        patrol = state.patrol,
        limit = state.limit,
        front = state.front,
        rear = state.rear,
        frontText = Radar.Format(state.front.target),
        rearText = Radar.Format(state.rear.target),
        frontFastText = Radar.Format(state.front.fast),
        rearFastText = Radar.Format(state.rear.fast),
    }
end
