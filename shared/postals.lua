DelibMdt = DelibMdt or {}

local Postals = {}
DelibMdt.Postals = Postals

local index = nil

function Postals.LoadFromTable(list)
    index = {}
    if type(list) ~= 'table' then
        return 0
    end
    for i = 1, #list do
        local item = list[i]
        if item and item.code and item.x and item.y then
            index[#index + 1] = {
                code = tostring(item.code),
                x = tonumber(item.x) or 0,
                y = tonumber(item.y) or 0,
            }
        end
    end
    return #index
end

function Postals.LoadJson(text, jsonLib)
    jsonLib = jsonLib or DelibMdt.Json
    local decoded = jsonLib.decode(text)
    if type(decoded) ~= 'table' then
        return 0
    end
    return Postals.LoadFromTable(decoded)
end

function Postals.Count()
    return index and #index or 0
end

function Postals.Nearest(x, y)
    if not index or #index == 0 then
        return nil
    end
    x = tonumber(x) or 0
    y = tonumber(y) or 0
    local best, bestDist = index[1], math.huge
    for i = 1, #index do
        local dx = index[i].x - x
        local dy = index[i].y - y
        local dist = dx * dx + dy * dy
        if dist < bestDist then
            bestDist = dist
            best = index[i]
        end
    end
    return best
end

function Postals.Find(code)
    if not index then
        return nil
    end
    local wanted = tostring(code or ''):gsub('%s+', '')
    for i = 1, #index do
        if index[i].code == wanted then
            return index[i]
        end
    end
    return nil
end

function Postals.Describe(x, y, street)
    local nearest = Postals.Nearest(x, y)
    local postal = nearest and nearest.code or ''
    street = street or ''
    if postal ~= '' and street ~= '' then
        return 'Postal ' .. postal .. ', ' .. street
    end
    if postal ~= '' then
        return 'Postal ' .. postal
    end
    return street
end
