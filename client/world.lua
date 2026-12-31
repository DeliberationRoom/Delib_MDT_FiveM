DelibMdt = DelibMdt or {}

local World = {}
DelibMdt.World = World

local Registry = DelibMdt.Registry
local Lookup = DelibMdt.Lookup

local VehicleColors = DelibMdt.VehicleColors
local WorldCache = DelibMdt.WorldCache

local pedCache = WorldCache.New(300)
local vehCache = WorldCache.New(300)

function World.CoreResource()
    return DelibMdt.Resources.Core()
end

function World.IsEmergencyVehicle(vehicle)
    if not vehicle or vehicle == 0 then
        return false
    end
    if not Config.RequireEmergencyVehicle then
        return true
    end
    return GetVehicleClass(vehicle) == 18
end

function World.PlayerVehicle()
    local ped = PlayerPedId()
    if not IsPedInAnyVehicle(ped, false) then
        return 0
    end
    return GetVehiclePedIsIn(ped, false)
end

function World.StreetAndPostal()
    local coords = GetEntityCoords(PlayerPedId())
    local streetHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local street = GetStreetNameFromHashKey(streetHash)
    return street, coords
end

function World.VehicleColor(vehicle)
    if GetIsVehiclePrimaryColourCustom(vehicle) then
        return VehicleColors.FromRgb(GetVehicleCustomPrimaryColour(vehicle))
    end
    local primary = GetVehicleColours(vehicle)
    return VehicleColors.FromIndex(primary)
end

