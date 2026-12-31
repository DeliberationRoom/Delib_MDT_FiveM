DelibMdt = DelibMdt or {}

local Cases = {}
DelibMdt.Cases = Cases

local Records = DelibMdt.Records

function Cases.List(store)
    local grouped = {}
    local order = {}
    for i = 1, #(store.records or {}) do
        local record = store.records[i]
        local caseNumber = record.caseNumber
        if caseNumber and caseNumber ~= '' then
            if not grouped[caseNumber] then
                grouped[caseNumber] = {
                    caseNumber = caseNumber,
                    records = {},
                    evidence = {},
                }
                order[#order + 1] = caseNumber
            end
            grouped[caseNumber].records[#grouped[caseNumber].records + 1] = record
            for e = 1, #(record.evidence or {}) do
                grouped[caseNumber].evidence[#grouped[caseNumber].evidence + 1] = record.evidence[e]
            end
        end
    end
    local out = {}
    for i = #order, 1, -1 do
        out[#out + 1] = grouped[order[i]]
    end
    return out
end

function Cases.Get(store, caseNumber)
    if not caseNumber or caseNumber == '' then
        return nil
    end
    local wanted = caseNumber:lower()
    local found = {
        caseNumber = caseNumber,
        records = {},
        evidence = {},
    }
    for i = 1, #(store.records or {}) do
        local record = store.records[i]
        if record.caseNumber and record.caseNumber:lower() == wanted and not record.voided then
            found.records[#found.records + 1] = record
            for e = 1, #(record.evidence or {}) do
                found.evidence[#found.evidence + 1] = record.evidence[e]
            end
        end
    end
    if #found.records == 0 then
        return nil
    end
    return found
end

function Cases.Primary(store, caseNumber)
    local caseData = Cases.Get(store, caseNumber)
    if not caseData then
        return nil
    end
    for i = 1, #caseData.records do
        if caseData.records[i].recordType == 'Incident report' then
            return caseData.records[i]
        end
    end
    return caseData.records[1]
end

function Cases.Link(store, recordId, caseNumber)
    local record = Records.Find(store, recordId)
    if not record then
        return nil, 'not_found'
    end
    if not caseNumber or caseNumber == '' then
        return nil, 'invalid_case'
    end
    record.caseNumber = caseNumber
    return record
end

function Cases.AddEvidence(store, recordId, item, handler, action, now)
    local record = Records.Find(store, recordId)
    if not record then
        return nil, 'not_found'
    end
    if type(item) ~= 'table' or not item.description or item.description == '' then
        return nil, 'invalid_evidence'
    end
    record.evidence = record.evidence or {}
    local evidence = {
        id = item.id or ('EV-' .. Records.NewId():sub(1, 8):upper()),
        description = item.description,
        quantity = math.max(1, tonumber(item.quantity) or 1),
        recoveryLocation = item.recoveryLocation or item.location or '',
        custody = {},
    }
    evidence.custody[1] = {
        time = Records.Stamp(now),
        handler = handler or (record.officer and record.officer.name) or 'Officer',
        action = action or 'Logged',
    }
    record.evidence[#record.evidence + 1] = evidence
    return evidence
end

function Cases.AppendCustody(store, recordId, evidenceId, handler, action, now)
    local record = Records.Find(store, recordId)
    if not record then
        return nil, 'not_found'
    end
    for i = 1, #(record.evidence or {}) do
        local item = record.evidence[i]
        if item.id == evidenceId then
            item.custody = item.custody or {}
            item.custody[#item.custody + 1] = {
                time = Records.Stamp(now),
                handler = handler or '',
                action = action or '',
            }
            return item
        end
    end
    return nil, 'evidence_not_found'
end

function Cases.AttachToCase(store, caseNumber, evidenceId, description, location, handler, action, now)
    local record = Cases.Primary(store, caseNumber)
    if not record then
        return nil, 'case_not_found'
    end
    record.evidence = record.evidence or {}
    local item
    for i = 1, #record.evidence do
        if record.evidence[i].id == evidenceId then
            item = record.evidence[i]
            break
        end
    end
    if not item then
        item = {
            id = evidenceId,
            description = description,
            quantity = 1,
            recoveryLocation = location or '',
            custody = {},
        }
        record.evidence[#record.evidence + 1] = item
    else
        item.description = description or item.description
        item.recoveryLocation = location or item.recoveryLocation
    end
    item.custody = item.custody or {}
    item.custody[#item.custody + 1] = {
        time = Records.Stamp(now),
        handler = handler or '',
        action = action or '',
    }
    return item
end

function Cases.AddFinding(store, caseNumber, heading, text, now)
    local record = Cases.Primary(store, caseNumber)
    if not record then
        return nil, 'case_not_found'
    end
    local entry = '[FINDING ' .. DelibTime.date('%Y-%m-%d %H:%M', now or DelibTime.now()) .. '] ' .. tostring(heading or '') .. '\n' .. tostring(text or '')
    local narrative = record.narrative or ''
    if narrative ~= '' then
        narrative = narrative .. '\n\n' .. entry
    else
        narrative = entry
    end
    if #narrative > 10000 then
        narrative = narrative:sub(1, 10000)
    end
    record.narrative = narrative
    return record
end

function Cases.Disposition(store, caseNumber)
    local best, bestAt = '', ''
    for i = 1, #(store.records or {}) do
        local record = store.records[i]
        if not record.voided and record.caseNumber and record.caseNumber:lower() == tostring(caseNumber or ''):lower() and record.courtOutcome and record.courtOutcome ~= '' then
            local at = record.courtReviewedAt or ''
            if best == '' or at >= bestAt then
                best = record.courtOutcome
                bestAt = at
            end
        end
    end
    if best == '' then
        return ''
    end
    return best .. '|' .. bestAt
end
