DelibMdt = DelibMdt or {}

local Lpr = {}
DelibMdt.Lpr = Lpr

local Lookup = DelibMdt.Lookup

local function isBad(status)
    if type(status) ~= 'string' or status:match('^%s*$') then
        return false
    end
    local s = status:lower()
    return s == 'expired' or s == 'revoked' or s == 'suspended' or s == 'unlicensed' or s == 'none' or s == 'uninsured' or s == 'unregistered'
end

function Lpr.Alerts(vehicle, opts)
    opts = opts or {}
    local alerts = {}
    if type(vehicle) ~= 'table' then
        return alerts
    end
    if vehicle.stolen then
        alerts[#alerts + 1] = 'STOLEN'
    end
    if type(vehicle.bolos) == 'table' then
        for i = 1, #vehicle.bolos do
            if vehicle.bolos[i] and vehicle.bolos[i] ~= '' then
                alerts[#alerts + 1] = 'BOLO'
                break
            end
        end
    elseif vehicle.bolo then
        alerts[#alerts + 1] = 'BOLO'
    end
    if vehicle.ownerWanted or vehicle.wanted then
        alerts[#alerts + 1] = 'WANTED'
    end
    if isBad(vehicle.registration) then
        alerts[#alerts + 1] = 'REG EXPIRED'
    end
    if isBad(vehicle.insurance) or (type(vehicle.insurance) == 'string' and vehicle.insurance:lower() == 'uninsured') then
        alerts[#alerts + 1] = 'UNINSURED'
    end
    if isBad(vehicle.ownerLicense) then
        alerts[#alerts + 1] = 'LIC SUSPENDED'
    end
    if opts.hotlist then
        alerts[#alerts + 1] = 'HOTLIST'
    end
    return alerts
end

function Lpr.FilterAlerts(alerts, options)
    options = options or (Config and Config.LprAlerts) or {}
    local out = {}
    for i = 1, #(alerts or {}) do
        local alert = alerts[i]
        local keep = true
        if alert == 'STOLEN' and options.Stolen == false then keep = false end
        if alert == 'BOLO' and options.Bolo == false then keep = false end
        if alert == 'WANTED' and options.OwnerWanted == false then keep = false end
        if alert == 'REG EXPIRED' and options.Registration == false then keep = false end
        if alert == 'UNINSURED' and options.Insurance == false then keep = false end
        if alert == 'LIC SUSPENDED' and options.Licence == false then keep = false end
        if alert == 'HOTLIST' and options.LocalHotlist == false then keep = false end
        if keep then
            out[#out + 1] = alert
        end
    end
    return out
end

function Lpr.IsNonClean(alerts)
    return type(alerts) == 'table' and #alerts > 0
end

function Lpr.HistoryNonClean(history)
    local out = {}
    for i = 1, #(history or {}) do
        local hit = history[i]
        if hit and Lpr.IsNonClean(hit.alerts) then
            out[#out + 1] = hit
        end
    end
    return out
end

function Lpr.Record(history, plate, vehicle, camera, alerts, stamp, cap)
    history = history or {}
    plate = Lookup.NormalizePlate(plate)
    if plate == '' then
        return history, false
    end
    cap = cap or 20
    local nextHistory = {
        {
            time = stamp,
            plate = plate,
            vehicle = vehicle or '',
            camera = camera or 'FRONT',
            alerts = alerts or {},
        },
    }
    local firstHit = Lpr.IsNonClean(alerts)
    for i = 1, #history do
        if Lookup.NormalizePlate(history[i].plate) ~= plate then
            nextHistory[#nextHistory + 1] = history[i]
        else
            firstHit = false
        end
        if #nextHistory >= cap then
            break
        end
    end
    return nextHistory, firstHit and Lpr.IsNonClean(alerts)
end

function Lpr.DisplayPlate(plate, lockedPlate, locked)
    if locked and lockedPlate and lockedPlate ~= '' then
        return lockedPlate
    end
    return plate or ''
end

function Lpr.StatusChip(frontOn, rearOn, alerts)
    if not frontOn and not rearOn then
        return 'OFF'
    end
    if Lpr.IsNonClean(alerts) then
        return 'HIT'
    end
    return 'SCANNING'
end

function Lpr.InLane(offsetX, offsetY, offsetZ, rear, range, laneHalf)
    range = range or 20.0
    laneHalf = laneHalf or 2.0
    local y = rear and -offsetY or offsetY
    if y < 2.0 or y > range then
        return false
    end
    if math.abs(offsetX) > laneHalf + y * 0.04 then
        return false
    end
    if math.abs(offsetZ) > 4.0 then
        return false
    end
    return true
end
