DelibMdt = DelibMdt or {}

local Registry = {}
DelibMdt.Registry = Registry

local Documents = DelibMdt.Documents
local IdCard = DelibMdt.IdCard
local Lookup = DelibMdt.Lookup

local MALE_FIRST = { 'James', 'Andre', 'Malik', 'Chris', 'Noah', 'Diego', 'Omar', 'Victor', 'Marcus', 'Devon', 'Luis', 'Ethan', 'Ryan', 'Jack', 'Cole', 'Nathan' }
local FEMALE_FIRST = { 'Maria', 'Sofia', 'Elena', 'Priya', 'Aisha', 'Hannah', 'Lila', 'Nina', 'Ruby', 'Chloe', 'Ava', 'Maya', 'Grace', 'Leah', 'Nora', 'Paige' }
local LAST = { 'Cole', 'Nguyen', 'Brooks', 'Patel', 'Reed', 'Santos', 'Walsh', 'Kim', 'Diaz', 'Bennett', 'Hughes', 'Flores', 'Grant', 'Price', 'Shaw', 'Ortiz' }
local STREETS = { 'Grove St', 'Innocence Blvd', 'Alta St', 'Power St', 'Vespucci Blvd', 'Del Perro Fwy', 'Mirror Park Blvd', 'Palomino Ave' }
local MODELS = { 'sultan', 'buffalo', 'oracle', 'asea', 'premier', 'fugitive', 'baller', 'landstalker', 'fq2', 'prairie' }
local COLORS = { 'BLACK', 'WHITE', 'SILVER', 'BLUE', 'RED', 'GREEN', 'GRAY' }

