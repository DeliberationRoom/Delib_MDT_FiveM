DelibMdt = DelibMdt or {}

local Store = DelibMdt.Store
local StoreLogic = DelibMdt.StoreLogic
local Records = DelibMdt.Records
local Cases = DelibMdt.Cases
local Drafts = DelibMdt.Drafts
local Court = DelibMdt.Court
local Registry = DelibMdt.Registry
local Lookup = DelibMdt.Lookup
local Lpr = DelibMdt.Lpr
local Charges = DelibMdt.Charges
local Documents = DelibMdt.Documents
local IdCard = DelibMdt.IdCard
local Postals = DelibMdt.Postals
local Handover = DelibMdt.Handover
local Constants = DelibMdt.Constants
local Remember = DelibMdt.Remember
local RunPlate = DelibMdt.RunPlate
local Resources = DelibMdt.Resources
local Duty = DelibMdt.Duty
local Backup = DelibMdt.Backup

local sessions = {}

local function session(src)
    sessions[src] = sessions[src] or {
        duty = 'In Service',
        shift = {
            started = Records.Stamp(),
            calls = 0,
            stops = 0,
            reports = 0,
            citations = 0,
            warnings = 0,
            arrests = 0,
            fines = 0,
            plates = 0,
            hits = 0,
        },
        lprHistory = {},
        activeCall = nil,
        offeredCall = nil,
        callStarted = nil,
        newCall = false,
        lprHit = false,
    }
    return sessions[src]
end

local function snapshot(src)
    local store = Store.Data()
    local sess = session(src)
    local officer = Store.Officer(src)
    return {
        officer = officer,
        duty = sess.duty,
        shift = sess.shift,
        records = store.records,
        cases = Cases.List(store),
        hotlist = store.hotlist,
        safetyFlags = store.safetyFlags,
        draft = Drafts.Load(store, Store.PlayerKey(src)),
        towLog = StoreLogic.TowNewestFirst(store),
        people = Registry.PeopleList(store),
        vehicles = Registry.VehicleList(store),
        customCharges = store.customCharges,
        violations = Charges.Catalog('violation', store.customCharges.violations),
        arrests = Charges.Catalog('arrest', store.customCharges.arrests),
        phrases = Constants.Phrases,
        templates = Constants.Templates,
        safetyFlagNames = Constants.SafetyFlags,
        dutyStatuses = Constants.DutyStatuses,
        backupTypes = Constants.BackupTypes,
        recentSearches = store.recentSearches[Store.PlayerKey(src)] or {},
        lprHistory = Lpr.HistoryNonClean(sess.lprHistory),
        activeCall = sess.activeCall,
        offeredCall = sess.offeredCall,
        callStarted = sess.callStarted,
        newCall = sess.newCall,
        lprHit = sess.lprHit,
        callLog = store.callLog,
        lprAlerts = Config.LprAlerts,
        printSounds = Config.PrintSounds,
    }
end

local function push(src)
    TriggerClientEvent('delib_mdt:client:state', src, snapshot(src))
end

local function bumpShift(src, record)
    local sess = session(src)
    if record.recordType == Constants.RecordTypes.Citation then
        sess.shift.citations = sess.shift.citations + 1
        sess.shift.stops = sess.shift.stops + 1
        sess.shift.fines = sess.shift.fines + (tonumber(record.fine) or 0)
    elseif record.recordType == Constants.RecordTypes.Warning then
        sess.shift.warnings = sess.shift.warnings + 1
        sess.shift.stops = sess.shift.stops + 1
    elseif record.recordType == Constants.RecordTypes.Arrest then
        sess.shift.arrests = sess.shift.arrests + 1
        sess.shift.fines = sess.shift.fines + (tonumber(record.fine) or 0)
    elseif record.recordType == Constants.RecordTypes.Incident then
        sess.shift.reports = sess.shift.reports + 1
    end
end

AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then
        return
    end
    Store.Load()
    print('[DELIB_MDT] loaded v' .. Constants.ResourceVersion)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then
        return
    end
    Store.SaveNow()
end)

AddEventHandler('playerDropped', function()
    sessions[source] = nil
end)

CreateThread(function()
    while true do
        Wait(500)
        Store.TickSave()
    end
end)

