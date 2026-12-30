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
    local vehicle = Registry.GetVehicle(store, plate)
    if not vehicle then
        vehicle = Registry.GenerateVehicle(plate)
        vehicle.plate = plate
        vehicle.source = 'generated'
    end
    vehicle.hotlist = StoreLogic.OnHotlist(store, plate)
    vehicle.alerts = Lpr().FilterAlerts(Lpr().Alerts(vehicle, { hotlist = vehicle.hotlist }))
    if vehicle.owner then
        vehicle.ownerRecord = Registry.GetPerson(store, vehicle.owner)
        if vehicle.ownerRecord then
            vehicle.ownerLicense = vehicle.ownerLicense or vehicle.ownerRecord.license
            vehicle.ownerWanted = vehicle.ownerWanted or vehicle.ownerRecord.wanted
            vehicle.alerts = Lpr().FilterAlerts(Lpr().Alerts(vehicle, { hotlist = vehicle.hotlist }))
        end
    end
    return {
        plate = plate,
        vehicle = vehicle,
        people = vehicle.ownerRecord and { vehicle.ownerRecord } or {},
        vehicles = { vehicle },
        label = 'PLATE ' .. plate,
        alerts = vehicle.alerts,
        status = RunPlate.FormatStatus(vehicle, vehicle.alerts),
    }
end
