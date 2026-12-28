DelibMdt = DelibMdt or {}

local World = {}
DelibMdt.World = World

local Registry = DelibMdt.Registry
local Lookup = DelibMdt.Lookup

local pedCache = {}
local vehCache = {}

local function started(names)
    for i = 1, #names do
        if GetResourceState(names[i]) == 'started' then
            return names[i]
        end
    end
    return nil
end

function World.CoreResource()
    return started({
        Config.CoreResourceName,
        'DELIB_Core',
        'Delib_Core',
        'delib_core',
    })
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

local function vehicleColorName(vehicle)
    local r, g, b = GetVehicleCustomPrimaryColour(vehicle)
    if not r then
        return 'UNKNOWN'
    end
    return DelibMdt.Documents and 'SEE RECORD' or 'UNKNOWN'
end

function World.DescribeVehicle(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return nil
    end
    local plate = Lookup.NormalizePlate(GetVehicleNumberPlateText(vehicle) or '')
    if plate == '' then
        return nil
    end
    if vehCache[plate] then
        local cached = vehCache[plate]
        cached.model = GetDisplayNameFromVehicleModel(GetEntityModel(vehicle))
        return cached
    end
    local generated = Registry.GenerateVehicle(plate)
    generated.plate = plate
    generated.model = GetDisplayNameFromVehicleModel(GetEntityModel(vehicle))
    generated.source = 'world'
    vehCache[plate] = generated
    return generated
end

function World.DescribePed(ped)
    if not ped or ped == 0 or not DoesEntityExist(ped) or not IsPedHuman(ped) then
        return nil
    end
    if pedCache[ped] then
        return pedCache[ped]
    end
    local seed = tostring(GetEntityModel(ped)) .. ':' .. tostring(ped)
    local person = Registry.GeneratePerson(seed)
    person.source = 'world'
    person.handle = ped
    pedCache[ped] = person
    return person
end

function World.ScanNearby()
    local people, vehicles = {}, {}
    local player = PlayerPedId()
    local origin = GetEntityCoords(player)
    local handle, ped = FindFirstPed()
    local ok = true
    while ok do
        if ped ~= player and DoesEntityExist(ped) and IsPedHuman(ped) then
            local dist = #(GetEntityCoords(ped) - origin)
            if dist <= 80.0 then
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
            if dist <= 80.0 then
                vehicles[#vehicles + 1] = World.DescribeVehicle(vehicle)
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
