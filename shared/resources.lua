DelibMdt = DelibMdt or {}

local Resources = {}
DelibMdt.Resources = Resources

-- Returns the first named resource that is started; blank names (unset config) are skipped.
function Resources.Started(names)
    if type(GetResourceState) ~= 'function' then
        return nil
    end
    for i = 1, #names do
        local name = names[i]
        if type(name) == 'string' and name ~= '' then
            local ok, state = pcall(GetResourceState, name)
            if ok and state == 'started' then
                return name
            end
        end
    end
    return nil
end

function Resources.Core()
    return Resources.Started({
        Config.CoreResourceName,
        'DELIB_Core',
        'Delib_Core',
        'delib_core',
    })
end

function Resources.Notifications()
    return Resources.Started({
        Config.NotificationsResourceName,
        'DELIB_Notifications',
        'Delib_Notifications_FiveM',
        'delib_notifications',
        'delib_notifications_fivem',
    })
end

function Resources.Interactions()
    return Resources.Started({
        Config.InteractionsResourceName,
        'DELIB_Interactions',
        'Delib_Interact_FiveM',
        'delib_interactions',
        'delib_interact_fivem',
    })
end
