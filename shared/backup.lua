DelibMdt = DelibMdt or {}

local Backup = {}
DelibMdt.Backup = Backup

local MAP = {
    ['code 2'] = { unitType = 'police', code = 2 },
    code2 = { unitType = 'police', code = 2 },
    ['code 3'] = { unitType = 'police', code = 3 },
    code3 = { unitType = 'police', code = 3 },
    backup = { unitType = 'police', code = 3 },
    ['req backup'] = { unitType = 'police', code = 3 },
    ems = { unitType = 'ems', code = 2 },
    ambulance = { unitType = 'ems', code = 2 },
    fire = { unitType = 'ems', code = 2 },
    tow = { unitType = 'tow', code = 2 },
    ['prisoner transport'] = { unitType = 'police', code = 2 },
}

local function normalize(value)
    if type(value) ~= 'string' then
        return ''
    end
    local text = value:gsub('^%s+', ''):gsub('%s+$', '')
    text = text:gsub('[_%-]+', ' ')
    text = text:gsub('%s+', ' ')
    return string.lower(text)
end

function Backup.Resolve(kind)
    local key = normalize(kind)
    local mapped = MAP[key] or MAP[key:gsub(' ', '')]
    if mapped then
        return mapped.unitType, mapped.code
    end
    return 'police', 2
end

function Backup.FallbackMessage(kind)
    return (kind or 'Backup') .. ' requested. DELIB_Core is not started.'
end

function Backup.SuccessMessage(kind, unitType, code)
    local label = kind or unitType or 'Backup'
    return ('%s requested (%s, Code %s).'):format(label, unitType or 'police', tostring(code or 2))
end

function Backup.FailureMessage(kind, reason)
    return ('%s request failed: %s'):format(kind or 'Backup', tostring(reason or 'unknown'))
end

-- Forwards an MDT backup click to DELIB_Core's server RequestBackup export.
-- `opts.request(source, unitType, { code })` should call the Core export.
function Backup.Forward(kind, opts)
    opts = type(opts) == 'table' and opts or {}
    local unitType, code = Backup.Resolve(kind)
    if opts.coreStarted ~= true then
        return {
            ok = false,
            fallback = true,
            unitType = unitType,
            code = code,
            message = Backup.FallbackMessage(kind),
        }
    end
    if type(opts.request) ~= 'function' then
        return {
            ok = false,
            fallback = false,
            unitType = unitType,
            code = code,
            reason = 'missing_handler',
            message = Backup.FailureMessage(kind, 'missing_handler'),
        }
    end
    local ok, result = pcall(opts.request, opts.source, unitType, { code = code })
    if not ok then
        return {
            ok = false,
            fallback = false,
            unitType = unitType,
            code = code,
            reason = 'export_error',
            message = Backup.FailureMessage(kind, result),
        }
    end
    if type(result) == 'table' and result.ok == false then
        return {
            ok = false,
            fallback = false,
            unitType = unitType,
            code = code,
            reason = result.reason,
            data = result.data,
            message = Backup.FailureMessage(kind, result.reason),
        }
    end
    return {
        ok = true,
        fallback = false,
        unitType = unitType,
        code = code,
        data = type(result) == 'table' and result.data or result,
        message = Backup.SuccessMessage(kind, unitType, code),
    }
end
