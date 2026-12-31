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
    now = now or DelibTime.now()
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

function Handover.IsPaperwork(recordType)
    return recordType == 'Citation' or recordType == 'Warning' or recordType == 'Incident report'
end

function Handover.OfficerMatches(record, officer)
    if type(record) ~= 'table' then
        return false
    end
    if not officer then
        return true
    end
    local recOfficer = record.officer or {}
    if officer.badge and recOfficer.badge and tostring(recOfficer.badge) == tostring(officer.badge) then
        return true
    end
    if officer.name and recOfficer.name and recOfficer.name:lower() == tostring(officer.name):lower() then
        return true
    end
    return officer.badge == nil and officer.name == nil
end

local function partyName(party)
    if type(party) == 'table' then
        return party.name
    end
    if type(party) == 'string' then
        return party
    end
    return nil
end

function Handover.RecordNames(record)
    local names = {}
    local function add(value)
        if type(value) ~= 'string' or value:match('^%s*$') then
            return
        end
        local split = Handover.Names(value)
        if #split == 0 then
            split = { value }
        end
        for i = 1, #split do
            local name = split[i]
            local dup = false
            for j = 1, #names do
                if names[j]:lower() == name:lower() then
                    dup = true
                    break
                end
            end
            if not dup then
                names[#names + 1] = name
            end
        end
    end
    if type(record) ~= 'table' then
        return names
    end
    add(record.subject)
    add(partyName(record.suspect))
    add(partyName(record.victim))
    add(partyName(record.complainant))
    return names
end

function Handover.NormalizeName(name)
    local text = tostring(name or ''):lower():gsub('[%c]', ' '):gsub('[,;/&]+', ' ')
    text = text:gsub('[%s]+', ' '):match('^%s*(.-)%s*$') or ''
    return text
end

function Handover.NameTokens(name)
    local tokens = {}
    for token in Handover.NormalizeName(name):gmatch('%S+') do
        tokens[#tokens + 1] = token
    end
    table.sort(tokens)
    return tokens
end

function Handover.NamesMatch(left, right)
    local a = Handover.NormalizeName(left)
    local b = Handover.NormalizeName(right)
    if a == '' or b == '' then
        return false
    end
    if a == b then
        return true
    end
    local leftTokens = Handover.NameTokens(left)
    local rightTokens = Handover.NameTokens(right)
    if #leftTokens == 0 or #leftTokens ~= #rightTokens then
        return false
    end
    for i = 1, #leftTokens do
        if leftTokens[i] ~= rightTokens[i] then
            return false
        end
    end
    return true
end

local function recipientParts(recipient)
    if type(recipient) == 'table' then
        return recipient.name or '', recipient.id or recipient.subjectId or recipient.personId or '', tonumber(recipient.handle or recipient.ped) or 0
    end
    return recipient or '', '', 0
end

local function recipientMatch(record, recipient)
    local recipientName, recipientId, recipientHandle = recipientParts(recipient)
    if recipientId ~= '' then
        local recordIds = { record.subjectId, record.pedId, record.personId }
        if type(record.suspect) == 'table' then
            recordIds[#recordIds + 1] = record.suspect.id
        end
        for i = 1, #recordIds do
            if recordIds[i] and tostring(recordIds[i]) ~= '' and tostring(recordIds[i]) == tostring(recipientId) then
                return true
            end
        end
    end
    if recipientHandle ~= 0 and tonumber(record.subjectHandle or record.pedHandle) == recipientHandle then
        return true
    end
    if recipientName == '' then
        return recipientId == '' and recipientHandle == 0
    end
    local names = Handover.RecordNames(record)
    for i = 1, #names do
        if Handover.NamesMatch(names[i], recipientName) then
            return true
        end
    end
    return false
end

local function officerRecord(record, officer)
    if type(record) ~= 'table' or record.voided or record.handedOver then
        return false
    end
    if not Handover.IsPaperwork(record.recordType) then
        return false
    end
    return Handover.OfficerMatches(record, officer)
end

function Handover.IsReady(record, officer, recipient)
    if not officerRecord(record, officer) or not record.printed then
        return false
    end
    return recipientMatch(record, recipient)
end

function Handover.IsUnprintedMatch(record, officer, recipient)
    if not officerRecord(record, officer) or record.printed then
        return false
    end
    return recipientMatch(record, recipient)
end

function Handover.ListReady(store, officer, recipient)
    store = store or {}
    local out = {}
    local records = store.records or {}
    for i = #records, 1, -1 do
        local record = records[i]
        if Handover.IsReady(record, officer, recipient) then
            out[#out + 1] = record
        end
    end
    return out
end

function Handover.HasUnprinted(store, officer, recipient)
    store = store or {}
    local records = store.records or {}
    for i = 1, #records do
        if Handover.IsUnprintedMatch(records[i], officer, recipient) then
            return true
        end
    end
    return false
end

function Handover.EmptyMessage(store, officer, recipient)
    local name = recipientParts(recipient)
    if name == '' then
        name = 'this person'
    end
    if Handover.HasUnprinted(store, officer, recipient) then
        return 'No printed paperwork for ' .. name .. '. Print it first.'
    end
    return 'No printed paperwork for ' .. name .. '.'
end

function Handover.LatestReady(store, officer, _draft, recipientName)
    local list = Handover.ListReady(store, officer, recipientName)
    if list[1] then
        return list[1], 'printed'
    end
    return nil, nil
end

function Handover.MarkHandedOver(record, recipient, now)
    if type(record) ~= 'table' then
        return nil
    end
    recipient = recipient or {}
    record.handedOver = true
    record.handedAt = DelibTime.date('%Y-%m-%d %H:%M:%S', now or DelibTime.now())
    record.handedTo = {
        name = recipient.name or record.subject or '',
        handle = recipient.handle or recipient.ped or 0,
    }
    return record
end

function Handover.Find(pending, handle, name, now)
    now = now or DelibTime.now()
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
