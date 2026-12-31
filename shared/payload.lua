DelibMdt = DelibMdt or {}

local Payload = {}
DelibMdt.Payload = Payload

Payload.MaxBytes = 50 * 1024
Payload.MaxRecords = 24
Payload.MaxSearchPeople = 8
Payload.MaxSearchVehicles = 8
Payload.MaxCases = 16
Payload.MaxTow = 16
Payload.MaxCallLog = 12
Payload.MaxHistory = 4
Payload.MaxWarrants = 8
Payload.MaxBolos = 8
Payload.NarrativeCap = 800
Payload.NotesCap = 240

local Lookup = DelibMdt.Lookup
local Json = DelibMdt.Json
local Lpr = DelibMdt.Lpr
local Records = DelibMdt.Records
local StoreLogic = DelibMdt.StoreLogic
local Registry = DelibMdt.Registry
local Cases = DelibMdt.Cases
local Drafts = DelibMdt.Drafts
local Charges = DelibMdt.Charges
local Constants = DelibMdt.Constants

local function clip(value, maxLen)
    local text = tostring(value or '')
    maxLen = maxLen or 96
    if #text > maxLen then
        return text:sub(1, maxLen)
    end
    return text
end

local function copyList(list, maxItems, maxLen)
    local out = {}
    if type(list) ~= 'table' then
        return out
    end
    for i = 1, math.min(#list, maxItems or 8) do
        local item = list[i]
        if type(item) == 'string' or type(item) == 'number' then
            out[#out + 1] = clip(item, maxLen or 80)
        end
    end
    return out
end

function Payload.SexLetter(person)
    person = person or {}
    if person.isMale == true then
        return 'M'
    end
    if person.isMale == false then
        return 'F'
    end
    local raw = tostring(person.sex or person.gender or ''):upper()
    if raw:sub(1, 1) == 'F' then
        return 'F'
    end
    if raw:sub(1, 1) == 'M' then
        return 'M'
    end
    return 'M'
end

function Payload.CopyRepeat(profile)
    if type(profile) ~= 'table' then
        return { count = 0, repeatOffender = false, history = {}, citations = 0, warnings = 0, arrests = 0, reports = 0, stops = 0 }
    end
    local history = {}
    local src = profile.history or {}
    local start = math.max(1, #src - (Payload.MaxHistory - 1))
    for i = start, #src do
        local item = src[i]
        if type(item) == 'table' then
            history[#history + 1] = {
                time = clip(item.time, 24),
                type = clip(item.type, 32),
                summary = clip(item.summary, 80),
            }
        end
    end
    return {
        name = clip(profile.name, 64),
        count = tonumber(profile.count) or 0,
        repeatOffender = profile.repeatOffender == true,
        history = history,
        citations = tonumber(profile.citations) or 0,
        warnings = tonumber(profile.warnings) or 0,
        arrests = tonumber(profile.arrests) or 0,
        reports = tonumber(profile.reports) or 0,
        stops = tonumber(profile.stops) or 0,
    }
end

function Payload.CopyVehicleSummary(vehicle)
    vehicle = vehicle or {}
    return {
        plate = Lookup.NormalizePlate(vehicle.plate),
        model = clip(vehicle.model, 32),
        color = clip(vehicle.color, 24),
        registration = clip(vehicle.registration, 24),
        insurance = clip(vehicle.insurance, 24),
        stolen = vehicle.stolen == true,
    }
end

function Payload.CopyPerson(person, extras)
    person = person or {}
    extras = extras or {}
    local sex = Payload.SexLetter(person)
    local out = {
        name = clip(person.name, 64),
        dob = clip(person.dob, 16),
        gender = sex == 'F' and 'Female' or 'Male',
        sex = sex,
        isMale = sex == 'M',
        license = clip(person.license, 24),
        licenseNumber = clip(person.licenseNumber or person.idNumber, 24),
        idNumber = clip(person.idNumber or person.licenseNumber, 24),
        id = clip(person.id, 80),
        seed = clip(person.seed, 80),
        licenseExpiry = clip(person.licenseExpiry, 16),
        address = clip(person.address, 96),
        wanted = person.wanted == true,
        parole = person.parole == true,
        probation = person.probation == true,
        warrants = copyList(person.warrants, Payload.MaxWarrants, 64),
        source = clip(person.source, 24),
    }
    if extras.safetyFlags ~= nil then
        out.safetyFlags = copyList(extras.safetyFlags, 8, 32)
    elseif type(person.safetyFlags) == 'table' then
        out.safetyFlags = copyList(person.safetyFlags, 8, 32)
    end
    if extras.repeatOffender ~= nil then
        out.repeatOffender = Payload.CopyRepeat(extras.repeatOffender)
    elseif type(person.repeatOffender) == 'table' then
        out.repeatOffender = Payload.CopyRepeat(person.repeatOffender)
    end
    if extras.vehicles ~= nil then
        out.vehicles = extras.vehicles
    end
    return out
end

function Payload.CopyVehicle(vehicle, extras)
    vehicle = vehicle or {}
    extras = extras or {}
    local out = {
        plate = Lookup.NormalizePlate(vehicle.plate),
        model = clip(vehicle.model, 32),
        color = clip(vehicle.color, 24),
        owner = clip(vehicle.owner, 64),
        ownerId = clip(vehicle.ownerId, 80),
        ownerSeed = clip(vehicle.ownerSeed, 80),
        seed = clip(vehicle.seed, 80),
        registration = clip(vehicle.registration, 24),
        insurance = clip(vehicle.insurance, 24),
        ownerLicense = clip(vehicle.ownerLicense, 24),
        stolen = vehicle.stolen == true,
        ownerWanted = vehicle.ownerWanted == true,
        bolos = copyList(vehicle.bolos, Payload.MaxBolos, 80),
        source = clip(vehicle.source, 24),
        hotlist = extras.hotlist == true or vehicle.hotlist == true,
        alerts = copyList(extras.alerts or vehicle.alerts, 8, 24),
        distance = tonumber(vehicle.distance),
        nearby = vehicle.nearby == true,
    }
    if extras.ownerRecord then
        out.ownerRecord = Payload.CopyPerson(extras.ownerRecord)
    end
    return out
end

local function copyParty(party)
    if type(party) == 'string' then
        return { name = clip(party, 64), dob = '', id = '', notes = '' }
    end
    party = type(party) == 'table' and party or {}
    return {
        name = clip(party.name, 64),
        dob = clip(party.dob, 16),
        id = clip(party.id or party.idNumber, 24),
        notes = clip(party.notes or party.contact, Payload.NotesCap),
    }
end

function Payload.CopyRecord(record)
    record = record or {}
    local charges = {}
    for i = 1, math.min(#(record.charges or {}), 12) do
        local charge = record.charges[i]
        if type(charge) == 'table' then
            charges[#charges + 1] = {
                name = clip(charge.name, 64),
                fine = tonumber(charge.fine) or 0,
                count = tonumber(charge.count) or 1,
                group = clip(charge.group, 32),
            }
        end
    end
    local evidence = {}
    for i = 1, math.min(#(record.evidence or {}), 8) do
        local item = record.evidence[i]
        if type(item) == 'table' then
            local custody = {}
            for c = 1, math.min(#(item.custody or {}), 6) do
                local step = item.custody[c]
                if type(step) == 'table' then
                    custody[#custody + 1] = {
                        time = clip(step.time, 24),
                        handler = clip(step.handler, 64),
                        action = clip(step.action, 64),
                    }
                end
            end
            evidence[#evidence + 1] = {
                id = clip(item.id, 32),
                description = clip(item.description, 80),
                quantity = tonumber(item.quantity) or 1,
                recoveryLocation = clip(item.recoveryLocation, 64),
                custody = custody,
            }
        end
    end
    local officer = record.officer or {}
    return {
        id = clip(record.id, 40),
        recordType = clip(record.recordType, 32),
        recordNumber = clip(record.recordNumber, 32),
        caseNumber = clip(record.caseNumber, 32),
        subject = clip(record.subject, 64),
        vehicle = clip(record.vehicle, 16),
        summary = clip(record.summary, 160),
        narrative = clip(record.narrative, Payload.NarrativeCap),
        location = clip(record.location, 96),
        disposition = clip(record.disposition, 64),
        fine = tonumber(record.fine) or 0,
        createdAt = clip(record.createdAt, 24),
        voided = record.voided == true,
        printed = record.printed == true,
        printedAt = clip(record.printedAt, 24),
        linkedIncidentId = record.linkedIncidentId and clip(record.linkedIncidentId, 40) or nil,
        attachedArrestIds = copyList(record.attachedArrestIds, 8, 40),
        charges = charges,
        evidence = evidence,
        suspect = record.suspect and copyParty(record.suspect) or nil,
        victim = record.victim and copyParty(record.victim) or nil,
        complainant = record.complainant and copyParty(record.complainant) or nil,
        officer = {
            name = clip(officer.name, 64),
            badge = clip(officer.badge, 16),
            department = clip(officer.department, 24),
            unit = clip(officer.unit, 16),
        },
        courtOutcome = clip(record.courtOutcome, 32),
        courtReviewedAt = clip(record.courtReviewedAt, 24),
    }
end

function Payload.CopyCall(call)
    if type(call) ~= 'table' then
        return nil
    end
    return {
        incidentId = call.incidentId,
        type = clip(call.type or call.title, 64),
        title = clip(call.title or call.type, 64),
        location = clip(call.location, 96),
        postal = clip(call.postal, 12),
        street = clip(call.street, 64),
        advisory = clip(call.advisory, 240),
        caution = clip(call.caution, 160),
        x = tonumber(call.x),
        y = tonumber(call.y),
        z = tonumber(call.z),
        priority = tonumber(call.priority),
    }
end

local function newestRecords(store)
    local src = store.records or {}
    local out = {}
    local start = math.max(1, #src - Payload.MaxRecords + 1)
    for i = #src, start, -1 do
        out[#out + 1] = Payload.CopyRecord(src[i])
    end
    return out
end

local function slimCases(store)
    local listed = Cases.List(store)
    local out = {}
    for i = 1, math.min(#listed, Payload.MaxCases) do
        local item = listed[i]
        local records = {}
        for r = 1, math.min(#(item.records or {}), 8) do
            local rec = item.records[r]
            records[#records + 1] = {
                id = rec.id,
                recordNumber = rec.recordNumber,
                recordType = rec.recordType,
            }
        end
        out[#out + 1] = {
            caseNumber = item.caseNumber,
            records = records,
            evidence = {},
        }
    end
    return out
end

function Payload.State(store, sess, officer, playerKey)
    store = store or {}
    sess = sess or {}
    officer = officer or {}
    playerKey = playerKey or 'default'
    local tow = StoreLogic.TowNewestFirst(store)
    local towOut = {}
    for i = 1, math.min(#tow, Payload.MaxTow) do
        local entry = tow[i]
        towOut[#towOut + 1] = {
            time = clip(entry.time, 24),
            plate = clip(entry.plate, 16),
            model = clip(entry.model, 32),
            color = clip(entry.color, 24),
            location = clip(entry.location, 96),
            source = clip(entry.source, 24),
        }
    end
    local callLog = {}
    local srcLog = store.callLog or {}
    local logStart = math.max(1, #srcLog - Payload.MaxCallLog + 1)
    for i = #srcLog, logStart, -1 do
        local item = srcLog[i]
        if type(item) == 'table' then
            callLog[#callLog + 1] = {
                name = clip(item.name, 64),
                location = clip(item.location, 96),
                accepted = item.accepted,
                ended = clip(item.ended, 24),
            }
        end
    end
    local snapshot = {
        officer = {
            name = clip(officer.name, 64),
            badge = clip(officer.badge, 16),
            department = clip(officer.department, 24),
            unit = clip(officer.unit, 16),
        },
        duty = clip(sess.duty, 32),
        shift = sess.shift or {},
        records = newestRecords(store),
        cases = slimCases(store),
        hotlist = copyList(store.hotlist, 40, 16),
        safetyFlags = {},
        draft = Drafts.Load(store, playerKey) or false,
        towLog = towOut,
        people = {},
        vehicles = {},
        customCharges = store.customCharges or { violations = {}, arrests = {} },
        violations = Charges.Catalog('violation', store.customCharges and store.customCharges.violations),
        arrests = Charges.Catalog('arrest', store.customCharges and store.customCharges.arrests),
        phrases = Constants.Phrases,
        templates = Constants.Templates,
        safetyFlagNames = Constants.SafetyFlags,
        dutyStatuses = Constants.DutyStatuses,
        backupTypes = Constants.BackupTypes,
        recentSearches = copyList((store.recentSearches or {})[playerKey], Constants.RecentSearchCap or 8, 64),
        lprHistory = Lpr.HistoryNonClean(sess.lprHistory),
        activeCall = Payload.CopyCall(sess.activeCall),
        offeredCall = Payload.CopyCall(sess.offeredCall),
        callStarted = sess.callStarted,
        newCall = sess.newCall == true,
        lprHit = sess.lprHit == true,
        callLog = callLog,
        lprAlerts = Config and Config.LprAlerts or {},
        printSounds = not Config or Config.PrintSounds ~= false,
        settings = {
            radarStyle = StoreLogic.PlayerSettings(store, playerKey).radarStyle,
        },
    }
    local flags = store.safetyFlags or {}
    local flagCount = 0
    for name, list in pairs(flags) do
        if flagCount >= 40 then
            break
        end
        snapshot.safetyFlags[clip(name, 64)] = copyList(list, 8, 32)
        flagCount = flagCount + 1
    end
    return snapshot
end

function Payload.DecorateSearch(store, result)
    store = store or {}
    result = result or {}
    local people, vehicles = {}, {}
    for i = 1, math.min(#(result.people or {}), Payload.MaxSearchPeople) do
        local person = result.people[i]
        local owned = {}
        local cars = Registry.VehiclesForOwner(store, person.name)
        for v = 1, math.min(#cars, 6) do
            owned[#owned + 1] = Payload.CopyVehicleSummary(cars[v])
        end
        people[#people + 1] = Payload.CopyPerson(person, {
            safetyFlags = StoreLogic.GetSafetyFlags(store, person.name),
            repeatOffender = Records.RepeatOffender(store, person.name),
            vehicles = owned,
        })
    end
    for i = 1, math.min(#(result.vehicles or {}), Payload.MaxSearchVehicles) do
        local vehicle = result.vehicles[i]
        local hotlist = StoreLogic.OnHotlist(store, vehicle.plate)
        local owner = (vehicle.ownerId and Registry.GetPersonById(store, vehicle.ownerId)) or (vehicle.owner and Registry.GetPerson(store, vehicle.owner)) or nil
        local copy = Payload.CopyVehicle(vehicle, {
            hotlist = hotlist,
            alerts = Lpr.FilterAlerts(Lpr.Alerts(vehicle, { hotlist = hotlist })),
            ownerRecord = owner,
        })
        if owner then
            copy.ownerLicense = copy.ownerLicense ~= '' and copy.ownerLicense or clip(owner.license, 24)
            copy.ownerWanted = owner.wanted == true or #(owner.warrants or {}) > 0
            copy.alerts = Lpr.FilterAlerts(Lpr.Alerts(copy, { hotlist = hotlist }))
        end
        vehicles[#vehicles + 1] = copy
    end
    return {
        people = people,
        vehicles = vehicles,
        label = clip(result.label, 48),
        nearby = result.nearby == true,
        suggestPlate = clip(result.suggestPlate, 16),
        plate = result.plate and Lookup.NormalizePlate(result.plate) or nil,
        status = result.status and clip(result.status, 240) or nil,
        alerts = copyList(result.alerts, 8, 24),
        vehicle = result.vehicle and vehicles[1] or nil,
    }
end

function Payload.ByteSize(value)
    return Json.byteSize(value)
end

function Payload.IsBounded(value, limit)
    return Payload.ByteSize(value) < (limit or Payload.MaxBytes)
end
