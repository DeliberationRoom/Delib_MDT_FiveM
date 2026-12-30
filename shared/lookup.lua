DelibMdt = DelibMdt or {}

local Lookup = {}
DelibMdt.Lookup = Lookup

function Lookup.NormalizeSpaces(value)
    local text = tostring(value or ''):gsub('[%s]+', ' '):match('^%s*(.-)%s*$') or ''
    return text
end

function Lookup.NormalizePlate(value)
    return (tostring(value or ''):upper():gsub('[^%w]', ''))
end

local function isDigits(s)
    return s:match('^%d+$') ~= nil
end

function Lookup.Classify(query)
    local q = Lookup.NormalizeSpaces(query)
    if q == '' then
        return 'all'
    end
    if q:match('^%d%d%d%d%d%d%d%d$') or q:match('^%d+[%-%/.]%d+') then
        return 'person'
    end
    if q:match("^[%a][%a%s%.'%-]*$") then
        if q:find(' ', 1, true) then
            return 'person'
        end
        return 'all'
    end
    local compact = Lookup.NormalizePlate(q)
    local hasDigit = compact:match('%d') ~= nil
    local hasLetter = compact:match('%a') ~= nil
    if hasDigit and hasLetter then
        if compact:match('^%a%d+$') and not q:find(' ', 1, true) then
            return 'all'
        end
        return 'plate'
    end
    return 'all'
end

function Lookup.SearchesPeople(mode, query)
    mode = (mode or 'all'):lower()
    if mode == 'people' or mode == 'person' then
        return true
    end
    return (mode == 'all') and Lookup.Classify(query) ~= 'plate'
end

function Lookup.SearchesPlates(mode, query)
    mode = (mode or 'all'):lower()
    if mode == 'plates' or mode == 'plate' then
        return true
    end
    return (mode == 'all') and Lookup.Classify(query) ~= 'person'
end

function Lookup.DetectedLabel(mode, query)
    mode = (mode or 'all'):lower()
    if mode == 'people' or mode == 'person' then
        return 'PEOPLE ONLY'
    end
    if mode == 'plates' or mode == 'plate' then
        return 'PLATES ONLY'
    end
    if Lookup.NormalizeSpaces(query) == '' then
        return 'AUTO-DETECT'
    end
    local people = Lookup.SearchesPeople('all', query)
    local plates = Lookup.SearchesPlates('all', query)
    if people and plates then
        return 'AUTO: PEOPLE + PLATES'
    end
    if people then
        return 'AUTO: PERSON'
    end
    return 'AUTO: PLATE'
end

local function contains(value, term)
    return type(value) == 'string' and value:lower():find(term:lower(), 1, true) ~= nil
end

