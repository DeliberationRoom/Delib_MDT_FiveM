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
        exports[res]:RegisterAction({
            id = 'DELIB_MDT.checkid',
            label = 'Check ID',
            icon = 'dot',
            targetTypes = { 'ped', 'npc' },
            requiresOnDuty = false,
            distance = 3.0,
            onSelect = function(ctx)
                TriggerEvent('delib_mdt:client:checkId', ctx)
            end,
        })
        exports[res]:RegisterAction({
            id = 'DELIB_MDT.runplate',
            label = 'Run Plate',
            icon = 'dot',
            targetTypes = { 'vehicle' },
            requiresOnDuty = false,
            distance = 6.0,
            onSelect = function(ctx)
                local plate = ctx and ctx.plate
                if (not plate or plate == '') and ctx and ctx.entity then
                    plate = DelibMdt.World.PlateFromVehicle(ctx.entity)
                end
                TriggerEvent('delib_mdt:client:runPlate', plate, ctx and ctx.entity)
            end,
        })
        exports[res]:RegisterAction({
            id = 'DELIB_MDT.hand',
            label = 'Hand Paperwork',
            icon = 'dot',
            targetTypes = { 'ped', 'npc' },
            requiresOnDuty = false,
            distance = 3.0,
            onSelect = function(ctx)
                TriggerEvent('delib_mdt:client:handPaperwork', ctx)
            end,
        })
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