function World.DescribeVehicle(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return nil
    end
    local plate = Lookup.NormalizePlate(GetVehicleNumberPlateText(vehicle) or '')
    if plate == '' then
        return nil
    end
    local cached = vehCache:Get(plate)
    if cached then
        cached.model = GetDisplayNameFromVehicleModel(GetEntityModel(vehicle))
        cached.color = World.VehicleColor(vehicle)
        return cached
    end
    local generated = Registry.GenerateVehicle(plate)
    generated.plate = plate
    generated.model = GetDisplayNameFromVehicleModel(GetEntityModel(vehicle))
    generated.color = World.VehicleColor(vehicle)
    generated.source = 'world'
    vehCache:Set(plate, generated)
    return generated
end

function World.PedIsMale(ped)
    if type(IsPedMale) == 'function' then
        return IsPedMale(ped) and true or false
    end
    return true
end

function World.DescribePed(ped)
    if not ped or ped == 0 or not DoesEntityExist(ped) or not IsPedHuman(ped) then
        return nil
    end
    local model = GetEntityModel(ped)
    local isMale = World.PedIsMale(ped)
    local cached = pedCache:Get(ped)
    -- GTA reuses handles, so a cached person only counts if it is still the same ped model.
    if cached and cached.model == model and cached.isMale == isMale then
        cached.handle = ped
        return cached
    end
    local person = Registry.GeneratePerson(tostring(model) .. ':' .. tostring(ped), isMale)
    person.source = 'world'
    person.id = person.id or ('seed:' .. tostring(person.seed or ''))
    person.handle = ped
    person.model = model
    person.isMale = isMale
    person.sex = isMale and 'M' or 'F'
    person.gender = isMale and 'Male' or 'Female'
    pedCache:Set(ped, person)
    return person
end

function World.NearbyVehicles(maxDist)
    maxDist = maxDist or (Config.LookupNearbyRange or 25.0)
    local vehicles = {}
    local player = PlayerPedId()
    local origin = GetEntityCoords(player)
    local playerVeh = World.PlayerVehicle()
    local handle, vehicle = FindFirstVehicle()
    local ok = true
    while ok do
        if vehicle ~= playerVeh and DoesEntityExist(vehicle) then
            local dist = #(GetEntityCoords(vehicle) - origin)
            if dist <= maxDist then
                local info = World.DescribeVehicle(vehicle)
                if info then
                    info.distance = dist
                    vehicles[#vehicles + 1] = info
                end
            end
        end
        ok, vehicle = FindNextVehicle(handle)
    end
    EndFindVehicle(handle)
    table.sort(vehicles, function(a, b)
        return (a.distance or 9999) < (b.distance or 9999)
    end)
    return vehicles
end

function World.ScanNearby()
    pedCache:Prune(function(handle)
        return DoesEntityExist(handle)
    end)
    local people, vehicles = {}, {}
    local player = PlayerPedId()
    local origin = GetEntityCoords(player)
    local scanRange = Config.WorldScanRange or 80.0
    local handle, ped = FindFirstPed()
    local ok = true
    while ok do
        if ped ~= player and DoesEntityExist(ped) and IsPedHuman(ped) then
            local dist = #(GetEntityCoords(ped) - origin)
            if dist <= scanRange then
                people[#people + 1] = World.DescribePed(ped)
            end
        end
        ok, ped = FindNextPed(handle)
    end
    EndFindPed(handle)

    local vhandle, vehicle = FindFirstVehicle()
    ok = true
    while ok do
        if DoesEntityExist(vehicle) then
            local dist = #(GetEntityCoords(vehicle) - origin)
            if dist <= scanRange then
                local info = World.DescribeVehicle(vehicle)
                if info then
                    info.distance = dist
                    vehicles[#vehicles + 1] = info
                end
            end
        end
        ok, vehicle = FindNextVehicle(vhandle)
    end
    EndFindVehicle(vhandle)

    local core = World.CoreResource()
    if core then
        pcall(function()
            local npcs = exports[core]:GetSyncedNpcs() or {}
            for i = 1, #npcs do
                local npc = npcs[i]
                if npc and npc.metadata and npc.metadata.name then
                    people[#people + 1] = {
                        name = npc.metadata.name,
                        dob = npc.metadata.dob,
                        gender = npc.metadata.gender,
                        isMale = npc.metadata.isMale,
                        sex = npc.metadata.sex,
                        license = npc.metadata.license,
                        wanted = npc.metadata.wanted,
                        source = 'core',
                    }
                end
            end
        end)
    end

    TriggerServerEvent('delib_mdt:server:rememberWorld', { people = people, vehicles = vehicles })
    return people, vehicles
end

function World.ClosestVehicle(maxDist)
    maxDist = maxDist or 8.0
    local player = PlayerPedId()
    local origin = GetEntityCoords(player)
    local playerVeh = World.PlayerVehicle()
    local best, bestDist = nil, maxDist
    local handle, vehicle = FindFirstVehicle()
    local ok = true
    while ok do
        if vehicle ~= playerVeh and DoesEntityExist(vehicle) then
            local dist = #(GetEntityCoords(vehicle) - origin)
            if dist < bestDist then
                bestDist = dist
                best = vehicle
            end
        end
        ok, vehicle = FindNextVehicle(handle)
    end
    EndFindVehicle(handle)
    return best
end

function World.PlateFromVehicle(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return ''
    end
    return Lookup.NormalizePlate(GetVehicleNumberPlateText(vehicle) or '')
end

function World.ClosestPed(maxDist)
    maxDist = maxDist or 3.0
    local player = PlayerPedId()
    local origin = GetEntityCoords(player)
    local best, bestDist = nil, maxDist
    local handle, ped = FindFirstPed()
    local ok = true
    while ok do
        if ped ~= player and DoesEntityExist(ped) and IsPedHuman(ped) then
            local dist = #(GetEntityCoords(ped) - origin)
            if dist < bestDist then
                bestDist = dist
                best = ped
            end
        end
        ok, ped = FindNextPed(handle)
    end
    EndFindPed(handle)
    return best
end

function World.DriverOf(vehicle)
    if not vehicle or vehicle == 0 then
        return 0
    end
    return GetPedInVehicleSeat(vehicle, -1)
end

local function entityExists(handle)
    return type(handle) == 'number' and handle ~= 0 and DoesEntityExist(handle)
end

local function truthy(value)
    return value == true or value == 1
end

function World.EntityFromNetId(netId)
    netId = tonumber(netId)
    if not netId or netId == 0 then
        return 0
    end
    if type(NetworkDoesEntityExistWithNetworkId) == 'function' and not NetworkDoesEntityExistWithNetworkId(netId) then
        return 0
    end
    if type(NetworkGetEntityFromNetworkId) ~= 'function' then
        return 0
    end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if entityExists(entity) then
        return entity
    end
    return 0
end

function World.IsVehicle(entity)
    if not entityExists(entity) then
        return false
    end
    if type(IsEntityAVehicle) == 'function' then
        return truthy(IsEntityAVehicle(entity))
    end
    return false
end

function World.IsPed(entity)
    if not entityExists(entity) then
        return false
    end
    if type(IsEntityAPed) == 'function' then
        return truthy(IsEntityAPed(entity))
    end
    return type(IsPedHuman) == 'function' and truthy(IsPedHuman(entity))
end

function World.IsDeadPed(ped)
    if not World.IsPed(ped) then
        return false
    end
    if type(IsPedDeadOrDying) == 'function' and truthy(IsPedDeadOrDying(ped, true)) then
        return true
    end
    if type(IsPedFatallyInjured) == 'function' and truthy(IsPedFatallyInjured(ped)) then
        return true
    end
    if type(IsEntityDead) == 'function' and truthy(IsEntityDead(ped)) then
        return true
    end
    return false
end

-- Accepts a ped handle, vehicle handle, net id, or interaction ctx from Core/Interactions.
function World.ResolvePed(target)
    local ctx = nil
    if type(target) == 'table' then
        ctx = target
        target = ctx.ped or ctx.entity or ctx.driver or ctx.handle
        if (not target or target == 0) and ctx.netId then
            target = World.EntityFromNetId(ctx.netId)
        end
    elseif type(target) == 'number' and target ~= 0 and not entityExists(target) then
        local fromNet = World.EntityFromNetId(target)
        if fromNet ~= 0 then
            target = fromNet
        end
    end

    if World.IsPed(target) then
        local vehicle = 0
        if type(IsPedInAnyVehicle) == 'function' and truthy(IsPedInAnyVehicle(target, false)) then
            vehicle = GetVehiclePedIsIn(target, false)
        elseif ctx and World.IsVehicle(ctx.vehicle) then
            vehicle = ctx.vehicle
        end
        return target, vehicle
    end

    local vehicle = 0
    if World.IsVehicle(target) then
        vehicle = target
    elseif ctx and World.IsVehicle(ctx.vehicle) then
        vehicle = ctx.vehicle
    elseif ctx and ctx.vehicle then
        local resolved = ctx.vehicle
        if not entityExists(resolved) then
            resolved = World.EntityFromNetId(ctx.vehicleNetId or ctx.vehicle)
        end
        if World.IsVehicle(resolved) then
            vehicle = resolved
        end
    end

    if vehicle ~= 0 then
        local seat = ctx and ctx.occupantSeat
        if seat == nil then
            seat = -1
        end
        local occupant = GetPedInVehicleSeat(vehicle, seat)
        if World.IsPed(occupant) then
            return occupant, vehicle
        end
        local driver = GetPedInVehicleSeat(vehicle, -1)
        if World.IsPed(driver) then
            return driver, vehicle
        end
    end
    return 0, vehicle
end

function World.ClosestDeadPed(maxDist)
    maxDist = maxDist or 8.0
    local player = PlayerPedId()
    local origin = GetEntityCoords(player)
    local best, bestDist = 0, maxDist
    local handle, ped = FindFirstPed()
    local ok = true
    while ok do
        if ped ~= player and World.IsDeadPed(ped) then
            local dist = #(GetEntityCoords(ped) - origin)
            if dist < bestDist then
                bestDist = dist
                best = ped
            end
        end
        ok, ped = FindNextPed(handle)
    end
    EndFindPed(handle)
    return best
end

function World.SeatLabel(ped)
    if not ped or ped == 0 or not DoesEntityExist(ped) then
        return 'ON FOOT'
    end
    if not IsPedInAnyVehicle(ped, false) then
        return 'ON FOOT'
    end
    local vehicle = GetVehiclePedIsIn(ped, false)
    if GetPedInVehicleSeat(vehicle, -1) == ped then
        return 'DRIVER'
    end
    if GetPedInVehicleSeat(vehicle, 0) == ped then
        return 'FRONT PASSENGER'
    end
    if GetPedInVehicleSeat(vehicle, 1) == ped then
        return 'REAR LEFT'
    end
    if GetPedInVehicleSeat(vehicle, 2) == ped then
        return 'REAR RIGHT'
    end
    return 'REAR SEAT'
end

local headshotHandle = nil

function World.ReleaseHeadshot()
    if headshotHandle then
        UnregisterPedheadshot(headshotHandle)
        headshotHandle = nil
    end
end

function World.CaptureHeadshot(ped)
    World.ReleaseHeadshot()
    if not ped or ped == 0 or not DoesEntityExist(ped) then
        return nil
    end
    if type(RegisterPedheadshot) ~= 'function' then
        return nil
    end
    local handle = RegisterPedheadshot(ped)
    if not handle or handle == 0 then
        return nil
    end
    headshotHandle = handle
    local timeout = (GetGameTimer and GetGameTimer() or 0) + 1500
    while true do
        local ready = type(IsPedheadshotReady) ~= 'function' or IsPedheadshotReady(handle)
        local valid = type(IsPedheadshotValid) ~= 'function' or IsPedheadshotValid(handle)
        if ready and valid then
            break
        end
        if GetGameTimer and GetGameTimer() > timeout then
            World.ReleaseHeadshot()
            return nil
        end
        Wait(0)
    end
    if type(GetPedheadshotTxdString) ~= 'function' then
        return nil
    end
    local txd = GetPedheadshotTxdString(handle)
    if not txd or txd == '' then
        return nil
    end
    return txd
end

function World.SyncCoreCall()
    local core = World.CoreResource()
    if not core then
        return nil
    end
    local officer
    pcall(function()
        officer = exports[core]:GetLocalOfficer()
    end)
    if not officer or not officer.activeIncidentId then
        return officer
    end
    local incident
    pcall(function()
        incident = exports[core]:GetSyncedIncident(officer.activeIncidentId)
    end)
    return officer, incident
end
