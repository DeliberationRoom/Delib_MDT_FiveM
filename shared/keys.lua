DelibMdt = DelibMdt or {}

local Keys = {}
DelibMdt.Keys = Keys

local allowed = {}
for i = 1, 26 do
    allowed[string.char(64 + i)] = true
end
for i = 0, 9 do
    allowed[tostring(i)] = true
end
for i = 1, 24 do
    allowed['F' .. i] = true
end

function Keys.Normalize(key)
    if type(key) ~= 'string' then
        return nil
    end
    local trimmed = key:match('^%s*(.-)%s*$') or ''
    if trimmed == '\\' or trimmed:upper() == 'BACKSLASH' or trimmed:upper() == 'OEM5' then
        return 'BACKSLASH'
    end
    return trimmed:upper()
end

function Keys.IsAllowedBind(key, opts)
    opts = opts or {}
    local normalized = Keys.Normalize(key)
    if not normalized then
        return false
    end
    if normalized == 'BACKSLASH' then
        return opts.allowBackslash == true
    end
    return allowed[normalized] == true
end

function Keys.MappingName(key)
    local normalized = Keys.Normalize(key)
    if normalized == 'BACKSLASH' then
        return '\\'
    end
    return normalized
end
