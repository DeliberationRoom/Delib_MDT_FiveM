DelibMdt = DelibMdt or {}

local Records = {}
DelibMdt.Records = Records

local Constants = DelibMdt.Constants
local Charges = DelibMdt.Charges

function Records.Stamp(now)
    now = now or DelibTime.now()
    return DelibTime.date('%Y-%m-%d %H:%M:%S', now)
end

function Records.Year(now)
    now = now or DelibTime.now()
    return tonumber(DelibTime.date('%Y', now))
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
    now = now or DelibTime.now()
    return 'INC-' .. DelibTime.date('%Y%m%d', now) .. '-' .. Records.NewId():sub(1, 8):upper()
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
    now = now or DelibTime.now()
    return string.format('%s-%s-%04d', prefix, DelibTime.date('%Y%m%d', now), current)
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

function Records.EmptyParty()
    return { name = '', dob = '', id = '', notes = '' }
end

function Records.NormalizeParty(party)
    if type(party) == 'string' then
        return { name = party, dob = '', id = '', notes = '' }
    end
    if type(party) ~= 'table' then
        return Records.EmptyParty()
    end
    return {
        name = tostring(party.name or ''),
        dob = tostring(party.dob or ''),
        id = tostring(party.id or party.idNumber or ''),
        notes = tostring(party.notes or party.contact or ''),
    }
end

function Records.NormalizeIdList(list)
    local out, seen = {}, {}
    if type(list) ~= 'table' then
        return out
    end
    for i = 1, #list do
        local id = tostring(list[i] or '')
        if id ~= '' and not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return out
end

function Records.IsIncident(record)
    return type(record) == 'table' and record.recordType == Constants.RecordTypes.Incident
end

function Records.IsArrest(record)
    return type(record) == 'table' and record.recordType == Constants.RecordTypes.Arrest
end

function Records.Normalize(record)
    record = record or {}
    record.evidence = record.evidence or {}
    record.charges = record.charges or {}
    record.voided = record.voided == true
    record.printed = record.printed == true
    record.handedOver = record.handedOver == true
    if Records.IsIncident(record) then
        record.suspect = Records.NormalizeParty(record.suspect or record.subject)
        record.victim = Records.NormalizeParty(record.victim)
        record.complainant = Records.NormalizeParty(record.complainant)
        record.attachedArrestIds = Records.NormalizeIdList(record.attachedArrestIds)
        if (not record.subject or record.subject == '') and record.suspect.name ~= '' then
            record.subject = record.suspect.name
        end
        record.linkedIncidentId = nil
    elseif Records.IsArrest(record) then
        local linked = record.linkedIncidentId
        if linked == nil or linked == '' then
            record.linkedIncidentId = nil
        else
            record.linkedIncidentId = tostring(linked)
        end
        record.attachedArrestIds = nil
        record.suspect = nil
        record.victim = nil
        record.complainant = nil
    else
        record.attachedArrestIds = nil
        record.linkedIncidentId = nil
    end
    return record
end

function Records.Prepare(store, record, officer, now)
    now = now or DelibTime.now()
    Records.Normalize(record)
    record.id = record.id or Records.NewId()
    record.createdAt = record.createdAt or Records.Stamp(now)
    record.caseNumber = (record.caseNumber and record.caseNumber ~= '') and record.caseNumber or Records.NewCase(now)
    record.officer = record.officer or Records.CopyOfficer(officer)
    if type(record.charges) == 'table' and #record.charges > 0 then
        record.fine = Charges.Total(record.charges)
    else
        record.fine = tonumber(record.fine) or 0
    end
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
    Records.SyncLinks(store, record)
    Records.NoteRecordContacts(store, record, now)
    return record
end

