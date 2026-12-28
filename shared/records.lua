DelibMdt = DelibMdt or {}

local Records = {}
DelibMdt.Records = Records

local Constants = DelibMdt.Constants
local Charges = DelibMdt.Charges

function Records.Stamp(now)
    now = now or os.time()
    return os.date('%Y-%m-%d %H:%M:%S', now)
end

function Records.Year(now)
    now = now or os.time()
    return tonumber(os.date('%Y', now))
end

function Records.NewId()
    local chars = '0123456789abcdef'
    local out = {}
    for i = 1, 32 do
        local idx = math.random(1, 16)
        out[i] = chars:sub(idx, idx)
    end
    return table.concat(out)
end

function Records.NewCase(now)
    now = now or os.time()
    return 'INC-' .. os.date('%Y%m%d', now) .. '-' .. Records.NewId():sub(1, 8):upper()
end

function Records.NextIncidentNumber(store, year)
    store.sequences = store.sequences or {}
    store.sequences.incident = store.sequences.incident or {}
    year = tostring(year or Records.Year())
    local current = tonumber(store.sequences.incident[year]) or 0
    current = current + 1
    store.sequences.incident[year] = current
    return string.format('LSPD%s%04d', year, current)
end

function Records.NextPrefixedNumber(store, recordType, now)
    store.sequences = store.sequences or {}
    local prefix = 'RPT'
    local key = 'report'
    if recordType == Constants.RecordTypes.Citation then
        prefix, key = 'CIT', 'citation'
    elseif recordType == Constants.RecordTypes.Warning then
        prefix, key = 'WRN', 'warning'
    elseif recordType == Constants.RecordTypes.Arrest then
        prefix, key = 'ARR', 'arrest'
    end
    local current = tonumber(store.sequences[key]) or 0
    current = current + 1
    store.sequences[key] = current
    now = now or os.time()
    return string.format('%s-%s-%04d', prefix, os.date('%Y%m%d', now), current)
end

function Records.CopyOfficer(officer)
    officer = officer or {}
    return {
        name = officer.name or 'Jack Villa',
        badge = officer.badge or '923',
        department = officer.department or 'LSPD',
        unit = officer.unit or '923',
    }
end

function Records.Prepare(store, record, officer, now)
    now = now or os.time()
    record.id = record.id or Records.NewId()
    record.createdAt = record.createdAt or Records.Stamp(now)
    record.caseNumber = (record.caseNumber and record.caseNumber ~= '') and record.caseNumber or Records.NewCase(now)
    record.officer = record.officer or Records.CopyOfficer(officer)
    record.evidence = record.evidence or {}
    record.charges = record.charges or {}
    record.voided = record.voided == true
    record.fine = tonumber(record.fine) or Charges.Total(record.charges)
    if record.recordType ~= Constants.RecordTypes.Incident and (not record.recordNumber or record.recordNumber == '') then
        record.recordNumber = Records.NextPrefixedNumber(store, record.recordType, now)
    end
    if record.recordType == Constants.RecordTypes.Incident and (not record.recordNumber or record.recordNumber == '') then
        record.recordNumber = Records.NextIncidentNumber(store, Records.Year(now))
        record.reportNumberVersion = 1
    end
    if (not record.summary or record.summary == '') and #record.charges > 0 then
        record.summary = Charges.Summary(record.charges)
    end
    return record
end

function Records.Find(store, id)
    for i = 1, #(store.records or {}) do
        if store.records[i].id == id then
            return store.records[i], i
        end
    end
    return nil, nil
end

