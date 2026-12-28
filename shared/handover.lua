DelibMdt = DelibMdt or {}

local Handover = {}
DelibMdt.Handover = Handover

function Handover.TypeForPrint(recordType)
    if recordType == 'Citation' then
        return 'Citation'
    end
    if recordType == 'Warning' then
        return 'Warning'
    end
    if recordType == 'Incident report' then
        return 'Report'
    end
    return nil
end

function Handover.WheelLabel(kind)
    if not kind or kind == '' then
        return nil
    end
    return 'Hand ' .. kind
end

function Handover.Names(subject)
    local names = {}
    if type(subject) ~= 'string' or subject:match('^%s*$') then
        return names
    end
    local text = subject:gsub('\r', '\n'):gsub(' and ', ','):gsub(' AND ', ','):gsub(' And ', ',')
    for part in (text .. ','):gmatch('(.-)[,;/&\n]') do
        local name = part:match('^%s*(.-)%s*$')
        if name ~= '' then
            local dup = false
            for i = 1, #names do
                if names[i]:lower() == name:lower() then
                    dup = true
                    break
                end
            end
            if not dup then
                names[#names + 1] = name
            end
        end
    end
    return names
end

function Handover.Register(pending, item, now)
    pending = pending or {}
    now = now or os.time()
    local lifetime = (Config and Config.HandoverLifetimeSec) or 600
    local nextPending = {}
    for i = 1, #pending do
        local existing = pending[i]
        local sameHandle = item.handle and item.handle ~= 0 and existing.handle == item.handle
        local sameName = (not item.handle or item.handle == 0) and item.name and item.name ~= '' and existing.name and existing.name:lower() == item.name:lower()
        if not sameHandle and not sameName and (existing.expires or 0) > now then
            nextPending[#nextPending + 1] = existing
        end
    end
    nextPending[#nextPending + 1] = {
        handle = item.handle or 0,
        name = item.name or '',
        type = item.type,
        number = item.number,
        expires = now + lifetime,
    }
    return nextPending
end

function Handover.Find(pending, handle, name, now)
    now = now or os.time()
    pending = pending or {}
    for i = #pending, 1, -1 do
        local item = pending[i]
        if (item.expires or 0) > now then
            if handle and handle ~= 0 and item.handle == handle then
                return item, i
            end
        end
    end
    if name and name ~= '' then
        for i = #pending, 1, -1 do
            local item = pending[i]
            if (item.expires or 0) > now and (not item.handle or item.handle == 0) and item.name and item.name:lower() == name:lower() then
                return item, i
            end
        end
    end
    return nil, nil
end
