DelibMdt = DelibMdt or {}

local Dock = {}
DelibMdt.Dock = Dock

Dock.DefaultScale = 0.46
Dock.MinScale = 0.22
Dock.MaxScale = 0.70
Dock.StageWidth = 1920
Dock.StageHeight = 1080
Dock.RectEpsilon = 0.001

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

function Dock.Rect(value)
    if type(value) ~= 'table' then
        return nil
    end
    local x = tonumber(value.x)
    local y = tonumber(value.y)
    local w = tonumber(value.w)
    local h = tonumber(value.h)
    if not x or not y or not w or not h then
        return nil
    end
    return { x = x, y = y, w = w, h = h }
end

function Dock.Empty()
    return {
        radarUp = false,
        scale = Dock.DefaultScale,
        expanded = false,
        monitorHidden = true,
        radarHeight = 0,
        compactRect = nil,
        radarRect = nil,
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
        compactRect = Dock.Rect(input.compactRect),
        radarRect = Dock.Rect(input.radarRect),
    }
end

function Dock.Copy(state)
    return Dock.Snapshot(state)
end

local function rectChanged(a, b)
    if a == nil and b == nil then
        return false
    end
    if type(a) ~= 'table' or type(b) ~= 'table' then
        return true
    end
    local eps = Dock.RectEpsilon
    return math.abs((a.x or 0) - (b.x or 0)) > eps
        or math.abs((a.y or 0) - (b.y or 0)) > eps
        or math.abs((a.w or 0) - (b.w or 0)) > eps
        or math.abs((a.h or 0) - (b.h or 0)) > eps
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
        and not rectChanged(a.compactRect, b.compactRect)
        and not rectChanged(a.radarRect, b.radarRect)
end

function Dock.RadarUp(inVehicle, radarOn, expanded, monitorHidden)
    return inVehicle == true and radarOn == true and expanded ~= true and monitorHidden ~= true
end

function Dock.MonitorHidden(monitorVisible, inVehicle, userHidden)
    return not (monitorVisible == true and inVehicle == true and userHidden ~= true)
end