function Lookup.DobMatches(dob, query)
    if type(dob) ~= 'string' or dob == '' then
        return false
    end
    local y, m, d = dob:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
    if not y then
        return false
    end
    local tokens = {}
    for token in tostring(query or ''):gmatch('[^%-%/.%s]+') do
        tokens[#tokens + 1] = token
    end
    if #tokens == 0 then
        return false
    end
    for i = 1, #tokens do
        if not isDigits(tokens[i]) then
            return false
        end
        if #tokens > 1 and #tokens[i] == 1 then
            tokens[i] = '0' .. tokens[i]
        end
    end
    local compact = table.concat(tokens)
    if #compact < 4 then
        return false
    end
    local ymd = y .. m .. d
    local mdy = m .. d .. y
    local dmy = d .. m .. y
    if #tokens == 1 then
        return ymd:find(compact, 1, true) ~= nil or mdy:sub(-#compact) == compact
    end
    return ymd:sub(1, #compact) == compact or mdy:sub(1, #compact) == compact or dmy:sub(1, #compact) == compact
end

function Lookup.IdMatches(id, query)
    local wanted = Lookup.NormalizePlate(query)
    local have = Lookup.NormalizePlate(id)
    if #wanted < 3 or have == '' or not wanted:match('%d') then
        return false
    end
    return have:sub(1, #wanted) == wanted or have:find(wanted, 1, true) ~= nil
end

function Lookup.MatchPeople(people, query)
    local wanted = Lookup.NormalizeSpaces(query)
    local result = {}
    if type(people) ~= 'table' or wanted == '' then
        return result
    end
    local exact = {}
    for i = 1, #people do
        local person = people[i]
        if person and Lookup.NormalizeSpaces(person.name):lower() == wanted:lower() then
            exact[#exact + 1] = person
        end
    end
    if #exact > 0 then
        return exact
    end
    local words = {}
    for word in wanted:gmatch('%S+') do
        words[#words + 1] = word
    end
    for i = 1, #people do
        local person = people[i]
        if person then
            local byName = person.name and true or false
            if byName then
                for w = 1, #words do
                    if not contains(person.name, words[w]) then
                        byName = false
                        break
                    end
                end
            end
            local byDob = Lookup.DobMatches(person.dob, wanted)
            local byId = Lookup.IdMatches(person.idNumber or person.licenseNumber, wanted)
            if byName or byDob or byId then
                result[#result + 1] = person
            end
        end
    end
    return result
end

function Lookup.MatchPlates(vehicles, query)
    local wanted = Lookup.NormalizePlate(query)
    local result = {}
    if type(vehicles) ~= 'table' or #wanted < 2 then
        return result
    end
    local seen = {}
    local candidates = {}
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        if vehicle then
            local plate = Lookup.NormalizePlate(vehicle.plate)
            if plate ~= '' and not seen[plate] then
                seen[plate] = true
                candidates[#candidates + 1] = { plate = plate, vehicle = vehicle }
            end
        end
    end
    local exact = {}
    for i = 1, #candidates do
        if candidates[i].plate == wanted then
            exact[#exact + 1] = candidates[i].vehicle
        end
    end
    if #exact > 0 then
        return exact
    end
    for i = 1, #candidates do
        if candidates[i].plate:sub(1, #wanted) == wanted then
            result[#result + 1] = candidates[i].vehicle
        end
    end
    for i = 1, #candidates do
        local plate = candidates[i].plate
        if plate:sub(1, #wanted) ~= wanted and plate:find(wanted, 1, true) then
            result[#result + 1] = candidates[i].vehicle
        end
    end
    return result
end

function Lookup.NearbyLimit()
    return (Config and tonumber(Config.LookupNearbyRange)) or 25.0
end

function Lookup.IsNearbyDistance(distance, limit)
    local dist = tonumber(distance)
    if not dist then
        return false
    end
    return dist <= (tonumber(limit) or Lookup.NearbyLimit())
end

function Lookup.AllowHistorySearch(query)
    return Lookup.NormalizeSpaces(query) ~= ''
end

function Lookup.NearbyVehicles(vehicles, limit)
    local out = {}
    limit = tonumber(limit) or Lookup.NearbyLimit()
    if type(vehicles) ~= 'table' then
        return out
    end
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        if vehicle and Lookup.NormalizePlate(vehicle.plate) ~= '' and Lookup.IsNearbyDistance(vehicle.distance, limit) then
            out[#out + 1] = vehicle
        end
    end
    table.sort(out, function(a, b)
        return (tonumber(a.distance) or 9999) < (tonumber(b.distance) or 9999)
    end)
    return out
end

-- Auto-suggest / quick-fill uses only a live LPR hit or a currently nearby vehicle.
-- Historical registry plates are ignored even if they were scanned earlier.
function Lookup.AutoSuggest(nearbyVehicles, lprPlate, _historyVehicles)
    local nearby = Lookup.NearbyVehicles(nearbyVehicles)
    local live = Lookup.NormalizePlate(lprPlate)
    if live ~= '' then
        for i = 1, #nearby do
            if Lookup.NormalizePlate(nearby[i].plate) == live then
                return live, 'lpr', nearby[i]
            end
        end
        -- Live LPR is treated as currently nearby even if distance was omitted.
        return live, 'lpr', { plate = live, source = 'lpr' }
    end
    if nearby[1] then
        return Lookup.NormalizePlate(nearby[1].plate), 'nearby', nearby[1]
    end
    return '', nil, nil
end

function Lookup.AddRecent(list, query, cap)
    list = list or {}
    cap = cap or 8
    local q = Lookup.NormalizeSpaces(query)
    if q == '' then
        return list
    end
    local nextList = { q }
    for i = 1, #list do
        if list[i]:lower() ~= q:lower() then
            nextList[#nextList + 1] = list[i]
        end
        if #nextList >= cap then
            break
        end
    end
    return nextList
end