function Records.Save(store, record, officer, now)
    if not Constants.IsRecordType(record.recordType) then
        return nil, 'invalid_type'
    end
    store.records = store.records or {}
    if record.id and Records.Find(store, record.id) then
        return Records.Update(store, record, now)
    end
    Records.Prepare(store, record, officer, now)
    store.records[#store.records + 1] = record
    Records.NoteContact(store, record, now)
    return record
end

function Records.Update(store, record, now)
    local existing, index = Records.Find(store, record.id)
    if not existing then
        return nil, 'not_found'
    end
    record.recordNumber = existing.recordNumber
    record.reportNumberVersion = existing.reportNumberVersion
    record.createdAt = existing.createdAt
    record.officer = record.officer or existing.officer
    record.courtOutcome = record.courtOutcome or existing.courtOutcome
    record.courtReviewedAt = record.courtReviewedAt or existing.courtReviewedAt
    record.editedAt = Records.Stamp(now)
    store.records[index] = record
    return record
end

function Records.SetVoid(store, id, voided)
    local record = Records.Find(store, id)
    if not record then
        return nil, 'not_found'
    end
    record.voided = voided == true
    return record
end

function Records.Filter(store, filters)
    filters = filters or {}
    local out = {}
    for i = #(store.records or {}), 1, -1 do
        local record = store.records[i]
        local ok = true
        if filters.type and filters.type ~= '' and record.recordType ~= filters.type then
            ok = false
        end
        if ok and filters.query and filters.query ~= '' then
            local q = filters.query:lower()
            local blob = table.concat({
                record.recordNumber or '',
                record.caseNumber or '',
                record.subject or '',
                record.vehicle or '',
                record.summary or '',
                record.narrative or '',
                record.location or '',
            }, ' '):lower()
            if not blob:find(q, 1, true) then
                ok = false
            end
        end
        if ok then
            out[#out + 1] = record
        end
    end
    return out
end

function Records.PersonKey(name)
    return tostring(name or ''):upper():gsub('^%s+', ''):gsub('%s+$', '')
end

function Records.NoteContact(store, record, now)
    local key = Records.PersonKey(record.subject)
    if key == '' then
        return
    end
    store.people = store.people or {}
    local person = store.people[key]
    if not person then
        person = { name = record.subject, contacts = {}, citations = 0, warnings = 0, arrests = 0, reports = 0, stops = 0 }
        store.people[key] = person
    end
    person.contacts = person.contacts or {}
    person.contacts[#person.contacts + 1] = {
        time = record.createdAt or Records.Stamp(now),
        type = record.recordType,
        number = record.recordNumber,
        summary = record.summary or '',
        caseNumber = record.caseNumber,
    }
    if record.recordType == Constants.RecordTypes.Citation then
        person.citations = (person.citations or 0) + 1
        person.stops = (person.stops or 0) + 1
    elseif record.recordType == Constants.RecordTypes.Warning then
        person.warnings = (person.warnings or 0) + 1
        person.stops = (person.stops or 0) + 1
    elseif record.recordType == Constants.RecordTypes.Arrest then
        person.arrests = (person.arrests or 0) + 1
    elseif record.recordType == Constants.RecordTypes.Incident then
        person.reports = (person.reports or 0) + 1
    end
end

function Records.RepeatOffender(store, name)
    local key = Records.PersonKey(name)
    local person = store.people and store.people[key]
    local contacts = person and person.contacts or {}
    return {
        name = name,
        count = #contacts,
        repeatOffender = #contacts >= 2,
        history = contacts,
        citations = person and person.citations or 0,
        warnings = person and person.warnings or 0,
        arrests = person and person.arrests or 0,
        reports = person and person.reports or 0,
        stops = person and person.stops or 0,
    }
end

function Records.Receipt(store, record, now)
    store.sequences = store.sequences or {}
    local n = (tonumber(store.sequences.receipt) or 0) + 1
    store.sequences.receipt = n
    return {
        number = string.format('RCP-%06d', n),
        printedAt = Records.Stamp(now),
        recordNumber = record.recordNumber,
        recordType = record.recordType,
        subject = record.subject,
        vehicle = record.vehicle,
        location = record.location,
        summary = record.summary,
        fine = record.fine,
        narrative = record.narrative,
        officer = record.officer,
        voided = record.voided == true,
    }
end
