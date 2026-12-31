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

function IdCard.Department(driverLicense)
    return driverLicense and 'DEPARTMENT OF MOTOR VEHICLES' or 'IDENTIFICATION BUREAU'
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

function IdCard.StatusIsGood(licenseStatus)
    return type(licenseStatus) == 'string' and licenseStatus:lower():gsub('^%s+', ''):gsub('%s+$', '') == 'valid'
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

local function titleCaseWord(word)
    word = tostring(word or ''):lower()
    if word == '' then
        return ''
    end
    return word:sub(1, 1):upper() .. word:sub(2)
end

function IdCard.SignatureText(first, last)
    local given = first == '-' and '' or tostring(first or '')
    local parts = {}
    for word in (given .. ' ' .. tostring(last or '')):gmatch('%S+') do
        parts[#parts + 1] = titleCaseWord(word)
    end
    return table.concat(parts, ' ')
end

function IdCard.DateText(iso)
    if type(iso) ~= 'string' or iso:match('^%s*$') then
        return '-'
    end
    local y, m, d = iso:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)')
    if y then
        return string.format('%s/%s/%s', m, d, y)
    end
    local mm, dd, yy = iso:match('^(%d%d)/(%d%d)/(%d%d%d%d)$')
    if mm then
        return iso
    end
    return iso
end

function IdCard.ParseDate(iso)
    if type(iso) ~= 'string' then
        return nil
    end
    local y, m, d = iso:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)')
    if not y then
        m, d, y = iso:match('^(%d%d)/(%d%d)/(%d%d%d%d)$')
    end
    if not y then
        return nil
    end
    return { year = tonumber(y), month = tonumber(m), day = tonumber(d) }
end

function IdCard.IssuedText(expiry)
    local parsed = IdCard.ParseDate(expiry)
    if not parsed then
        return '-'
    end
    return string.format('%02d/%02d/%04d', parsed.month, parsed.day, parsed.year - 5)
end

function IdCard.SexLetter(person)
    person = person or {}
    if person.isMale == true then
        return 'M'
    end
    if person.isMale == false then
        return 'F'
    end
    local raw = tostring(person.sex or person.gender or ''):upper()
    if raw:sub(1, 1) == 'F' then
        return 'F'
    end
    return 'M'
end

function IdCard.FormatAddress(person)
    person = person or {}
    local address = tostring(person.address or ''):gsub('^%s+', ''):gsub('%s+$', '')
    local postal = tostring(person.postal or ''):gsub('%s+', '')
    if address == '' then
        address = 'San Andreas'
    end
    address = address:gsub(',%s*Los Santos', ', San Andreas'):gsub(',%s*Los Santos$', ', San Andreas')
    if not address:find('San Andreas', 1, true) then
        address = address:gsub(',%s*$', '') .. ', San Andreas'
    end
    if postal ~= '' and not address:find(postal, 1, true) then
        address = postal .. ' ' .. address
    end
    return address
end

function IdCard.ExpiryText(person, driverLicense, today)
    if not driverLicense then
        return '-'
    end
    person = person or {}
    local expiry = person.licenseExpiry or person.expiry or ''
    if expiry == '' then
        expiry = Documents.Expiry(today, tostring(person.license or ''):lower() == 'expired', tostring(person.name or '') .. tostring(person.dob or ''))
    end
    return IdCard.DateText(expiry)
end

function IdCard.Expired(person, driverLicense, today)
    if not driverLicense then
        return false
    end
    local status = tostring(person and person.license or ''):lower()
    if status == 'expired' then
        return true
    end
    local expiry = person and (person.licenseExpiry or person.expiry)
    local parsed = IdCard.ParseDate(expiry)
    if not parsed then
        return false
    end
    today = today or DelibTime.date('*t')
    local stamp = DelibTime.time({ year = parsed.year, month = parsed.month, day = parsed.day, hour = 12 })
    local now = DelibTime.time({ year = today.year, month = today.month, day = today.day, hour = 12 })
    return stamp < now
end

function IdCard.StatusLine(person, driverLicense, today)
    person = person or {}
    if not driverLicense then
        if IdCard.IsNoLicense(person.license) or not IdCard.StatusIsGood(person.license) then
            return 'NO DRIVER LICENSE'
        end
        return nil
    end
    if IdCard.Expired(person, true, today) then
        return 'STATUS: EXPIRED'
    end
    local status = IdCard.StatusText(person.license)
    if status == 'SUSPENDED' or status == 'REVOKED' or status == 'EXPIRED' then
        return 'STATUS: ' .. status
    end
    if not IdCard.StatusIsGood(person.license) then
        return 'STATUS: ' .. status
    end
    return nil
end

function IdCard.Build(person, givenKind, today)
    person = person or {}
    local driver = IdCard.IsDriverLicenseCard(givenKind, person.license)
    local first, last = IdCard.SplitName(person.name)
    local sex = IdCard.SexLetter(person)
    local expiry = IdCard.ExpiryText(person, driver, today)
    local expired = IdCard.Expired(person, driver, today)
    return {
        kind = driver and 'license' or 'id',
        title = IdCard.Title(driver),
        department = IdCard.Department(driver),
        driverLicense = driver,
        first = first,
        last = last,
        name = (person.name or 'UNKNOWN'):upper(),
        signature = IdCard.SignatureText(first, last),
        dob = IdCard.DateText(person.dob),
        gender = sex == 'F' and 'FEMALE' or 'MALE',
        sex = sex,
        isMale = sex == 'M',
        licenseNumber = person.licenseNumber or IdCard.LicenseNumber(person.name, person.dob),
        number = person.licenseNumber or IdCard.LicenseNumber(person.name, person.dob),
        class = driver and 'C' or nil,
        status = IdCard.StatusText(person.license),
        statusGood = driver and IdCard.StatusIsGood(person.license) and not expired,
        statusLine = IdCard.StatusLine(person, driver, today),
        stamp = Documents.Stamp(person.license),
        address = IdCard.FormatAddress(person),
        expiry = driver and expiry or '-',
        exp = driver and expiry or '-',
        expired = expired,
        issued = driver and IdCard.IssuedText(person.licenseExpiry or person.expiry or expiry) or '-',
        iss = driver and IdCard.IssuedText(person.licenseExpiry or person.expiry or expiry) or '-',
        photoTxd = person.photoTxd,
        branding = nil,
    }
end
