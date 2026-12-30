DelibMdt = DelibMdt or {}

local Dock = {}
DelibMdt.Dock = Dock

Dock.DefaultScale = 0.46
Dock.MinScale = 0.22
Dock.MaxScale = 0.70
Dock.StageWidth = 1920
Dock.StageHeight = 1080

function Dock.ClampScale(scale)
    local n = tonumber(scale) or Dock.DefaultScale
    if n < Dock.MinScale then
        n = Dock.MinScale
    elseif n > Dock.MaxScale then
        n = Dock.MaxScale
    end
    return math.floor(n * 100 + 0.5) / 100
end

function Dock.RadarHeight(value)
    local n = tonumber(value) or 0
    if n < 0 then
        n = 0
    end
    return math.floor(n + 0.5)
end

function Dock.Empty()
    return {
        radarUp = false,
        scale = Dock.DefaultScale,
        expanded = false,
        monitorHidden = true,
        radarHeight = 0,
    }
end

function Dock.Snapshot(input)
    input = input or {}
    return {
        radarUp = input.radarUp and true or false,
        scale = Dock.ClampScale(input.scale),
        expanded = input.expanded and true or false,
        monitorHidden = input.monitorHidden and true or false,
        radarHeight = Dock.RadarHeight(input.radarHeight),
    }
end

function Dock.Copy(state)
    return Dock.Snapshot(state)
end

function Dock.Equals(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then
        return false
    end
    return a.radarUp == b.radarUp
        and a.scale == b.scale
        and a.expanded == b.expanded
        and a.monitorHidden == b.monitorHidden
        and a.radarHeight == b.radarHeight
end

function Dock.RadarUp(inVehicle, radarOn, expanded, monitorHidden)
    return inVehicle == true and radarOn == true and expanded ~= true and monitorHidden ~= true
end

function Dock.MonitorHidden(monitorVisible, inVehicle, userHidden)
    return not (monitorVisible == true and inVehicle == true and userHidden ~= true)
end
