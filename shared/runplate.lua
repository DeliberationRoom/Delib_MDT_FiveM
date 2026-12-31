DelibMdt = DelibMdt or {}

local RunPlate = {}
DelibMdt.RunPlate = RunPlate

local function Lookup()
    return DelibMdt.Lookup
end

local function Lpr()
    return DelibMdt.Lpr
end

function RunPlate.Normalize(plate)
    return Lookup().NormalizePlate(plate)
end

-- Prefer an explicit plate, then a targeted vehicle, then nearby / LPR fallbacks.
function RunPlate.ResolvePlate(explicit, vehiclePlate, nearbyPlate, lprPlate)
    local plate = RunPlate.Normalize(explicit)
    if plate ~= '' then
        return plate, 'explicit'
    end
    plate = RunPlate.Normalize(vehiclePlate)
    if plate ~= '' then
        return plate, 'vehicle'
    end
    plate = RunPlate.Normalize(nearbyPlate)
    if plate ~= '' then
        return plate, 'nearby'
    end
    plate = RunPlate.Normalize(lprPlate)
    if plate ~= '' then
        return plate, 'lpr'
    end
    return '', nil
end

function RunPlate.DisplayMode(inPatrolVehicle)
    if inPatrolVehicle then
        return 'lookup'
    end
    return 'toast'
end

function RunPlate.FormatStatus(vehicle, alerts)
    vehicle = vehicle or {}
    alerts = alerts or {}
    local plate = RunPlate.Normalize(vehicle.plate)
    local owner = tostring(vehicle.owner or 'Unknown')
    local model = tostring(vehicle.model or 'Unknown')
    local color = tostring(vehicle.color or '')
    local flags = #alerts > 0 and table.concat(alerts, ', ') or 'CLEAR'
    local stolen = vehicle.stolen and 'STOLEN' or 'Not stolen'
    local warrants = 'None'
    if vehicle.ownerRecord and type(vehicle.ownerRecord.warrants) == 'table' and #vehicle.ownerRecord.warrants > 0 then
        warrants = table.concat(vehicle.ownerRecord.warrants, ', ')
    elseif vehicle.ownerWanted then
        warrants = 'Owner wanted'
    end
    local vehicleLine = color ~= '' and (color .. ' ' .. model) or model
    return table.concat({
        plate ~= '' and plate or 'UNKNOWN',
        vehicleLine,
        'Owner: ' .. owner,
        stolen,
        'Flags: ' .. flags,
        'Warrants: ' .. warrants,
    }, ' · ')
end

function RunPlate.BuildResult(store, plate, Registry, StoreLogic)
    plate = RunPlate.Normalize(plate)
    if plate == '' then
        return nil, 'invalid_plate'
    end
    store = store or {}
    if Registry.Migrate then
        Registry.Migrate(store)
    end
    local stored = Registry.GetVehicle(store, plate)
    local vehicle
    if stored then
        vehicle = DelibMdt.Payload and DelibMdt.Payload.CopyVehicle(stored) or stored
        vehicle.ownerId = stored.ownerId
        vehicle.ownerSeed = stored.ownerSeed
        vehicle.seed = stored.seed or plate
    else
        vehicle = Registry.GenerateVehicle(plate)
        vehicle.plate = plate
        vehicle.source = 'generated'
        Registry.RememberVehicle(store, vehicle)
        stored = Registry.GetVehicle(store, plate)
        if DelibMdt.Payload then
            vehicle = DelibMdt.Payload.CopyVehicle(stored or vehicle)
        end
    end
    local owner = Registry.EnsureOwner and Registry.EnsureOwner(store, stored or vehicle) or nil
    vehicle.hotlist = StoreLogic.OnHotlist(store, plate)
    vehicle.alerts = Lpr().FilterAlerts(Lpr().Alerts(vehicle, { hotlist = vehicle.hotlist }))
    local ownerRecord = nil
    if owner then
        ownerRecord = DelibMdt.Payload and DelibMdt.Payload.CopyPerson(owner) or owner
        vehicle.ownerRecord = ownerRecord
        vehicle.owner = owner.name or vehicle.owner
        vehicle.ownerId = owner.id
        vehicle.ownerLicense = owner.license or vehicle.ownerLicense
        vehicle.ownerWanted = owner.wanted == true or #(owner.warrants or {}) > 0
        vehicle.alerts = Lpr().FilterAlerts(Lpr().Alerts(vehicle, { hotlist = vehicle.hotlist }))
    end
    return {
        plate = plate,
        vehicle = vehicle,
        people = ownerRecord and { ownerRecord } or {},
        vehicles = { vehicle },
        label = 'PLATE ' .. plate,
        alerts = vehicle.alerts,
        status = RunPlate.FormatStatus(vehicle, vehicle.alerts),
    }
end
