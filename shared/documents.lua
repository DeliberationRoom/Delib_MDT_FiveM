DelibMdt = DelibMdt or {}

local Documents = {}
DelibMdt.Documents = Documents

local INSURERS = {
    'Los Santos Mutual',
    'Pacific Standard Casualty',
    'Blaine County Auto Group',
    'Vespucci Indemnity Co.',
    'San Andreas Shield',
    'Mirror Park Assurance',
    'Fleeca Underwriters',
    'Del Perro General Insurance',
}

function Documents.Hash(seed)
    local h = 2166136261
    local text = tostring(seed or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')
    for i = 1, #text do
        h = (h ~ string.byte(text, i)) & 0xFFFFFFFF
        h = (h * 16777619) & 0xFFFFFFFF
    end
    return h
end

local function isStatus(status, names)
    if type(status) ~= 'string' or status:match('^%s*$') then
        return false
    end
    local s = status:lower():gsub('^%s+', ''):gsub('%s+$', '')
    for i = 1, #names do
        if s == names[i] then
            return true
        end
    end
    return false
end

function Documents.LacksLicense(status)
    return isStatus(status, { 'none', 'unlicensed' })
end

function Documents.LacksVehicleDocument(status)
    if type(status) ~= 'string' or status:match('^%s*$') then
        return true
    end
    return isStatus(status, { 'none', 'unregistered', 'uninsured', 'revoked' })
end

function Documents.Label(kind)
    if kind == 'registration' then
        return 'VEHICLE REGISTRATION'
    end
    if kind == 'insurance' then
        return 'PROOF OF INSURANCE'
    end
    return 'DRIVER LICENSE'
end

function Documents.MissingNote(kind)
    if kind == 'registration' then
        return 'NOT PRODUCED: no registration on file'
    end
    if kind == 'insurance' then
        return 'NOT PRODUCED: no insurance on file'
    end
    return 'NOT PRODUCED: no driver license on file'
end

function Documents.Evaluate(licenseStatus, registrationStatus, insuranceStatus, hasVehicleRecord)
    local list = {}
    local lacksLicense = Documents.LacksLicense(licenseStatus)
    list[1] = {
        kind = 'license',
        produced = not lacksLicense,
        status = licenseStatus,
        note = lacksLicense and Documents.MissingNote('license') or nil,
        label = Documents.Label('license'),
    }
    if hasVehicleRecord then
        local lacksReg = Documents.LacksVehicleDocument(registrationStatus)
        local lacksIns = Documents.LacksVehicleDocument(insuranceStatus)
        list[2] = {
            kind = 'registration',
            produced = not lacksReg,
            status = registrationStatus,
            note = lacksReg and Documents.MissingNote('registration') or nil,
            label = Documents.Label('registration'),
        }
        list[3] = {
            kind = 'insurance',
            produced = not lacksIns,
            status = insuranceStatus,
            note = lacksIns and Documents.MissingNote('insurance') or nil,
            label = Documents.Label('insurance'),
        }
    end
    return list
end

function Documents.Cycle(index, count, direction)
    if not count or count <= 0 then
        return 1
    end
    local i = (index or 1) - 1
    i = (i + ((direction or 1) < 0 and -1 or 1)) % count
    if i < 0 then
        i = i + count
    end
    return i + 1
end

function Documents.Count(cards)
    if type(cards) ~= 'table' then
        return 0
    end
    local count = 0
    for i = 1, 16 do
        if cards[i] == nil then
            break
        end
        count = i
    end
    if count > 0 then
        return count
    end
    for key in pairs(cards) do
        local index = tonumber(key)
        if index and index > count then
            count = index
        end
    end
    return count
end

function Documents.AsList(cards)
    local list = {}
    local count = Documents.Count(cards)
    for i = 1, count do
        list[i] = cards[i] or cards[tostring(i)]
    end
    return list
end

function Documents.HydrateVehicle(vehicle, stored)
    if type(vehicle) ~= 'table' then
        vehicle = {}
    end
    stored = type(stored) == 'table' and stored or {}
    local hydrated = {}
    for key, value in pairs(stored) do
        hydrated[key] = value
    end
    for key, value in pairs(vehicle) do
        if value ~= nil and value ~= '' then
            hydrated[key] = value
        end
    end
    if (not hydrated.plate or hydrated.plate == '') and stored.plate then
        hydrated.plate = stored.plate
    end
    return hydrated
end

function Documents.Insurer(seed)
    local h = Documents.Hash(tostring(seed or '') .. 'ins')
    return INSURERS[(h % #INSURERS) + 1]
end

function Documents.PolicyNumber(seed)
    local h = Documents.Hash(tostring(seed or '') .. 'pol')
    local prefix = Documents.Insurer(seed):sub(1, 2):upper()
    return string.format('%s-%07d-%02d', prefix, h % 10000000, math.floor(h / 10000000) % 100)
end

function Documents.Expiry(today, expired, seed)
    today = today or DelibTime.date('*t')
    local stamp = DelibTime.time({ year = today.year, month = today.month, day = today.day, hour = 12 })
    local h = Documents.Hash(tostring(seed or '') .. 'exp')
    local delta = expired and -(10 + (h % 190)) or (30 + (h % 300))
    return DelibTime.isoDate(stamp + (delta * 86400))
end

function Documents.Stamp(status)
    if type(status) ~= 'string' or status == '' then
        return nil
    end
    local s = status:upper()
    if s == 'EXPIRED' or s == 'SUSPENDED' or s == 'REVOKED' then
        return s
    end
    return nil
end

function Documents.BuildCards(person, vehicle, today)
    person = person or {}
    local hasVehicle = vehicle ~= nil
    local decisions = Documents.Evaluate(person.license, vehicle and vehicle.registration, vehicle and vehicle.insurance, hasVehicle)
    local cards = {}
    for i = 1, #decisions do
        local decision = decisions[i]
        local card = {
            kind = decision.kind,
            label = decision.label,
            produced = decision.produced,
            status = decision.status,
            note = decision.note,
            stamp = decision.produced and Documents.Stamp(decision.status) or nil,
            index = i,
            total = #decisions,
        }
        if decision.kind == 'license' then
            local built = DelibMdt.IdCard.Build(person, person.licenseKind, today)
            card.name = built.name
            card.dob = built.dob
            card.gender = built.gender
            card.sex = built.sex
            card.isMale = built.isMale
            card.licenseNumber = built.licenseNumber
            card.number = built.number
            card.address = built.address
            card.first = built.first
            card.last = built.last
            card.signature = built.signature
            card.title = built.title
            card.department = built.department
            card.driverLicense = built.driverLicense
            card.class = built.class
            card.expiry = built.expiry
            card.exp = built.exp
            card.issued = built.issued
            card.iss = built.iss
            card.statusLine = built.statusLine
            card.statusGood = built.statusGood
            card.expired = built.expired
            card.kind = built.kind
            if not decision.produced then
                card.driverLicense = false
                card.title = 'IDENTIFICATION CARD'
                card.department = 'IDENTIFICATION BUREAU'
                card.class = nil
                card.expiry = '-'
                card.exp = '-'
                card.statusLine = 'NO DRIVER LICENSE'
            end
        elseif decision.kind == 'registration' and vehicle then
            card.plate = vehicle.plate
            card.model = vehicle.model
            card.color = vehicle.color
            card.owner = vehicle.owner
            card.expiry = Documents.Expiry(today, decision.status and decision.status:lower() == 'expired', vehicle.plate)
        elseif decision.kind == 'insurance' and vehicle then
            card.plate = vehicle.plate
            card.owner = vehicle.owner
            card.insurer = Documents.Insurer(vehicle.plate)
            card.policy = Documents.PolicyNumber(vehicle.plate)
            card.expiry = Documents.Expiry(today, decision.status and decision.status:lower() == 'expired', (vehicle.plate or '') .. 'ins')
        end
        cards[i] = card
    end
    return cards
end
