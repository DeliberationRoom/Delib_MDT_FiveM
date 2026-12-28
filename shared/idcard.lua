DelibMdt = DelibMdt or {}

local IdCard = {}
DelibMdt.IdCard = IdCard

local Documents = DelibMdt.Documents

function IdCard.IsNoLicense(status)
    return Documents.LacksLicense(status)
end

function IdCard.IsDriverLicenseCard(givenKind, licenseStatus)
    if type(givenKind) == 'string' and givenKind:upper() == 'ID' then
        return false
    end
    return not IdCard.IsNoLicense(licenseStatus)
end

function IdCard.Title(driverLicense)
    return driverLicense and 'DRIVER LICENSE' or 'IDENTIFICATION CARD'
end

function IdCard.StatusText(licenseStatus)
    if type(licenseStatus) ~= 'string' or licenseStatus:match('^%s*$') then
        return 'UNKNOWN'
    end
    if IdCard.IsNoLicense(licenseStatus) then
        return 'NONE'
    end
    return licenseStatus:upper()
end

function IdCard.LicenseNumber(name, dob)
    local seed = (tostring(name or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')) .. '|' .. tostring(dob or ''):gsub('^%s+', ''):gsub('%s+$', '')
    local h = Documents.Hash(seed)
    local letter = string.char(65 + (h % 26))
    local digits = math.floor(h / 26) % 10000000
    return string.format('%s%07d', letter, digits)
end

function IdCard.SplitName(name)
    local n = tostring(name or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')
    if n == '' then
        return 'UNKNOWN', 'UNKNOWN'
    end
    local parts = {}
    for part in n:gmatch('%S+') do
        parts[#parts + 1] = part
    end
    if #parts == 1 then
        return '-', parts[1]
    end
    local last = parts[#parts]
    local first = table.concat(parts, ' ', 1, #parts - 1)
    return first, last
end

function IdCard.Build(person, givenKind)
    person = person or {}
    local driver = IdCard.IsDriverLicenseCard(givenKind, person.license)
    local first, last = IdCard.SplitName(person.name)
    return {
        kind = driver and 'license' or 'id',
        title = IdCard.Title(driver),
        first = first,
        last = last,
        name = (person.name or 'UNKNOWN'):upper(),
        dob = person.dob or '-',
        gender = (person.gender or '-'):upper(),
        licenseNumber = person.licenseNumber or IdCard.LicenseNumber(person.name, person.dob),
        status = IdCard.StatusText(person.license),
        stamp = Documents.Stamp(person.license),
        address = person.address or 'SAN ANDREAS',
        expiry = person.licenseExpiry or '',
        branding = nil,
    }
end
