DelibMdt = DelibMdt or {}

local Remember = {}
DelibMdt.Remember = Remember

local Constants = DelibMdt.Constants

local function Lookup()
    return DelibMdt.Lookup
end

local function Registry()
    return DelibMdt.Registry
end

local function trim(value)
    return Lookup().NormalizeSpaces(value)
end

local function stripControls(value)
    return tostring(value or ''):gsub('[%c]', '')
end

function Remember.SanitizeName(name)
    local text = trim(stripControls(name))
    text = text:gsub('[^%w%s%-\'%.,]', '')
    text = trim(text)
    local maxLen = (Config and tonumber(Config.NameMaxLen)) or Constants.NameMaxLen or 64
    if #text < 2 or #text > maxLen then
        return nil
    end
    if not text:match('%a') then
        return nil
    end
    return text
end

function Remember.SanitizePlate(plate)
    local key = Lookup().NormalizePlate(stripControls(plate))
    local maxLen = (Config and tonumber(Config.PlateMaxLen)) or Constants.PlateMaxLen or 8
    if #key < 2 or #key > maxLen then
        return nil
    end
    return key
end

function Remember.SanitizePerson(person)
    if type(person) ~= 'table' then
        return nil
    end
    local name = Remember.SanitizeName(person.name)
    if not name then
        return nil
    end
    local out = {
        name = name,
        dob = trim(stripControls(person.dob)):sub(1, 16),
        gender = trim(stripControls(person.gender)):sub(1, 16),
        sex = trim(stripControls(person.sex)):sub(1, 8),
        licenseExpiry = trim(stripControls(person.licenseExpiry)):sub(1, 16),
        license = trim(stripControls(person.license)):sub(1, 24),
        licenseNumber = trim(stripControls(person.licenseNumber or person.idNumber)):sub(1, 24),
        idNumber = trim(stripControls(person.idNumber or person.licenseNumber)):sub(1, 24),
        id = trim(stripControls(person.id)):sub(1, 80),
        seed = trim(stripControls(person.seed)):sub(1, 80),
        address = trim(stripControls(person.address)):sub(1, 96),
        source = trim(stripControls(person.source)):sub(1, 24),
        wanted = person.wanted == true,
        parole = person.parole == true,
        probation = person.probation == true,
    }
    local male = DelibMdt.Registry.IsMaleFlag(person.isMale)
    if male == nil then
        male = DelibMdt.Registry.IsMaleFlag(person.sex or person.gender)
    end
    if male ~= nil then
        out.isMale = male
        out.sex = male and 'M' or 'F'
        if out.gender == '' then
            out.gender = male and 'Male' or 'Female'
        end
    end
    if type(person.warrants) == 'table' then
        out.warrants = {}
        for i = 1, math.min(#person.warrants, 8) do
            local warrant = Remember.SanitizeName(person.warrants[i]) or trim(stripControls(person.warrants[i])):sub(1, 64)
            if warrant and warrant ~= '' then
                out.warrants[#out.warrants + 1] = warrant
            end
        end
    end
    return out
end

function Remember.SanitizeVehicle(vehicle)
    if type(vehicle) ~= 'table' then
        return nil
    end
    local plate = Remember.SanitizePlate(vehicle.plate)
    if not plate then
        return nil
    end
    local owner = Remember.SanitizeName(vehicle.owner)
    local out = {
        plate = plate,
        model = trim(stripControls(vehicle.model)):sub(1, 32),
        color = trim(stripControls(vehicle.color)):sub(1, 24),
        owner = owner,
        registration = trim(stripControls(vehicle.registration)):sub(1, 24),
        insurance = trim(stripControls(vehicle.insurance)):sub(1, 24),
        ownerLicense = trim(stripControls(vehicle.ownerLicense)):sub(1, 24),
        ownerId = trim(stripControls(vehicle.ownerId)):sub(1, 80),
        ownerSeed = trim(stripControls(vehicle.ownerSeed)):sub(1, 80),
        seed = trim(stripControls(vehicle.seed)):sub(1, 80),
        stolen = vehicle.stolen == true,
        ownerWanted = vehicle.ownerWanted == true,
        source = trim(stripControls(vehicle.source)):sub(1, 24),
    }
    if type(vehicle.bolos) == 'table' then
        out.bolos = {}
        for i = 1, math.min(#vehicle.bolos, 8) do
            local bolo = trim(stripControls(vehicle.bolos[i])):sub(1, 80)
            if bolo ~= '' then
                out.bolos[#out.bolos + 1] = bolo
            end
        end
    end
    return out
end

function Remember.CapBatch(list, max)
    max = max or (Config and tonumber(Config.RememberBatchMax)) or Constants.RememberBatchMax or 48
    local out = {}
    if type(list) ~= 'table' then
        return out
    end
    for i = 1, math.min(#list, max) do
        out[#out + 1] = list[i]
    end
    return out
end

local function countMap(map)
    local n = 0
    for _ in pairs(map or {}) do
        n = n + 1
    end
    return n
end

local function oldestKey(map, protected)
    local oldest, oldestAt = nil, nil
    for key, entry in pairs(map or {}) do
        if not (protected and protected(entry)) then
            local at = tonumber(entry and entry.rememberedAt) or 0
            if not oldest or at < oldestAt or (at == oldestAt and key < oldest) then
                oldest, oldestAt = key, at
            end
        end
    end
    return oldest
end

function Remember.EvictRegistry(store, now)
    store.registryPeople = store.registryPeople or {}
    store.registryVehicles = store.registryVehicles or {}
    local peopleMax = (Config and tonumber(Config.RegistryPeopleMax)) or Constants.RegistryPeopleMax or 400
    local vehicleMax = (Config and tonumber(Config.RegistryVehiclesMax)) or Constants.RegistryVehiclesMax or 400
    local function isSeed(entry)
        return entry and entry.source == 'seed'
    end
    while countMap(store.registryPeople) > peopleMax do
        local key = oldestKey(store.registryPeople, isSeed)
        if not key then
            break
        end
        local removed = store.registryPeople[key]
        store.registryPeople[key] = nil
        if removed and removed.name and store.registryPeopleByName then
            local nameKey = DelibMdt.Registry.PersonKey(removed.name)
            if store.registryPeopleByName[nameKey] == key then
                store.registryPeopleByName[nameKey] = nil
            end
        end
    end
    while countMap(store.registryVehicles) > vehicleMax do
        local key = oldestKey(store.registryVehicles, isSeed)
        if not key then
            break
        end
        store.registryVehicles[key] = nil
    end
    return countMap(store.registryPeople), countMap(store.registryVehicles)
end

function Remember.Apply(store, payload, now)
    payload = payload or {}
    now = now or DelibTime.now()
    local batchMax = (Config and tonumber(Config.RememberBatchMax)) or Constants.RememberBatchMax
    local people = Remember.CapBatch(payload.people, batchMax)
    local vehicles = Remember.CapBatch(payload.vehicles, batchMax)
    local rememberedPeople, rememberedVehicles = 0, 0
    for i = 1, #people do
        local person = Remember.SanitizePerson(people[i])
        if person then
            person.rememberedAt = now
            Registry().RememberPerson(store, person)
            rememberedPeople = rememberedPeople + 1
        end
    end
    for i = 1, #vehicles do
        local vehicle = Remember.SanitizeVehicle(vehicles[i])
        if vehicle then
            if vehicle.ownerLicense == nil or vehicle.ownerLicense == '' then
                local owner = vehicle.owner and Registry().GetPerson(store, vehicle.owner)
                if owner then
                    vehicle.ownerLicense = owner.license
                    vehicle.ownerWanted = owner.wanted
                end
            end
            vehicle.rememberedAt = now
            Registry().RememberVehicle(store, vehicle)
            rememberedVehicles = rememberedVehicles + 1
        end
    end
    Remember.EvictRegistry(store, now)
    return {
        people = rememberedPeople,
        vehicles = rememberedVehicles,
    }
end

function Remember.OfficerAllowed(coreActive, onDuty)
    if not coreActive then
        return true
    end
    return onDuty == true
end