function Records.Update(store, record, now)
    local existing, index = Records.Find(store, record.id)
    if not existing then
        return nil, 'not_found'
    end
    local hadAttached = record.attachedArrestIds ~= nil
    local linkedProvided = record.linkedIncidentId ~= nil
    Records.Normalize(record)
    record.recordNumber = existing.recordNumber
    record.reportNumberVersion = existing.reportNumberVersion
    record.createdAt = existing.createdAt
    record.officer = record.officer or existing.officer
    record.courtOutcome = record.courtOutcome or existing.courtOutcome
    record.courtReviewedAt = record.courtReviewedAt or existing.courtReviewedAt
    record.printed = record.printed or existing.printed
    record.printedAt = record.printedAt or existing.printedAt
    record.handedOver = record.handedOver or existing.handedOver
    record.handedAt = record.handedAt or existing.handedAt
    record.handedTo = record.handedTo or existing.handedTo
    record.evidence = record.evidence or existing.evidence or {}
    if not hadAttached and Records.IsIncident(existing) then
        record.attachedArrestIds = Records.NormalizeIdList(existing.attachedArrestIds)
    end
    if not linkedProvided and Records.IsArrest(existing) then
        record.linkedIncidentId = existing.linkedIncidentId
    end
    if type(record.charges) == 'table' and #record.charges > 0 then
        record.fine = Charges.Total(record.charges)
    else
        record.fine = tonumber(record.fine) or 0
    end
    record.editedAt = Records.Stamp(now)
    store.records[index] = record
    Records.SyncLinks(store, record)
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

local SUPERVISOR_RANKS = {
    supervisor = true,
    admin = true,
    administrator = true,
    chief = true,
    sheriff = true,
    captain = true,
    lieutenant = true,
    commander = true,
    commissioner = true,
}

local function truthyFlag(value)
    return value == true or value == 1 or value == 'true' or value == '1'
end

function Records.IsAuthor(record, officer)
    if type(record) ~= 'table' or type(officer) ~= 'table' then
        return false
    end
    local recOfficer = record.officer or {}
    if officer.badge and recOfficer.badge and tostring(officer.badge) ~= '' and tostring(recOfficer.badge) == tostring(officer.badge) then
        return true
    end
    if officer.name and recOfficer.name and tostring(officer.name) ~= '' and recOfficer.name:lower() == tostring(officer.name):lower() then
        return true
    end
    return false
end

function Records.IsSupervisor(officer)
    if type(officer) ~= 'table' then
        return false
    end
    if truthyFlag(officer.supervisor) or truthyFlag(officer.admin) or truthyFlag(officer.isAdmin) or truthyFlag(officer.isSupervisor) then
        return true
    end
    local rank = officer.rank or officer.gradeName or officer.role or officer.title
    if type(rank) == 'string' and SUPERVISOR_RANKS[rank:lower()] then
        return true
    end
    local perms = officer.permissions or officer.perms
    if type(perms) == 'table' then
        if truthyFlag(perms.admin) or truthyFlag(perms.supervisor) or truthyFlag(perms.deleteRecords) then
            return true
        end
    end
    return false
end

function Records.CanDelete(record, officer)
    if type(record) ~= 'table' then
        return false, 'not_found'
    end
    if Records.IsAuthor(record, officer) or Records.IsSupervisor(officer) then
        return true
    end
    return false, 'forbidden'
end

function Records.Delete(store, id, officer)
    local record, index = Records.Find(store, id)
    if not record then
        return nil, 'not_found'
    end
    local allowed, reason = Records.CanDelete(record, officer)
    if not allowed then
        return nil, reason or 'forbidden'
    end
    table.remove(store.records, index)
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
                record.suspect and record.suspect.name or '',
                record.victim and record.victim.name or '',
                record.complainant and record.complainant.name or '',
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

function Records.NoteRecordContacts(store, record, now)
    if Records.IsIncident(record) then
        local seen = {}
        local parties = {
            record.suspect and record.suspect.name or record.subject,
            record.victim and record.victim.name or '',
            record.complainant and record.complainant.name or '',
        }
        for i = 1, #parties do
            local name = parties[i]
            local key = Records.PersonKey(name)
            if key ~= '' and not seen[key] then
                seen[key] = true
                local copy = {}
                for k, v in pairs(record) do
                    copy[k] = v
                end
                copy.subject = name
                Records.NoteContact(store, copy, now)
            end
        end
        return
    end
    Records.NoteContact(store, record, now)
