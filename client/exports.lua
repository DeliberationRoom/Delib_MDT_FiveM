local Api = DelibMdt

local monitorHidden = false
local monitorSuppressed = {}
local workspaceOpen = false
local cardOpen = false

function Api.SetWorkspaceOpen(value)
    workspaceOpen = value and true or false
end

function Api.IsWorkspaceOpenInternal()
    return workspaceOpen
end

function Api.SetCardOpen(value)
    cardOpen = value and true or false
end

exports('ToggleMonitor', function()
    monitorHidden = not monitorHidden
    TriggerEvent('delib_mdt:client:monitorChanged', monitorHidden)
    DelibMdt.Notify.Send('MDT', monitorHidden and 'Patrol monitor hidden.' or 'Patrol monitor shown.', 'info')
    return monitorHidden
end)

exports('SetMonitorSuppressed', function(owner, suppressed)
    owner = tostring(owner or 'unknown')
    if suppressed then
        monitorSuppressed[owner] = true
    else
        monitorSuppressed[owner] = nil
    end
    TriggerEvent('delib_mdt:client:monitorChanged', monitorHidden)
end)

exports('MonitorHidden', function()
    return monitorHidden
end)

exports('MonitorSuppressed', function()
    for _ in pairs(monitorSuppressed) do
        return true
    end
    return false
end)

exports('OpenWorkspace', function()
    TriggerEvent('delib_mdt:client:openWorkspace')
    return true
end)

exports('RunPlate', function(plate)
    TriggerEvent('delib_mdt:client:runPlate', plate)
    return true
end)

exports('IsWorkspaceOpen', function()
    return workspaceOpen
end)

exports('GetDockState', function()
    if DelibMdt.DockClient and DelibMdt.DockClient.Get then
        return DelibMdt.DockClient.Get()
    end
    return DelibMdt.Dock.Empty()
end)

exports('ShowIdCard', function(ped)
    TriggerEvent('delib_mdt:client:showId', ped, nil)
    return true
end)

exports('ShowStateIdCard', function(ped)
    TriggerEvent('delib_mdt:client:showId', ped, 'ID')
    return true
end)

exports('ShowDocuments', function(driver, vehicle)
    TriggerEvent('delib_mdt:client:showDocuments', driver, vehicle)
    return true
end)

exports('CheckId', function(ctx)
    TriggerEvent('delib_mdt:client:checkId', ctx)
    return true
end)

exports('CallCoroner', function(ctx)
    TriggerEvent('delib_mdt:client:callCoroner', ctx)
    return true
end)

exports('LogTow', function(plate, model, color, x, y, z, sourceName)
    TriggerServerEvent('delib_mdt:server:logTow', {
        plate = plate, model = model, color = color, location = DelibMdt.Postals.Describe(x or 0, y or 0, ''), source = sourceName or 'client',
    })
    return true
end)

exports('RegisterApp', function(id, title)
    SendNUIMessage({ action = 'registerApp', id = id, title = title })
    return true
end)

exports('CreateCase', function(summary, location, narrative)
    return DelibMdt.ServerCreateCase and DelibMdt.ServerCreateCase(summary, location, narrative) or ''
end)

exports('GetPending', function(ped)
    local person = DelibMdt.World.DescribePed(ped)
    return person and person._pending or nil
end)

-- Server-side case exports are authoritative; client wrappers TriggerServerEvent for UI.
exports('AttachEvidence', function(caseNumber, evidenceId, description, location, handler, action)
    TriggerServerEvent('delib_mdt:server:apiAttach', caseNumber, evidenceId, description, location, handler, action)
    return true
end)

exports('AddFinding', function(caseNumber, heading, text)
    TriggerServerEvent('delib_mdt:server:apiFinding', caseNumber, heading, text)
    return true
end)

exports('GetCaseDisposition', function(caseNumber)
    return DelibMdt._disposition and DelibMdt._disposition[caseNumber] or ''
end)

function Api.MonitorVisible()
    if monitorHidden then
        return false
    end
    for _ in pairs(monitorSuppressed) do
        return false
    end
    return true
end
