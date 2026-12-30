DelibMdt = DelibMdt or {}

local Duty = {}
DelibMdt.Duty = Duty

local TO_CORE = {
    ['in service'] = 'available',
    available = 'available',
    ['en route'] = 'enroute',
    enroute = 'enroute',
    ['on scene'] = 'on_scene',
    on_scene = 'on_scene',
    busy = 'busy',
    ['off duty'] = 'off_duty',
    off_duty = 'off_duty',
    ['traffic stop'] = 'on_scene',
    pursuit = 'busy',
}

local TO_LABEL = {
    available = 'In Service',
    ['in service'] = 'In Service',
    enroute = 'En Route',
    ['en route'] = 'En Route',
    on_scene = 'On Scene',
    ['on scene'] = 'On Scene',
    busy = 'Busy',
    off_duty = 'Off Duty',
    ['off duty'] = 'Off Duty',
    ['traffic stop'] = 'On Scene',
    pursuit = 'Busy',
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

function Duty.ToCore(status)
    local key = normalize(status)
    if key == '' then
        return 'available'
    end
    return TO_CORE[key] or TO_CORE[key:gsub(' ', '_')] or nil
end

function Duty.ToLabel(status)
    local key = normalize(status)
    if key == '' then
        return 'In Service'
    end
    local mapped = TO_LABEL[key] or TO_LABEL[key:gsub(' ', '_')]
    if mapped then
        return mapped
    end
    if type(status) == 'string' and status ~= '' then
        return status
    end
    return 'In Service'
end

function Duty.IsOffDuty(status)
    return Duty.ToCore(status) == 'off_duty'
end

-- Core rejects off_duty through RequestAvailability; Off Duty must call RequestDuty(false).
function Duty.CorePlan(status, officer)
    local availability = Duty.ToCore(status) or 'available'
    if availability == 'off_duty' then
        return {
            action = 'setDuty',
            onDuty = false,
            availability = 'off_duty',
        }
    end
    local onDuty = type(officer) == 'table' and officer.onDuty == true
    if not onDuty then
        return {
            action = 'setDuty',
            onDuty = true,
            availability = availability,
        }
    end
    return {
        action = 'availability',
        availability = availability,
    }
end
