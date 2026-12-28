local function gated(src)
    if Config.DevCommands then
        return true
    end
    if src == 0 then
        return true
    end
    return false
end

RegisterCommand('delib_mdt_seed', function(src)
    if not gated(src) then
        return
    end
    if src == 0 then
        DelibMdt.Registry.SeedDemo(DelibMdt.Store.Data())
        DelibMdt.Store.MarkDirty()
        print('[DELIB_MDT] demo registry seeded')
        return
    end
    TriggerClientEvent('delib_mdt:client:runSeed', src)
end, false)