local function pick(list, hash, salt)
    local h = Documents.Hash(tostring(hash) .. tostring(salt or ''))
    return list[(h % #list) + 1]
end

function Registry.PersonKey(name)
    return tostring(name or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')
end

function Registry.IsMaleFlag(value)
    if value == true or value == 1 or value == '1' then
        return true
    end
    if value == false or value == 0 or value == '0' then
        return false
    end
    if type(value) == 'string' then
        local s = value:upper()
        if s:sub(1, 1) == 'F' then
            return false
        end
        if s:sub(1, 1) == 'M' then
            return true
        end
    end
    return nil
end

function Registry.GeneratePerson(seed, isMale)
    local h = Documents.Hash(seed)
    local male = Registry.IsMaleFlag(isMale)
    if male == nil then
        male = (h % 2 == 0)
    end
    local first = pick(male and MALE_FIRST or FEMALE_FIRST, seed, 'fn')
    local last = pick(LAST, seed, 'ln')
    local year = 1965 + (h % 40)
    local month = 1 + (h % 12)
    local day = 1 + (math.floor(h / 12) % 28)
    local gender = male and 'Male' or 'Female'
    local licenseRoll = h % 20
    local license = 'Valid'
    if licenseRoll == 0 then
        license = 'Suspended'
    elseif licenseRoll == 1 then
        license = 'Expired'
    elseif licenseRoll == 2 then
        license = 'None'
    elseif licenseRoll == 3 then
        license = 'Revoked'
    end
    local name = first .. ' ' .. last
    local dob = string.format('%04d-%02d-%02d', year, month, day)
    return {
        name = name,
        dob = dob,
        gender = gender,
        sex = male and 'M' or 'F',
        isMale = male,
        license = license,
        licenseNumber = IdCard.LicenseNumber(name, dob),
        idNumber = IdCard.LicenseNumber(name, dob),
        licenseExpiry = Documents.Expiry(nil, license == 'Expired', name .. dob),
        wanted = (h % 17) == 0,
        parole = (h % 23) == 0,
        probation = (h % 19) == 0,
        warrants = (h % 17) == 0 and { 'Failure to appear' } or {},
        address = string.format('%d %s, San Andreas', 100 + (h % 800), pick(STREETS, seed, 'st')),
        source = 'generated',
        seed = tostring(seed),
    }
end

function Registry.GenerateVehicle(seed, ownerName)
    local h = Documents.Hash(seed)
    local plate = string.format('%02d%s%s%03d', h % 90, string.char(65 + (h % 26)), string.char(65 + (math.floor(h / 26) % 26)), math.floor(h / 100) % 1000)
    local registration = 'Valid'
    local insurance = 'Valid'
    if h % 13 == 0 then registration = 'Expired' end
    if h % 13 == 1 then registration = 'None' end
    if h % 11 == 0 then insurance = 'Expired' end
    if h % 11 == 1 then insurance = 'Uninsured' end
    return {
        plate = plate,
        model = pick(MODELS, seed, 'md'),
        color = pick(COLORS, seed, 'cl'),
        owner = ownerName or Registry.GeneratePerson(seed .. ':owner').name,
        registration = registration,
        insurance = insurance,
        stolen = (h % 29) == 0,
        ownerWanted = (h % 31) == 0,
        ownerLicense = 'Valid',
        bolos = (h % 37) == 0 and { 'Armed robbery suspect vehicle' } or {},
        source = 'generated',
        seed = tostring(seed),
    }
end

function Registry.RememberPerson(store, person)
    if type(person) ~= 'table' or not person.name then
        return nil
    end
    store.registryPeople = store.registryPeople or {}
    local key = Registry.PersonKey(person.name)
    local existing = store.registryPeople[key] or {}
    for k, v in pairs(person) do
        existing[k] = v
    end
    existing.name = person.name
    existing.rememberedAt = person.rememberedAt or existing.rememberedAt or DelibTime.now()
    store.registryPeople[key] = existing
    return existing
end

function Registry.RememberVehicle(store, vehicle)
    if type(vehicle) ~= 'table' or not vehicle.plate then
        return nil
    end
    store.registryVehicles = store.registryVehicles or {}
    local key = Lookup.NormalizePlate(vehicle.plate)
    local existing = store.registryVehicles[key] or {}
    for k, v in pairs(vehicle) do
        existing[k] = v
    end
    existing.plate = key
    existing.rememberedAt = vehicle.rememberedAt or existing.rememberedAt or DelibTime.now()
    store.registryVehicles[key] = existing
    if vehicle.owner then
        Registry.RememberPerson(store, { name = vehicle.owner, license = vehicle.ownerLicense })
    end
    return existing
end

function Registry.PeopleList(store)
    local list = {}
    for _, person in pairs(store.registryPeople or {}) do
        list[#list + 1] = person
    end
    table.sort(list, function(a, b) return (a.name or '') < (b.name or '') end)
    return list
end

function Registry.VehicleList(store)
    local list = {}
    for _, vehicle in pairs(store.registryVehicles or {}) do
        list[#list + 1] = vehicle
    end
    table.sort(list, function(a, b) return (a.plate or '') < (b.plate or '') end)
    return list
end

function Registry.GetPerson(store, name)
    return store.registryPeople and store.registryPeople[Registry.PersonKey(name)] or nil
end

function Registry.GetVehicle(store, plate)
    return store.registryVehicles and store.registryVehicles[Lookup.NormalizePlate(plate)] or nil
end

function Registry.Search(store, query, mode)
    local people, vehicles = {}, {}
    if Lookup.SearchesPeople(mode, query) then
        people = Lookup.MatchPeople(Registry.PeopleList(store), query)
    end
    if Lookup.SearchesPlates(mode, query) then
        vehicles = Lookup.MatchPlates(Registry.VehicleList(store), query)
        local ownerWanted = Lookup.NormalizeSpaces(query):lower()
        if ownerWanted ~= '' then
            local seen = {}
            for i = 1, #vehicles do
                seen[Lookup.NormalizePlate(vehicles[i].plate)] = true
            end
            for _, vehicle in pairs(store.registryVehicles or {}) do
                local owner = tostring(vehicle.owner or ''):lower()
                local plate = Lookup.NormalizePlate(vehicle.plate)
                if owner:find(ownerWanted, 1, true) and not seen[plate] then
                    vehicles[#vehicles + 1] = vehicle
                    seen[plate] = true
                end
            end
        end
    end
    return { people = people, vehicles = vehicles, label = Lookup.DetectedLabel(mode, query) }
end

function Registry.VehiclesForOwner(store, owner)
    local wanted = Registry.PersonKey(owner)
    local out = {}
    for _, vehicle in pairs(store.registryVehicles or {}) do
        if Registry.PersonKey(vehicle.owner) == wanted then
            out[#out + 1] = vehicle
        end
    end
    return out
end

function Registry.SeedDemo(store)
    local people = {
        { name = 'Marcus Hale', dob = '1988-04-12', gender = 'Male', sex = 'M', isMale = true, license = 'Valid', wanted = false, parole = false, probation = true, address = '12 Grove St, San Andreas' },
        { name = 'Elena Ruiz', dob = '1994-11-03', gender = 'Female', sex = 'F', isMale = false, license = 'Suspended', wanted = true, parole = false, probation = false, warrants = { 'Armed robbery' }, address = '88 Innocence Blvd, San Andreas' },
        { name = 'Devon Clarke', dob = '1979-07-21', gender = 'Male', sex = 'M', isMale = true, license = 'Expired', wanted = false, parole = true, probation = false, address = '401 Alta St, San Andreas' },
        { name = 'Priya Shah', dob = '2001-01-19', gender = 'Female', sex = 'F', isMale = false, license = 'None', wanted = false, parole = false, probation = false, address = '15 Power St, San Andreas' },
    }
    for i = 1, #people do
        people[i].licenseNumber = IdCard.LicenseNumber(people[i].name, people[i].dob)
        people[i].idNumber = people[i].licenseNumber
        people[i].licenseExpiry = Documents.Expiry({ year = 2026, month = 12, day = 28 }, people[i].license == 'Expired', people[i].name .. people[i].dob)
        people[i].source = 'seed'
        Registry.RememberPerson(store, people[i])
    end
    local vehicles = {
        { plate = '46ABC123', model = 'sultan', color = 'BLACK', owner = 'Marcus Hale', registration = 'Valid', insurance = 'Valid', stolen = false, ownerWanted = false, ownerLicense = 'Valid', bolos = {} },
        { plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz', registration = 'Expired', insurance = 'Uninsured', stolen = true, ownerWanted = true, ownerLicense = 'Suspended', bolos = { 'Felony warrant' } },
        { plate = '22HOT001', model = 'oracle', color = 'WHITE', owner = 'Devon Clarke', registration = 'Valid', insurance = 'Expired', stolen = false, ownerWanted = false, ownerLicense = 'Expired', bolos = {} },
        { plate = '08CLN555', model = 'asea', color = 'SILVER', owner = 'Priya Shah', registration = 'Valid', insurance = 'Valid', stolen = false, ownerWanted = false, ownerLicense = 'None', bolos = {} },
    }
    for i = 1, #vehicles do
        vehicles[i].source = 'seed'
        Registry.RememberVehicle(store, vehicles[i])
    end
    store.hotlist = store.hotlist or {}
    local hasHot = false
    for i = 1, #store.hotlist do
        if Lookup.NormalizePlate(store.hotlist[i]) == '22HOT001' then
            hasHot = true
        end
    end
    if not hasHot then
        store.hotlist[#store.hotlist + 1] = '22HOT001'
    end
    store.safetyFlags = store.safetyFlags or {}
    store.safetyFlags['ELENA RUIZ'] = { 'Armed', 'Violent', 'Flight Risk' }
    store.safetyFlags['DEVON CLARKE'] = { 'Mental Health' }
    return true
end
