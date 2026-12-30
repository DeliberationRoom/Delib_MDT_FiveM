DelibMdt = DelibMdt or {}

local Json = {}
DelibMdt.Json = Json

local function isArray(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= 'number' or k < 1 or k ~= math.floor(k) then
            return false
        end
        if k > n then
            n = k
        end
    end
    return n == #t
end

local escapeMap = {
    ['"'] = '\\"',
    ['\\'] = '\\\\',
    ['\b'] = '\\b',
    ['\f'] = '\\f',
    ['\n'] = '\\n',
    ['\r'] = '\\r',
    ['\t'] = '\\t',
}

local function escapeString(s)
    return '"' .. tostring(s):gsub('[%z\1-\31\\"]', function(c)
        return escapeMap[c] or string.format('\\u%04x', string.byte(c))
    end) .. '"'
end

Json.MaxDepth = 32

local function encodeValue(value, seen, depth)
    local kind = type(value)
    if value == nil then
        return 'null'
    end
    if kind == 'boolean' then
        return value and 'true' or 'false'
    end
    if kind == 'number' then
        if value ~= value or value == math.huge or value == -math.huge then
            return 'null'
        end
        if math.type and math.type(value) == 'integer' then
            return string.format('%d', value)
        end
        return string.format('%.14g', value)
    end
    if kind == 'string' then
        return escapeString(value)
    end
    if kind ~= 'table' then
        return 'null'
    end
    depth = depth or 0
    if depth >= (Json.MaxDepth or 32) then
        return 'null'
    end
    seen = seen or {}
    if seen[value] then
        return 'null'
    end
    seen[value] = true
    local encoded
    if isArray(value) then
        local parts = {}
        for i = 1, #value do
            parts[i] = encodeValue(value[i], seen, depth + 1)
        end
        encoded = '[' .. table.concat(parts, ',') .. ']'
    else
        local keys = {}
        for k in pairs(value) do
            keys[#keys + 1] = tostring(k)
        end
        table.sort(keys)
        local parts = {}
        for i = 1, #keys do
            local k = keys[i]
            local v = value[k]
            if v == nil then
                v = value[tonumber(k)]
            end
            parts[#parts + 1] = escapeString(k) .. ':' .. encodeValue(v, seen, depth + 1)
        end
        encoded = '{' .. table.concat(parts, ',') .. '}'
    end
    seen[value] = nil
    return encoded
end

function Json.encode(value)
    return encodeValue(value, {}, 0)
end

local function skipWs(s, i)
    local _, j = s:find('^[ \t\r\n]*', i)
    return (j or i - 1) + 1
end

local parseValue

local function parseString(s, i)
    i = i + 1
    local out = {}
    while i <= #s do
        local c = s:sub(i, i)
        if c == '"' then
            return table.concat(out), i + 1
        end
        if c == '\\' then
            local n = s:sub(i + 1, i + 1)
            local map = { ['"'] = '"', ['\\'] = '\\', ['/'] = '/', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }
            if n == 'u' then
                local hex = s:sub(i + 2, i + 5)
                local code = tonumber(hex, 16) or 0
                if code < 128 then
                    out[#out + 1] = string.char(code)
                else
                    out[#out + 1] = '?'
                end
                i = i + 6
            else
                out[#out + 1] = map[n] or n
                i = i + 2
            end
        else
            out[#out + 1] = c
            i = i + 1
        end
    end
    error('unterminated string')
end

local function parseNumber(s, i)
    local num = s:match('^-?%d+%.?%d*[eE]?[+-]?%d*', i)
    if not num or num == '' then
        error('invalid number at ' .. i)
    end
    return tonumber(num), i + #num
end

local function parseArray(s, i)
    i = skipWs(s, i + 1)
    local arr = {}
    if s:sub(i, i) == ']' then
        return arr, i + 1
    end
    while true do
        local v
        v, i = parseValue(s, i)
        arr[#arr + 1] = v
        i = skipWs(s, i)
        local c = s:sub(i, i)
        if c == ']' then
            return arr, i + 1
        end
        if c ~= ',' then
            error('expected comma in array')
        end
        i = skipWs(s, i + 1)
    end
end

local function parseObject(s, i)
    i = skipWs(s, i + 1)
    local obj = {}
    if s:sub(i, i) == '}' then
        return obj, i + 1
    end
    while true do
        if s:sub(i, i) ~= '"' then
            error('expected object key')
        end
        local key
        key, i = parseString(s, i)
        i = skipWs(s, i)
        if s:sub(i, i) ~= ':' then
            error('expected colon')
        end
        local v
        v, i = parseValue(s, skipWs(s, i + 1))
        obj[key] = v
        i = skipWs(s, i)
        local c = s:sub(i, i)
        if c == '}' then
            return obj, i + 1
        end
        if c ~= ',' then
            error('expected comma in object')
        end
        i = skipWs(s, i + 1)
    end
end

parseValue = function(s, i)
    i = skipWs(s, i)
    local c = s:sub(i, i)
    if c == '"' then
        return parseString(s, i)
    end
    if c == '{' then
        return parseObject(s, i)
    end
    if c == '[' then
        return parseArray(s, i)
    end
    if c == 't' and s:sub(i, i + 3) == 'true' then
        return true, i + 4
    end
    if c == 'f' and s:sub(i, i + 4) == 'false' then
        return false, i + 5
    end
    if c == 'n' and s:sub(i, i + 3) == 'null' then
        return nil, i + 4
    end
    if c == '-' or (c and c:match('%d')) then
        return parseNumber(s, i)
    end
    error('unexpected token at ' .. i)
end

function Json.decode(text)
    if type(text) ~= 'string' or text == '' then
        return nil, 'empty'
    end
    local ok, value = pcall(function()
        local v = parseValue(text, 1)
        return v
    end)
    if not ok then
        return nil, value
    end
    return value
end

function Json.encodeNative(value)
    if type(json) == 'table' and type(json.encode) == 'function' then
        local ok, encoded = pcall(json.encode, value)
        if ok and type(encoded) == 'string' then
            return encoded
        end
    end
    return Json.encode(value)
end

function Json.byteSize(value)
    local encoded = Json.encode(value)
    return type(encoded) == 'string' and #encoded or 0
end

function Json.decodeNative(text)
    if type(json) == 'table' and type(json.decode) == 'function' then
        local ok, decoded = pcall(json.decode, text)
        if ok then
            return decoded
        end
    end
    return Json.decode(text)
end
