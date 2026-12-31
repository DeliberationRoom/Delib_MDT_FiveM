DelibMdt = DelibMdt or {}

-- FiveM exposes the OS library on the server only. Shared and client code must use this helper.
-- Detect the runtime at call time: natives and BOOL results are not safe to latch at file load.
local Time = {}
DelibMdt.Time = Time
DelibTime = Time

local cachedOffset = 0
local fallbackWarned = false

local SECONDS_PER_DAY = 86400

-- Howard Hinnant civil calendar conversion, Unix epoch, UTC.
local function daysFromCivil(year, month, day)
    year = month <= 2 and year - 1 or year
    local era = (year >= 0 and year or year - 399) // 400
    local yoe = year - era * 400
    local mp = month + (month > 2 and -3 or 9)
    local doy = (153 * mp + 2) // 5 + day - 1
    local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
    return era * 146097 + doe - 719468
end

local function civilFromDays(days)
    days = days + 719468
    local era = (days >= 0 and days or days - 146096) // 146097
    local doe = days - era * 146097
    local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
    local year = yoe + era * 400
    local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
    local mp = (5 * doy + 2) // 153
    local day = doy - (153 * mp + 2) // 5 + 1
    local month = mp + (mp < 10 and 3 or -9)
    year = month <= 2 and year + 1 or year
    return year, month, day
end

local function utcTable(stamp)
    stamp = math.floor(tonumber(stamp) or 0)
    local days = stamp // SECONDS_PER_DAY
    local rem = stamp % SECONDS_PER_DAY
    local year, month, day = civilFromDays(days)
    local hour = rem // 3600
    local min = (rem % 3600) // 60
    local sec = rem % 60
    local yday = daysFromCivil(year, month, day) - daysFromCivil(year, 1, 1) + 1
    -- 1970-01-01 was Thursday; Lua wday is 1 = Sunday.
    local wday = (days + 4) % 7 + 1
    return {
        year = year,
        month = month,
        day = day,
        hour = hour,
        min = min,
        sec = sec,
        wday = wday,
        yday = yday,
        isdst = false,
    }
end

local FORMATTERS = {
    ['%'] = function()
        return '%'
    end,
    Y = function(t)
        return string.format('%04d', t.year)
    end,
    y = function(t)
        return string.format('%02d', t.year % 100)
    end,
    m = function(t)
        return string.format('%02d', t.month)
    end,
    d = function(t)
        return string.format('%02d', t.day)
    end,
    H = function(t)
        return string.format('%02d', t.hour)
    end,
    M = function(t)
        return string.format('%02d', t.min)
    end,
    S = function(t)
        return string.format('%02d', t.sec)
    end,
    I = function(t)
        local hour = t.hour % 12
        if hour == 0 then
            hour = 12
        end
        return string.format('%02d', hour)
    end,
    p = function(t)
        return t.hour < 12 and 'AM' or 'PM'
    end,
    w = function(t)
        return tostring(t.wday - 1)
    end,
    j = function(t)
        return string.format('%03d', t.yday)
    end,
}

local function formatUtc(fmt, stamp)
    fmt = tostring(fmt or '%Y-%m-%d %H:%M:%S')
    if fmt == '*t' or fmt == '!*t' then
        return utcTable(stamp)
    end
    if fmt:sub(1, 1) == '!' then
        fmt = fmt:sub(2)
        if fmt == '*t' then
            return utcTable(stamp)
        end
    end
    local parts = utcTable(stamp)
    return (fmt:gsub('%%(.)', function(spec)
        local formatter = FORMATTERS[spec]
        if formatter then
            return formatter(parts)
        end
        return '%' .. spec
    end))
end

local function getOsLib()
    local lib = os
    if type(lib) ~= 'table' then
        return nil
    end
    if type(lib.time) ~= 'function' or type(lib.date) ~= 'function' then
        return nil
    end
    return lib
end

local function isServerRuntime()
    local probe = IsDuplicityVersion
    if probe == nil then
        return false
    end
    local ok, value = pcall(probe)
    if not ok then
        return false
    end
    -- FiveM BOOL natives commonly return 1/0 rather than true/false.
    return value == true or value == 1
end

local function gameTimerSeconds()
    local native = GetGameTimer
    if native == nil then
        return 0
    end
    local ok, ms = pcall(native)
    if ok and type(ms) == 'number' then
        return ms // 1000
    end
    return 0
end

local function rememberStamp(stamp)
    stamp = math.floor(tonumber(stamp) or 0)
    cachedOffset = stamp - gameTimerSeconds()
    return stamp
end

local function fallbackNow()
    if not fallbackWarned then
        fallbackWarned = true
        print('[DELIB_MDT] DelibTime: no OS clock or GetCloudTimeAsInt; using GetGameTimer fallback')
    end
    return gameTimerSeconds() + cachedOffset
end

local function readCloudTime()
    local native = GetCloudTimeAsInt
    if native == nil then
        return nil
    end
    local ok, stamp = pcall(native)
    if ok and type(stamp) == 'number' then
        return rememberStamp(stamp)
    end
    return nil
end

-- Call-time clock: server/os first, then client cloud time, then GetGameTimer.
local function resolveOsLib()
    local lib = getOsLib()
    if isServerRuntime() and lib then
        return lib
    end
    if lib then
        return lib
    end
    return nil
end

function Time.now()
    local lib = resolveOsLib()
    if lib then
        return rememberStamp(lib.time())
    end
    local cloud = readCloudTime()
    if cloud then
        return cloud
    end
    return fallbackNow()
end

function Time.time(fields)
    if fields == nil then
        return Time.now()
    end
    local lib = resolveOsLib()
    if lib then
        return lib.time(fields)
    end
    local year = tonumber(fields.year)
    local month = tonumber(fields.month)
    local day = tonumber(fields.day)
    if not year or not month or not day then
        error('DelibTime.time requires year, month, and day', 2)
    end
    -- Match Lua's date-table conversion, which defaults hour to 12 when omitted.
    local hour = fields.hour ~= nil and tonumber(fields.hour) or 12
    local min = fields.min ~= nil and tonumber(fields.min) or 0
    local sec = fields.sec ~= nil and tonumber(fields.sec) or 0
    return daysFromCivil(year, month, day) * SECONDS_PER_DAY + hour * 3600 + min * 60 + sec
end

function Time.date(fmt, stamp)
    if stamp == nil then
        stamp = Time.now()
    end
    local lib = resolveOsLib()
    if lib then
        if fmt == nil then
            return lib.date()
        end
        return lib.date(fmt, stamp)
    end
    return formatUtc(fmt, stamp)
end

function Time.isoDate(stamp)
    return Time.date('%Y-%m-%d', stamp)
end
