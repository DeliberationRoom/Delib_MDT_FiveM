DelibMdt = DelibMdt or {}

local Store = {}
DelibMdt.Store = Store

local Json = DelibMdt.Json
local StoreLogic = DelibMdt.StoreLogic
local Postals = DelibMdt.Postals
local Registry = DelibMdt.Registry

local data = StoreLogic.Empty()
local dirty = false
local saveAt = 0
local pending = {}

local function nowMs()
    if type(GetGameTimer) == 'function' then
        return GetGameTimer()
    end
    return math.floor(os.clock() * 1000)
end

function Store.PlayerKey(src)
    if type(GetPlayerIdentifierByType) == 'function' then
        local license = GetPlayerIdentifierByType(src, 'license')
        if license and license ~= '' then
            return license
        end
    end
    if type(GetPlayerIdentifier) == 'function' then
        local id = GetPlayerIdentifier(src, 0)
        if id and id ~= '' then
            return id
        end
    end
    return 'src:' .. tostring(src)
end

function Store.Data()
    return data
end

function Store.MarkDirty()
    dirty = true
    saveAt = nowMs() + (Config.SaveDebounceMs or 1500)
end

function Store.SaveNow()
    if not Config.SaveToDisk then
        dirty = false
        return true
    end
    local encoded = Json.encodeNative(data)
    local ok = SaveResourceFile(GetCurrentResourceName(), Config.StoreFile, encoded, -1)
    dirty = false
    return ok and true or false
end

function Store.TickSave()
    if dirty and nowMs() >= saveAt then
        Store.SaveNow()
    end
end

function Store.Load()
    data = StoreLogic.Empty()
    local raw = LoadResourceFile(GetCurrentResourceName(), Config.StoreFile)
    if raw and raw ~= '' then
        local decoded = Json.decodeNative(raw)
        if type(decoded) == 'table' then
            data = StoreLogic.Normalize(decoded)
        end
    end
    local postals = LoadResourceFile(GetCurrentResourceName(), Config.PostalFile)
    if postals and postals ~= '' then
        Postals.LoadJson(postals, Json)
    end
    return data
end

function Store.Officer(src)
    return StoreLogic.Officer(data, Store.PlayerKey(src), Config.DefaultOfficer)
end

function Store.Pending()
    return pending
end

function Store.SetPending(list)
    pending = list or {}
end
