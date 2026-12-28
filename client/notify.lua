DelibMdt = DelibMdt or {}

local Notify = {}
DelibMdt.Notify = Notify

local function started(names)
    for i = 1, #names do
        if GetResourceState(names[i]) == 'started' then
            return names[i]
        end
    end
    return nil
end

function Notify.Resource()
    return started({
        Config.NotificationsResourceName,
        'DELIB_Notifications',
        'Delib_Notifications_FiveM',
        'delib_notifications',
        'delib_notifications_fivem',
    })
end

function Notify.Send(title, message, kind, duration)
    local res = Notify.Resource()
    if res then
        local ok = pcall(function()
            exports[res]:Notify(title or 'MDT', message or '', kind or 'info', duration or 3500)
        end)
        if ok then
            return
        end
    end
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(tostring(message or title or ''))
    EndTextCommandThefeedPostTicker(false, true)
end

RegisterNetEvent('delib_mdt:client:toast', function(title, message, kind)
    Notify.Send(title, message, kind)
end)

RegisterNetEvent('delib_mdt:client:lprAlert', function(hit)
    hit = hit or {}
    local flags = table.concat(hit.alerts or {}, ', ')
    Notify.Send('LPR HIT', (hit.plate or '') .. (flags ~= '' and (' — ' .. flags) or ''), 'warning', 5000)
end)

RegisterNetEvent('delib_mdt:client:printed', function(receipt)
    receipt = receipt or {}
    Notify.Send('Printed', (receipt.recordType or 'Record') .. ' ' .. (receipt.recordNumber or '') .. ' / ' .. (receipt.number or ''), 'success')
    SendNUIMessage({ action = 'printed', receipt = receipt, playSound = Config.PrintSounds ~= false })
end)
