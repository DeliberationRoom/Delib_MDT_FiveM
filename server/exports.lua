local Store = DelibMdt.Store
local StoreLogic = DelibMdt.StoreLogic
local Records = DelibMdt.Records
local Cases = DelibMdt.Cases
local Court = DelibMdt.Court

local function envelope(ok, reason, data)
    return { ok = ok, reason = reason, data = data }
end

exports('LogTow', function(plate, model, color, x, y, z, sourceName)
    local location = ''
    if x and y then
        location = DelibMdt.Postals.Describe(x, y, '')
    end
    local entry = StoreLogic.LogTow(Store.Data(), {
        plate = plate,
        model = model,
        color = color,
        location = location,
        source = sourceName or 'export',
    })
    Store.MarkDirty()
    return envelope(true, nil, entry)
end)

exports('CreateCase', function(summary, location, narrative)
    local store = Store.Data()
    local record = Records.Save(store, {
        recordType = 'Incident report',
        summary = summary or '',
        location = location or '',
        narrative = narrative or '',
        subject = '',
        vehicle = '',
    }, Config.DefaultOfficer)
    Store.MarkDirty()
    return record and record.caseNumber or ''
end)

exports('AttachEvidence', function(caseNumber, evidenceId, description, location, handler, action)
    local item = Cases.AttachToCase(Store.Data(), caseNumber, evidenceId, description, location, handler, action)
    if not item then
        return false
    end
    Store.MarkDirty()
    return true
end)

exports('AddFinding', function(caseNumber, heading, text)
    local record = Cases.AddFinding(Store.Data(), caseNumber, heading, text)
    if not record then
        return false
    end
    Store.MarkDirty()
    return true
end)

exports('GetCaseDisposition', function(caseNumber)
    return Cases.Disposition(Store.Data(), caseNumber)
end)

exports('CaseExists', function(caseNumber)
    return Cases.Get(Store.Data(), caseNumber) ~= nil
end)

exports('GetPendingHandover', function(name)
    local item = DelibMdt.Handover.Find(Store.Pending(), 0, name)
    return item and item.type or nil
end)

exports('MarkHandoverDelivered', function(name)
    local pending = Store.Pending()
    local item, index = DelibMdt.Handover.Find(pending, 0, name)
    if not item then
        return false
    end
    table.remove(pending, index)
    Store.SetPending(pending)
    return true
end)

-- Court helper kept available for tests/tools
exports('ReviewCourt', function(recordId, roll)
    local record = Records.Find(Store.Data(), recordId)
    if not record then
        return false
    end
    local ok = Court.Review(record, roll or math.random(0, 99))
    Store.MarkDirty()
    return ok
end)