RegisterNetEvent('delib_mdt:server:ready', function()
    local src = source
    Store.Officer(src)
    push(src)
end)

local function coreOfficerOnDuty(src)
    local core = Resources.Core()
    if not core then
        return true, false
    end
    local onDuty = false
    local ok, result = pcall(function()
        return exports[core]:IsOfficerOnDuty(src)
    end)
    if ok then
        if type(result) == 'table' then
            onDuty = result.data == true or result.ok == true and result.data ~= false
        else
            onDuty = result == true
        end
    else
        local okOfficer, officer = pcall(function()
            return exports[core]:GetOfficerBySource(src)
        end)
        if okOfficer and type(officer) == 'table' then
            local snap = officer.data or officer
            onDuty = snap.onDuty == true
        end
    end
    return Remember.OfficerAllowed(true, onDuty), true
end

RegisterNetEvent('delib_mdt:server:rememberWorld', function(payload)
    local src = source
    local allowed = coreOfficerOnDuty(src)
    if not allowed then
        return
    end
    local store = Store.Data()
    Remember.Apply(store, payload or {}, os.time())
    Store.MarkDirty()
end)

RegisterNetEvent('delib_mdt:server:runPlate', function(plate, inVehicle)
    local src = source
    plate = RunPlate.Normalize(plate)
    if plate == '' then
        TriggerClientEvent('delib_mdt:client:toast', src, 'MDT', 'No plate to run.', 'warning')
        return
    end
    local store = Store.Data()
    local result = RunPlate.BuildResult(store, plate, Registry, StoreLogic)
    if not result then
        TriggerClientEvent('delib_mdt:client:toast', src, 'MDT', 'Plate lookup failed.', 'error')
        return
    end
    result = decorateSearchResult(store, result)
    result.plate = plate
    result.status = RunPlate.FormatStatus(result.vehicles[1] or result.vehicle, (result.vehicles[1] or {}).alerts or result.alerts)
    result.alerts = (result.vehicles[1] and result.vehicles[1].alerts) or result.alerts or {}
    local key = Store.PlayerKey(src)
    store.recentSearches[key] = Lookup.AddRecent(store.recentSearches[key], plate, Constants.RecentSearchCap)
    Store.MarkDirty()
    TriggerClientEvent('delib_mdt:client:runPlateResult', src, result, inVehicle and true or false)
    TriggerClientEvent('delib_mdt:client:searchResult', src, result)
    push(src)
end)

RegisterNetEvent('delib_mdt:server:handPaperwork', function(recipient)
    local src = source
    recipient = recipient or {}
    local store = Store.Data()
    local officer = Store.Officer(src)
    local draft = Drafts.Load(store, Store.PlayerKey(src))
    local record, sourceKind = Handover.LatestReady(store, officer, draft, recipient.name)
    if not record then
        TriggerClientEvent('delib_mdt:client:handPaperworkResult', src, {
            ok = false,
            message = 'Create or print a citation or warning in the MDT first.',
        })
        return
    end
    if sourceKind == 'draft' then
        if (not record.subject or record.subject == '') and recipient.name and recipient.name ~= '' then
            record.subject = recipient.name
        end
        local saved, err = Records.Save(store, record, officer)
        if not saved then
            TriggerClientEvent('delib_mdt:client:handPaperworkResult', src, {
                ok = false,
                message = err or 'Could not save the draft citation or warning.',
            })
            return
        end
        record = saved
        Drafts.Clear(store, Store.PlayerKey(src))
        bumpShift(src, record)
    end
    Handover.MarkHandedOver(record, recipient)
    local pending = Store.Pending()
    local item, index = Handover.Find(pending, recipient.handle or 0, recipient.name or record.subject)
    if item and index then
        table.remove(pending, index)
        Store.SetPending(pending)
    end
    Store.MarkDirty()
    local who = (recipient.name and recipient.name ~= '') and recipient.name or (record.subject or 'recipient')
    TriggerClientEvent('delib_mdt:client:handPaperworkResult', src, {
        ok = true,
        recordNumber = record.recordNumber,
        recordType = record.recordType,
        recipient = who,
        message = (record.recordType or 'Paperwork') .. ' ' .. (record.recordNumber or '') .. ' handed to ' .. who .. '.',
    })
    push(src)
end)

