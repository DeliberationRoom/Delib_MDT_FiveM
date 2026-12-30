DelibMdt = DelibMdt or {}

local Radar = {}
DelibMdt.Radar = Radar

function Radar.Mph(speedMs)
    return math.floor((tonumber(speedMs) or 0) * 2.236936 + 0.5)
end

function Radar.EmptyAntenna()
    return { target = 0, fast = 0, plate = '', model = '' }
end

function Radar.Format(value)
    local n = tonumber(value) or 0
    if n <= 0 then
        return '---'
    end
    return tostring(n)
end

function Radar.ShouldShow(inVehicle, radarOn, expanded)
    return inVehicle == true and radarOn == true and expanded ~= true
end

function Radar.PickAntenna(candidates)
    local target, fast = nil, nil
    for i = 1, #(candidates or {}) do
        local item = candidates[i]
        if item and (tonumber(item.mph) or 0) > 0 then
            if not target or (item.dist or 9999) < (target.dist or 9999) then
                target = item
            end
            if not fast or (item.mph or 0) > (fast.mph or 0) then
                fast = item
            end
        end
    end
    return {
        target = target and target.mph or 0,
        fast = fast and math.max(fast.mph or 0, target and target.mph or 0) or 0,
        plate = target and target.plate or '',
        model = target and target.model or '',
    }
end

function Radar.HoldFast(currentFast, incomingFast)
    return math.max(tonumber(currentFast) or 0, tonumber(incomingFast) or 0)
end
