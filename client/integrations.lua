DelibMdt = DelibMdt or {}

local Integrations = {}
DelibMdt.Integrations = Integrations

local registered = false

function Integrations.InteractionsResource()
    return DelibMdt.Resources.Interactions()
end

function Integrations.TryRegister()
    if registered then
        return true
    end
    local res = Integrations.InteractionsResource()
    if not res then
        return false
    end
    local ok = pcall(function()
        exports[res]:RegisterAction({
            id = 'DELIB_MDT.open',
            label = 'Open Police Computer',
            icon = 'dot',
            targetTypes = { 'vehicle' },
            requiresOnDuty = false,
            distance = 5.5,
            canInteract = function(ctx)
                return ctx and ctx.entity and DelibMdt.World.IsEmergencyVehicle(ctx.entity)
            end,
            onSelect = function()
                TriggerEvent('delib_mdt:client:openWorkspace')
            end,
        })
        exports[res]:RegisterAction({
            id = 'DELIB_MDT.monitor',
            label = 'Toggle Patrol Monitor',
            icon = 'dot',
            targetTypes = { 'vehicle' },
            requiresOnDuty = false,
            distance = 5.5,
            canInteract = function(ctx)
                return ctx and ctx.entity and DelibMdt.World.IsEmergencyVehicle(ctx.entity)
            end,
            onSelect = function()
                TriggerEvent('delib_mdt:client:toggleMonitor')
            end,
        })
        -- Run Plate, Check ID, and Hand Paperwork stay on DELIB_Interactions built-ins.
    end)
    registered = ok
    return ok
end

CreateThread(function()
    while true do
        Integrations.TryRegister()
        Wait(5000)
    end
end)