end

function Records.HasId(list, id)
    for i = 1, #(list or {}) do
        if list[i] == id then
            return true
        end
    end
    return false
end

function Records.AttachArrest(store, incidentId, arrestId)
    local incident = Records.Find(store, incidentId)
    local arrest = Records.Find(store, arrestId)
    if not incident then
        return nil, 'incident_not_found'
    end
    if not arrest then
        return nil, 'arrest_not_found'
    end
    if not Records.IsIncident(incident) then
        return nil, 'not_incident'
    end
    if not Records.IsArrest(arrest) then
        return nil, 'not_arrest'
    end
    if arrest.linkedIncidentId and arrest.linkedIncidentId ~= '' and arrest.linkedIncidentId ~= incident.id then
        Records.DetachArrest(store, arrest.linkedIncidentId, arrest.id)
    end
    incident.attachedArrestIds = Records.NormalizeIdList(incident.attachedArrestIds)
    if not Records.HasId(incident.attachedArrestIds, arrest.id) then
        incident.attachedArrestIds[#incident.attachedArrestIds + 1] = arrest.id
    end
    arrest.linkedIncidentId = incident.id
    if (not arrest.caseNumber or arrest.caseNumber == '') and incident.caseNumber then
        arrest.caseNumber = incident.caseNumber
    end
    return incident, arrest
end

function Records.DetachArrest(store, incidentId, arrestId)
    local incident = incidentId and Records.Find(store, incidentId) or nil
    local arrest = arrestId and Records.Find(store, arrestId) or nil
    if incident and Records.IsIncident(incident) then
        local nextIds = {}
        for i = 1, #(incident.attachedArrestIds or {}) do
            if incident.attachedArrestIds[i] ~= arrestId then
                nextIds[#nextIds + 1] = incident.attachedArrestIds[i]
            end
        end
        incident.attachedArrestIds = nextIds
    end
    if arrest and Records.IsArrest(arrest) then
        if not incidentId or arrest.linkedIncidentId == incidentId or not incident then
            arrest.linkedIncidentId = nil
        end
    end
    if not incident and not arrest then
        return nil, 'not_found'
    end
    return incident, arrest
end

function Records.LinkArrestToIncident(store, arrestId, incidentId)
    if not incidentId or incidentId == '' then
        local arrest = Records.Find(store, arrestId)
        if not arrest then
            return nil, 'arrest_not_found'
        end
        if arrest.linkedIncidentId then
            return Records.DetachArrest(store, arrest.linkedIncidentId, arrestId)
        end
        arrest.linkedIncidentId = nil
        return arrest
    end
    return Records.AttachArrest(store, incidentId, arrestId)
end

function Records.SyncLinks(store, record)
    if Records.IsIncident(record) then
        local wanted = Records.NormalizeIdList(record.attachedArrestIds)
        for i = 1, #(store.records or {}) do
            local other = store.records[i]
            if Records.IsArrest(other) and other.linkedIncidentId == record.id and not Records.HasId(wanted, other.id) then
                other.linkedIncidentId = nil
            end
        end
        local valid = {}
        for i = 1, #wanted do
            local arrest = Records.Find(store, wanted[i])
            if arrest and Records.IsArrest(arrest) then
                Records.AttachArrest(store, record.id, arrest.id)
                valid[#valid + 1] = arrest.id
            end
        end
        record.attachedArrestIds = valid
        return record
    end
    if Records.IsArrest(record) then
        for i = 1, #(store.records or {}) do
            local other = store.records[i]
            if Records.IsIncident(other) and Records.HasId(other.attachedArrestIds, record.id) and other.id ~= record.linkedIncidentId then
                Records.DetachArrest(store, other.id, record.id)
            end
        end
        if record.linkedIncidentId then
            local incident = Records.Find(store, record.linkedIncidentId)
            if incident and Records.IsIncident(incident) then
                Records.AttachArrest(store, incident.id, record.id)
            else
                record.linkedIncidentId = nil
            end
        end
        return record
    end
    return record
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