local function decorateSearchResult(store, result)
    for i = 1, #result.people do
        local person = result.people[i]
        person.safetyFlags = StoreLogic.GetSafetyFlags(store, person.name)
        person.repeatOffender = Records.RepeatOffender(store, person.name)
        person.vehicles = Registry.VehiclesForOwner(store, person.name)
    end
    for i = 1, #result.vehicles do
        local vehicle = result.vehicles[i]
        vehicle.hotlist = StoreLogic.OnHotlist(store, vehicle.plate)
        vehicle.alerts = Lpr.FilterAlerts(Lpr.Alerts(vehicle, { hotlist = vehicle.hotlist }))
        if vehicle.owner then
            vehicle.ownerRecord = Registry.GetPerson(store, vehicle.owner)
        end
    end
    return result
end

RegisterNetEvent('delib_mdt:server:search', function(query, mode, nearbyVehicles, lprPlate)
    local src = source
    local store = Store.Data()
    local key = Store.PlayerKey(src)
    query = query or ''
    mode = mode or 'all'
    if Lookup.AllowHistorySearch(query) then
        store.recentSearches[key] = Lookup.AddRecent(store.recentSearches[key], query, Constants.RecentSearchCap)
        Store.MarkDirty()
        local result = decorateSearchResult(store, Registry.Search(store, query, mode))
        TriggerClientEvent('delib_mdt:client:searchResult', src, result)
        push(src)
        return
    end
    -- Empty query: never search or auto-fill from historical registry plates.
    local nearby = Lookup.NearbyVehicles(nearbyVehicles)
    local suggestPlate = Lookup.AutoSuggest(nearby, lprPlate, Registry.VehicleList(store))
    local vehicles = {}
    for i = 1, #nearby do
        local live = nearby[i]
        local stored = Registry.GetVehicle(store, live.plate) or live
        stored.distance = live.distance
        stored.nearby = true
        vehicles[#vehicles + 1] = stored
    end
    local result = decorateSearchResult(store, {
        people = {},
        vehicles = vehicles,
        label = 'NEARBY ONLY',
        nearby = true,
        suggestPlate = suggestPlate or '',
    })
    TriggerClientEvent('delib_mdt:client:searchResult', src, result)
    push(src)
end)

RegisterNetEvent('delib_mdt:server:saveRecord', function(record)
    local src = source
    local store = Store.Data()
    local officer = Store.Officer(src)
    record = record or {}
    local saved, err = Records.Save(store, record, officer)
    if not saved then
        TriggerClientEvent('delib_mdt:client:toast', src, 'Records', err or 'save_failed', 'error')
        return
    end
    bumpShift(src, saved)
    Drafts.Clear(store, Store.PlayerKey(src))
    Store.MarkDirty()
    TriggerClientEvent('delib_mdt:client:recordSaved', src, saved)
    push(src)
end)

RegisterNetEvent('delib_mdt:server:voidRecord', function(id, voided)
    local src = source
    local saved = Records.SetVoid(Store.Data(), id, voided)
    if saved then
        Store.MarkDirty()
        push(src)
    end
end)

RegisterNetEvent('delib_mdt:server:printRecord', function(id)
    local src = source
    local store = Store.Data()
    local record = Records.Find(store, id)
    if not record then
        return
    end
    local receipt = Records.Receipt(store, record)
    record.printed = true
    record.printedAt = Records.Stamp()
    local kind = Handover.TypeForPrint(record.recordType)
    if kind then
        Store.SetPending(Handover.Register(Store.Pending(), {
            name = record.subject or '',
            type = kind,
            number = record.recordNumber,
        }))
    end
    Store.MarkDirty()
    TriggerClientEvent('delib_mdt:client:printed', src, receipt)
    push(src)
end)

RegisterNetEvent('delib_mdt:server:saveDraft', function(snapshotDraft)
    local src = source
    Drafts.Save(Store.Data(), Store.PlayerKey(src), snapshotDraft)
    Store.MarkDirty()
end)

RegisterNetEvent('delib_mdt:server:discardDraft', function()
    local src = source
    Drafts.Clear(Store.Data(), Store.PlayerKey(src))
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:toggleHotlist', function(plate)
    local src = source
    StoreLogic.ToggleHotlist(Store.Data(), plate)
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:toggleFlag', function(name, flag)
    local src = source
    StoreLogic.ToggleSafetyFlag(Store.Data(), name, flag)
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:addCharge', function(kind, name, fine, group)
    local src = source
    local store = Store.Data()
    local list = kind == 'arrest' and store.customCharges.arrests or store.customCharges.violations
    local updated = Charges.AddCustom(list, name, fine, kind == 'arrest' and 'Custom' or 'Traffic', group or 'Other')
    if kind == 'arrest' then
        store.customCharges.arrests = updated
    else
        store.customCharges.violations = updated
    end
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:linkCase', function(recordId, caseNumber)
    local src = source
    Cases.Link(Store.Data(), recordId, caseNumber)
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:attachArrest', function(incidentId, arrestId)
    local src = source
    local incident, err = Records.AttachArrest(Store.Data(), incidentId, arrestId)
    if not incident then
        TriggerClientEvent('delib_mdt:client:toast', src, 'Records', err or 'attach_failed', 'error')
        return
    end
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:detachArrest', function(incidentId, arrestId)
    local src = source
    local incident, err = Records.DetachArrest(Store.Data(), incidentId, arrestId)
    if not incident and err then
        TriggerClientEvent('delib_mdt:client:toast', src, 'Records', err or 'detach_failed', 'error')
        return
    end
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:linkArrestIncident', function(arrestId, incidentId)
    local src = source
    local linked, err = Records.LinkArrestToIncident(Store.Data(), arrestId, incidentId)
    if not linked then
        TriggerClientEvent('delib_mdt:client:toast', src, 'Records', err or 'link_failed', 'error')
        return
    end
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:addEvidence', function(recordId, item)
    local src = source
    local officer = Store.Officer(src)
    Cases.AddEvidence(Store.Data(), recordId, item, officer.name, 'Logged')
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:appendCustody', function(recordId, evidenceId, action)
    local src = source
    local officer = Store.Officer(src)
    Cases.AppendCustody(Store.Data(), recordId, evidenceId, officer.name, action or 'Transferred')
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:court', function(id)
    local src = source
    local record = Records.Find(Store.Data(), id)
    if not record then
        return
    end
    Court.Review(record, math.random(0, 99))
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:saveOfficer', function(profile)
    local src = source
    StoreLogic.SaveOfficer(Store.Data(), Store.PlayerKey(src), profile or {})
    Store.MarkDirty()
    push(src)
end)

RegisterNetEvent('delib_mdt:server:setDuty', function(status)
    local src = source
    session(src).duty = Duty.ToLabel(status)
    push(src)
end)

RegisterNetEvent('delib_mdt:server:setCall', function(call)
    local src = source
    local sess = session(src)
    sess.activeCall = call
    sess.callStarted = call and os.time() or nil
    sess.newCall = call ~= nil
    if call then
        sess.shift.calls = sess.shift.calls + 1
        sess.duty = Duty.ToLabel('enroute')
    end
    push(src)
end)

RegisterNetEvent('delib_mdt:server:endCall', function()
    local src = source
    local sess = session(src)
    local store = Store.Data()
    if sess.activeCall then
        store.callLog = store.callLog or {}
        store.callLog[#store.callLog + 1] = {
            name = sess.activeCall.type or sess.activeCall.title or 'Call',
            location = sess.activeCall.location or '',
            accepted = sess.callStarted,
            ended = Records.Stamp(),
        }
        Store.MarkDirty()
    end
    sess.activeCall = nil
    sess.callStarted = nil
    sess.newCall = false
    sess.duty = Duty.ToLabel('available')
    push(src)
end)

RegisterNetEvent('delib_mdt:server:acceptCall', function()
    local src = source
    local sess = session(src)
    if sess.offeredCall then
        sess.activeCall = sess.offeredCall
        sess.offeredCall = nil
        sess.callStarted = os.time()
        sess.newCall = true
        sess.shift.calls = sess.shift.calls + 1
        sess.duty = Duty.ToLabel('enroute')
        push(src)
    end
end)

RegisterNetEvent('delib_mdt:server:lprHit', function(hit)
    local src = source
    local sess = session(src)
    hit = hit or {}
    sess.shift.plates = sess.shift.plates + 1
    local alerts = hit.alerts or {}
    local history, first = Lpr.Record(sess.lprHistory, hit.plate, hit.vehicle, hit.camera, alerts, Records.Stamp())
    sess.lprHistory = history
    if Lpr.IsNonClean(alerts) then
        sess.shift.hits = sess.shift.hits + 1
        sess.lprHit = true
        if first then
            TriggerClientEvent('delib_mdt:client:lprAlert', src, hit)
        end
    end
    push(src)
end)

RegisterNetEvent('delib_mdt:server:clearBadges', function(kind)
    local src = source
    local sess = session(src)
    if kind == 'call' then
        sess.newCall = false
    elseif kind == 'lpr' then
        sess.lprHit = false
    end
    push(src)
end)

RegisterNetEvent('delib_mdt:server:lookupPostal', function(code)
    local src = source
    local found = Postals.Find(code)
    TriggerClientEvent('delib_mdt:client:postal', src, found)
end)

RegisterNetEvent('delib_mdt:server:nearestPostal', function(x, y, street)
    local src = source
    TriggerClientEvent('delib_mdt:client:location', src, {
        postal = (Postals.Nearest(x, y) or {}).code or '',
        street = street or '',
        describe = Postals.Describe(x, y, street),
        x = x, y = y,
    })
end)

RegisterNetEvent('delib_mdt:server:logTow', function(entry)
    StoreLogic.LogTow(Store.Data(), entry or {})
    Store.MarkDirty()
end)

RegisterNetEvent('delib_mdt:server:seed', function()
    local src = source
    if not Config.DevCommands then
        return
    end
    local store = Store.Data()
    Registry.SeedDemo(store)
    local sess = session(src)
    sess.offeredCall = {
        type = 'Armed Robbery',
        title = 'Armed Robbery',
        location = 'Postal 8047, Innocence Blvd',
        postal = '8047',
        street = 'Innocence Blvd',
        advisory = 'Two suspects last seen in a red buffalo.',
        caution = 'CAUTION: suspects reported armed.',
        x = 24.5,
        y = -1345.6,
        z = 29.5,
    }
    Store.MarkDirty()
    push(src)
    TriggerClientEvent('delib_mdt:client:toast', src, 'MDT', 'Demo registry, hotlist, and offered call seeded.', 'success')
end)

RegisterNetEvent('delib_mdt:server:documents', function(person, vehicle)
    local src = source
    local cards = Documents.BuildCards(person, vehicle)
    TriggerClientEvent('delib_mdt:client:documents', src, cards)
end)

RegisterNetEvent('delib_mdt:server:idcard', function(person, kind)
    local src = source
    TriggerClientEvent('delib_mdt:client:idcard', src, IdCard.Build(person, kind))
end)

RegisterNetEvent('delib_mdt:server:apiAttach', function(caseNumber, evidenceId, description, location, handler, action)
    Cases.AttachToCase(Store.Data(), caseNumber, evidenceId, description, location, handler, action)
    Store.MarkDirty()
end)

RegisterNetEvent('delib_mdt:server:apiFinding', function(caseNumber, heading, text)
    Cases.AddFinding(Store.Data(), caseNumber, heading, text)
    Store.MarkDirty()
end)

RegisterNetEvent('delib_mdt:server:requestBackup', function(kind)
    local src = source
    local core = Resources.Core()
    local outcome = Backup.Forward(kind, {
        coreStarted = core ~= nil,
        source = src,
        request = function(officerSrc, unitType, opts)
            return exports[core]:RequestBackup(officerSrc, unitType, opts)
        end,
    })
    local tone = 'warning'
    if outcome.ok then
        tone = 'success'
    elseif not outcome.fallback then
        tone = 'error'
    end
    TriggerClientEvent('delib_mdt:client:toast', src, 'Dispatch', outcome.message, tone)
end)

-- silence unused snapshot helper warning by keeping session table live
DelibMdt.ServerSession = session
DelibMdt.ServerSnapshot = snapshot
DelibMdt.ServerPush = push
