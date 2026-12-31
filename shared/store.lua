DelibMdt = DelibMdt or {}

local StoreLogic = {}
DelibMdt.StoreLogic = StoreLogic

local Lookup = DelibMdt.Lookup
local Constants = DelibMdt.Constants

function StoreLogic.Empty()
    return {
        version = 1,
        records = {},
        hotlist = {},
        safetyFlags = {},
        drafts = {},
        towLog = {},
        officers = {},
        people = {},
        registryPeople = {},
        registryPeopleByName = {},
        registryVehicles = {},
        customCharges = { violations = {}, arrests = {} },
        sequences = { incident = {}, citation = 0, warning = 0, arrest = 0, receipt = 0 },
        callLog = {},
        recentSearches = {},
        settings = {},
    }
end

function StoreLogic.Normalize(data)
    local empty = StoreLogic.Empty()
    if type(data) ~= 'table' then
        return empty
    end
    for k, v in pairs(empty) do
        if data[k] == nil then
            data[k] = v
        end
    end
    data.customCharges = data.customCharges or { violations = {}, arrests = {} }
    data.customCharges.violations = data.customCharges.violations or {}
    data.customCharges.arrests = data.customCharges.arrests or {}
    data.sequences = data.sequences or empty.sequences
    data.sequences.incident = data.sequences.incident or {}
    data.registryPeopleByName = data.registryPeopleByName or {}
    if DelibMdt.Registry and DelibMdt.Registry.Migrate then
        DelibMdt.Registry.Migrate(data)
    end
    return data
end

function StoreLogic.ToggleHotlist(store, plate)
    store.hotlist = store.hotlist or {}
    local wanted = Lookup.NormalizePlate(plate)
    if wanted == '' then
        return false, 'invalid_plate'
    end
    for i = 1, #store.hotlist do
        if Lookup.NormalizePlate(store.hotlist[i]) == wanted then
            table.remove(store.hotlist, i)
            return false
        end
    end
    store.hotlist[#store.hotlist + 1] = wanted
    return true
end

function StoreLogic.OnHotlist(store, plate)
    local wanted = Lookup.NormalizePlate(plate)
    for i = 1, #(store.hotlist or {}) do
        if Lookup.NormalizePlate(store.hotlist[i]) == wanted then
            return true
        end
    end
    return false
end

function StoreLogic.ToggleSafetyFlag(store, name, flag)
    store.safetyFlags = store.safetyFlags or {}
    local key = tostring(name or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')
    if key == '' then
        return nil, 'invalid_name'
    end
    local allowed = false
    for i = 1, #Constants.SafetyFlags do
        if Constants.SafetyFlags[i] == flag then
            allowed = true
            break
        end
    end
    if not allowed then
        return nil, 'invalid_flag'
    end
    local flags = store.safetyFlags[key] or {}
    local removed = false
    local nextFlags = {}
    for i = 1, #flags do
        if flags[i] == flag then
            removed = true
        else
            nextFlags[#nextFlags + 1] = flags[i]
        end
    end
    if not removed then
        nextFlags[#nextFlags + 1] = flag
    end
    if #nextFlags == 0 then
        store.safetyFlags[key] = nil
    else
        store.safetyFlags[key] = nextFlags
    end
    return store.safetyFlags[key] or {}, not removed
end

function StoreLogic.GetSafetyFlags(store, name)
    local key = tostring(name or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')
    return (store.safetyFlags and store.safetyFlags[key]) or {}
end

function StoreLogic.LogTow(store, entry, now)
    store.towLog = store.towLog or {}
    store.towLog[#store.towLog + 1] = {
        time = entry.time or DelibTime.date('%Y-%m-%d %H:%M', now or DelibTime.now()),
        plate = Lookup.NormalizePlate(entry.plate),
        model = entry.model or '',
        color = entry.color or '',
        location = entry.location or '',
        source = entry.source or 'MDT',
    }
    while #store.towLog > Constants.TowLogMax do
        table.remove(store.towLog, 1)
    end
    return store.towLog[#store.towLog]
end

function StoreLogic.TowNewestFirst(store)
    local out = {}
    local log = store.towLog or {}
    for i = #log, 1, -1 do
        out[#out + 1] = log[i]
    end
    return out
end

function StoreLogic.Officer(store, owner, defaults)
    store.officers = store.officers or {}
    local key = tostring(owner or 'default')
    if not store.officers[key] then
        defaults = defaults or (Config and Config.DefaultOfficer) or {}
        store.officers[key] = {
            name = defaults.name or 'Jack Villa',
            badge = defaults.badge or '923',
            department = defaults.department or 'LSPD',
            unit = defaults.unit or '923',
        }
    end
    return store.officers[key]
end

function StoreLogic.SaveOfficer(store, owner, profile)
    local current = StoreLogic.Officer(store, owner)
    current.name = profile.name or current.name
    current.badge = profile.badge or current.badge
    current.department = profile.department or current.department
    current.unit = profile.unit or current.unit
    return current
end

function StoreLogic.RadarStyle(value)
    if value == 'full' then
        return 'full'
    end
    return 'slim'
end

function StoreLogic.PlayerSettings(store, owner)
    store.settings = store.settings or {}
    local key = tostring(owner or 'default')
    local current = store.settings[key]
    if type(current) ~= 'table' then
        current = {}
        store.settings[key] = current
    end
    current.radarStyle = StoreLogic.RadarStyle(current.radarStyle)
    return current
end

function StoreLogic.SavePlayerSettings(store, owner, patch)
    local current = StoreLogic.PlayerSettings(store, owner)
    if type(patch) == 'table' and patch.radarStyle ~= nil then
        current.radarStyle = StoreLogic.RadarStyle(patch.radarStyle)
    end
    return current
end
