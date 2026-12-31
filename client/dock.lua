DelibMdt = DelibMdt or {}

local DockClient = {}
DelibMdt.DockClient = DockClient

local Dock = DelibMdt.Dock
local current = Dock.Empty()
local lastEmitted = nil

local function emitIfChanged()
    if lastEmitted and Dock.Equals(lastEmitted, current) then
        return false
    end
    lastEmitted = Dock.Copy(current)
    TriggerEvent('delib_mdt:client:dockState', Dock.Copy(current))
    return true
end

function DockClient.Get()
    return Dock.Copy(current)
end

local function pick(partialValue, currentValue)
    if partialValue ~= nil then
        return partialValue
    end
    return currentValue
end

function DockClient.Update(partial)
    partial = partial or {}
    current = Dock.Snapshot({
        radarUp = pick(partial.radarUp, current.radarUp),
        scale = pick(partial.scale, current.scale),
        expanded = pick(partial.expanded, current.expanded),
        monitorHidden = pick(partial.monitorHidden, current.monitorHidden),
        radarHeight = pick(partial.radarHeight, current.radarHeight),
        compactRect = pick(partial.compactRect, current.compactRect),
        radarRect = pick(partial.radarRect, current.radarRect),
    })
    return emitIfChanged()
end

function DockClient.ApplyNui(data)
    data = data or {}
    return DockClient.Update({
        scale = data.scale,
        radarHeight = data.radarHeight,
    })
end

function DockClient.ApplyRects(data)
    data = data or {}
    current = Dock.Snapshot({
        radarUp = current.radarUp,
        scale = current.scale,
        expanded = current.expanded,
        monitorHidden = current.monitorHidden,
        radarHeight = current.radarHeight,
        compactRect = data.compactRect ~= nil and data.compactRect or current.compactRect,
        radarRect = data.radarRect,
    })
    return emitIfChanged()
end

RegisterNUICallback('dockState', function(data, cb)
    DockClient.ApplyNui(data)
    cb({ ok = true })
end)

RegisterNUICallback('dockRects', function(data, cb)
    DockClient.ApplyRects(data)
    cb({ ok = true })
end)
