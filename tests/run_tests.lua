-- Standalone Lua 5.4 test runner for DELIB_MDT v1.0.0

local function scriptDir()
    local src = debug.getinfo(1, 'S').source
    if src:sub(1, 1) == '@' then
        src = src:sub(2)
    end
    return src:match('^(.*)[/\\]') or '.'
end

local root = scriptDir() .. '/..'
local function loadRoot(rel)
    dofile(root .. '/' .. rel)
end

loadRoot('config.lua')
loadRoot('shared/json.lua')
loadRoot('shared/constants.lua')
loadRoot('shared/charges.lua')
loadRoot('shared/keys.lua')
loadRoot('shared/lookup.lua')
loadRoot('shared/vehicle_colors.lua')
loadRoot('shared/world_cache.lua')
loadRoot('shared/lpr.lua')
loadRoot('shared/runplate.lua')
loadRoot('shared/radar.lua')
loadRoot('shared/documents.lua')
loadRoot('shared/idcard.lua')
loadRoot('shared/records.lua')
loadRoot('shared/cases.lua')
loadRoot('shared/drafts.lua')
loadRoot('shared/court.lua')
loadRoot('shared/registry.lua')
loadRoot('shared/remember.lua')
loadRoot('shared/postals.lua')
loadRoot('shared/handover.lua')
loadRoot('shared/store.lua')

math.randomseed(923)
local NOW = os.time({ year = 2026, month = 6, day = 15, hour = 12 })
local YEAR = os.date('%Y', NOW)

local passed, failed = 0, 0
local failures = {}

local function assertEqual(actual, expected, msg)
    if actual ~= expected then
        error(('%s (expected %s, got %s)'):format(msg or 'assertEqual failed', tostring(expected), tostring(actual)), 2)
    end
end

local function assertTrue(cond, msg)
    if not cond then
        error(msg or 'assertTrue failed', 2)
    end
end

local function test(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        passed = passed + 1
        print('[PASS] ' .. name)
    else
        failed = failed + 1
        failures[#failures + 1] = name
        print('[FAIL] ' .. name .. '\n' .. tostring(err))
    end
end

local Json = DelibMdt.Json
local Charges = DelibMdt.Charges
local Keys = DelibMdt.Keys
local Lookup = DelibMdt.Lookup
local Lpr = DelibMdt.Lpr
local Documents = DelibMdt.Documents
local IdCard = DelibMdt.IdCard
local Records = DelibMdt.Records
local Cases = DelibMdt.Cases
local Drafts = DelibMdt.Drafts
local Court = DelibMdt.Court
local Registry = DelibMdt.Registry
local Postals = DelibMdt.Postals
local StoreLogic = DelibMdt.StoreLogic
local Handover = DelibMdt.Handover
local RunPlate = DelibMdt.RunPlate
local Remember = DelibMdt.Remember

test('incident numbers use LSPD year and four-digit sequence', function()
    local store = StoreLogic.Empty()
    local first = Records.Save(store, { recordType = 'Incident report', subject = 'Marcus Hale', location = 'Grove St' }, Config.DefaultOfficer, NOW)
    local second = Records.Save(store, { recordType = 'Incident report', subject = 'Elena Ruiz', location = 'Alta St' }, Config.DefaultOfficer, NOW)
    assertEqual(first.recordNumber, 'LSPD' .. YEAR .. '0001')
    assertEqual(second.recordNumber, 'LSPD' .. YEAR .. '0002')
    assertTrue(first.caseNumber ~= second.caseNumber)
end)

test('citation warning and arrest numbers use CIT WRN ARR prefixes', function()
    local store = StoreLogic.Empty()
    local citation = Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale', charges = { { name = 'Red light violation', fine = 150 } } }, Config.DefaultOfficer, NOW)
    local warning = Records.Save(store, { recordType = 'Warning', subject = 'Marcus Hale' }, Config.DefaultOfficer, NOW)
    local arrest = Records.Save(store, { recordType = 'Arrest report', subject = 'Elena Ruiz', charges = { { name = 'Robbery', fine = 10000 } } }, Config.DefaultOfficer, NOW)
    assertTrue(citation.recordNumber:match('^CIT%-' .. YEAR) ~= nil, citation.recordNumber)
    assertTrue(warning.recordNumber:match('^WRN%-' .. YEAR) ~= nil, warning.recordNumber)
    assertTrue(arrest.recordNumber:match('^ARR%-' .. YEAR) ~= nil, arrest.recordNumber)
    assertEqual(citation.fine, 150)
    assertEqual(arrest.fine, 10000)
end)

test('voided records keep their numbers and can be restored', function()
    local store = StoreLogic.Empty()
    local citation = Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale' }, Config.DefaultOfficer, NOW)
    local number = citation.recordNumber
    Records.SetVoid(store, citation.id, true)
    assertTrue(store.records[1].voided)
    assertEqual(store.records[1].recordNumber, number)
    Records.SetVoid(store, citation.id, false)
    assertTrue(not store.records[1].voided)
end)

test('charge and bail totals add counts', function()
    local total = Charges.Total({
        { name = 'Red light violation', fine = 150, count = 2 },
        { name = 'Seat belt violation', fine = 100 },
    })
    assertEqual(total, 400)
    local catalog = Charges.Catalog('arrest')
    local robbery = Charges.Find(catalog, 'Robbery')
    assertEqual(robbery.fine, 10000)
    assertEqual(robbery.group, 'Property')
    local groups = {}
    for i = 1, #catalog do
        groups[catalog[i].group] = true
    end
    assertTrue(groups.Driving and groups['Public Order'] and groups.Property and groups.Person and groups.Weapons and groups.Drugs and groups.Warrants)
end)

test('custom charges append to the catalog', function()
    local list, ok = Charges.AddCustom({}, 'Jaywalking', 50, 'Traffic', 'Driving')
    assertTrue(ok)
    assertEqual(#list, 1)
    local again, added = Charges.AddCustom(list, 'Jaywalking', 50)
    assertTrue(not added)
    assertEqual(#again, 1)
end)

test('LPR history keeps only non-clean plates', function()
    local history = {}
    history = Lpr.Record(history, '08CLN555', 'asea', 'FRONT', {}, 't1')
    local alerts = Lpr.Alerts({ stolen = true, registration = 'Expired', insurance = 'Uninsured', ownerWanted = true, ownerLicense = 'Suspended', bolos = { 'x' } }, { hotlist = true })
    history = Lpr.Record(history, '91XYZ777', 'buffalo', 'FRONT', alerts, 't2')
    history = Lpr.Record(history, '46ABC123', 'sultan', 'REAR', {}, 't3')
    local filtered = Lpr.HistoryNonClean(history)
    assertEqual(#history, 3)
    assertEqual(#filtered, 1)
    assertEqual(filtered[1].plate, '91XYZ777')
    local names = table.concat(alerts, ',')
    assertTrue(names:find('STOLEN', 1, true) ~= nil)
    assertTrue(names:find('BOLO', 1, true) ~= nil)
    assertTrue(names:find('WANTED', 1, true) ~= nil)
    assertTrue(names:find('HOTLIST', 1, true) ~= nil)
    assertTrue(names:find('REG EXPIRED', 1, true) ~= nil)
    assertTrue(names:find('UNINSURED', 1, true) ~= nil)
    assertTrue(names:find('LIC SUSPENDED', 1, true) ~= nil)
end)

test('locked plate stays visible after the live plate clears', function()
    assertEqual(Lpr.DisplayPlate('', '46ABC123', true), '46ABC123')
    assertEqual(Lpr.DisplayPlate('', '46ABC123', false), '')
    assertEqual(Lpr.StatusChip(true, true, { 'STOLEN' }), 'HIT')
    assertEqual(Lpr.StatusChip(false, false, {}), 'OFF')
    assertEqual(Lpr.StatusChip(true, false, {}), 'SCANNING')
end)

test('hotlist toggles and officer-safety flags persist per person', function()
    local store = StoreLogic.Empty()
    local added = StoreLogic.ToggleHotlist(store, '22hot-001')
    assertTrue(added)
    assertTrue(StoreLogic.OnHotlist(store, '22HOT001'))
    local removed = StoreLogic.ToggleHotlist(store, '22HOT001')
    assertTrue(not removed)
    assertTrue(not StoreLogic.OnHotlist(store, '22HOT001'))
    local flags, on = StoreLogic.ToggleSafetyFlag(store, 'Elena Ruiz', 'Armed')
    assertTrue(on)
    assertEqual(flags[1], 'Armed')
    StoreLogic.ToggleSafetyFlag(store, 'Elena Ruiz', 'Violent')
    flags = StoreLogic.GetSafetyFlags(store, 'elena ruiz')
    assertEqual(#flags, 2)
    StoreLogic.ToggleSafetyFlag(store, 'Elena Ruiz', 'Armed')
    flags = StoreLogic.GetSafetyFlags(store, 'Elena Ruiz')
    assertEqual(#flags, 1)
    assertEqual(flags[1], 'Violent')
end)

test('repeat offender tracking counts prior contacts and history', function()
    local store = StoreLogic.Empty()
    Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale', summary = 'Speeding' }, Config.DefaultOfficer, NOW)
    Records.Save(store, { recordType = 'Warning', subject = 'Marcus Hale', summary = 'Tint' }, Config.DefaultOfficer, NOW + 100)
    Records.Save(store, { recordType = 'Arrest report', subject = 'Marcus Hale', summary = 'DUI' }, Config.DefaultOfficer, NOW + 200)
    local profile = Records.RepeatOffender(store, 'Marcus Hale')
    assertEqual(profile.count, 3)
    assertTrue(profile.repeatOffender)
    assertEqual(profile.citations, 1)
    assertEqual(profile.warnings, 1)
    assertEqual(profile.arrests, 1)
    assertEqual(profile.history[1].type, 'Citation')
    local clean = Records.RepeatOffender(store, 'Nobody')
    assertEqual(clean.count, 0)
    assertTrue(not clean.repeatOffender)
end)

test('draft persistence saves restores and discards', function()
    local store = StoreLogic.Empty()
    local snapshot = Drafts.Save(store, 'license:abc', {
        record = { recordType = 'Citation', subject = 'Marcus Hale', narrative = 'Rolling stop' },
        editingId = nil,
    }, NOW)
    assertTrue(snapshot.savedAt ~= nil)
    local loaded = Drafts.Load(store, 'license:abc')
    assertEqual(loaded.record.narrative, 'Rolling stop')
    Drafts.Clear(store, 'license:abc')
    assertTrue(Drafts.Load(store, 'license:abc') == nil)
end)

test('case and evidence linking uses append-only custody', function()
    local store = StoreLogic.Empty()
    local report = Records.Save(store, { recordType = 'Incident report', subject = 'Elena Ruiz', location = 'Grove St', caseNumber = 'INC-TEST-1' }, Config.DefaultOfficer, NOW)
    local citation = Records.Save(store, { recordType = 'Citation', subject = 'Elena Ruiz', caseNumber = 'INC-TEST-1' }, Config.DefaultOfficer, NOW)
    Cases.Link(store, citation.id, 'INC-TEST-1')
    local item = Cases.AddEvidence(store, report.id, { description = 'Firearm', quantity = 1, recoveryLocation = 'Grove St' }, 'Jack Villa', 'Recovered', NOW)
    Cases.AppendCustody(store, report.id, item.id, 'Evidence Tech', 'Logged into locker', NOW + 100)
    local caseData = Cases.Get(store, 'INC-TEST-1')
    assertEqual(#caseData.records, 2)
    assertEqual(#caseData.evidence, 1)
    assertEqual(#caseData.evidence[1].custody, 2)
    assertEqual(caseData.evidence[1].custody[1].action, 'Recovered')
    Cases.AttachToCase(store, 'INC-TEST-1', 'LAB-1', 'Swab', 'Lab', 'Tech', 'Received', NOW + 200)
    Cases.AddFinding(store, 'INC-TEST-1', 'Prints', 'Match on file', NOW + 300)
    assertTrue(store.records[1].narrative:find('Prints', 1, true) ~= nil)
    Court.Review(citation, 10, NOW + 400)
    assertEqual(Cases.Disposition(store, 'INC-TEST-1'), 'Paid|' .. citation.courtReviewedAt)
end)

test('driver document generation marks missing and stamped documents', function()
    local cards = Documents.BuildCards(
        { name = 'Elena Ruiz', dob = '1994-11-03', gender = 'Female', license = 'Suspended', licenseNumber = 'E1234567' },
        { plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz', registration = 'Expired', insurance = 'Uninsured' },
        { year = 2026, month = 12, day = 28 }
    )
    assertEqual(#cards, 3)
    assertTrue(cards[1].produced)
    assertEqual(cards[1].stamp, 'SUSPENDED')
    assertTrue(cards[2].produced)
    assertEqual(cards[2].stamp, 'EXPIRED')
    assertTrue(not cards[3].produced)
    assertEqual(cards[3].note, 'NOT PRODUCED: no insurance on file')
    assertEqual(Documents.Cycle(1, 3, 1), 2)
    assertEqual(Documents.Cycle(1, 3, -1), 3)
    local none = Documents.BuildCards({ name = 'Priya Shah', license = 'None' }, { plate = '08CLN555', registration = 'None', insurance = 'Valid' })
    assertTrue(not none[1].produced)
    assertEqual(none[1].note, 'NOT PRODUCED: no driver license on file')
    local insurer = Documents.Insurer('91XYZ777')
    assertEqual(insurer, Documents.Insurer('91XYZ777'))
    assertEqual(Documents.PolicyNumber('91XYZ777'), Documents.PolicyNumber('91XYZ777'))
end)

test('ID card has no DELIB branding and uses state titles', function()
    local card = IdCard.Build({ name = 'Marcus Hale', dob = '1988-04-12', gender = 'Male', license = 'Valid' })
    assertEqual(card.title, 'DRIVER LICENSE')
    assertTrue(card.branding == nil)
    local id = IdCard.Build({ name = 'Priya Shah', dob = '2001-01-19', gender = 'Female', license = 'None' })
    assertEqual(id.title, 'IDENTIFICATION CARD')
    assertEqual(IdCard.LicenseNumber('Marcus Hale', '1988-04-12'), IdCard.LicenseNumber('Marcus Hale', '1988-04-12'))
end)

test('lookup auto-detects people and plates', function()
    assertEqual(Lookup.Classify('Marcus Hale'), 'person')
    assertEqual(Lookup.Classify('91XYZ777'), 'plate')
    assertEqual(Lookup.Classify('1994-11-03'), 'person')
    local store = StoreLogic.Empty()
    Registry.SeedDemo(store)
    local result = Registry.Search(store, 'Elena', 'all')
    assertTrue(#result.people >= 1)
    local plates = Registry.Search(store, '91XYZ', 'plates')
    assertEqual(plates.vehicles[1].plate, '91XYZ777')
    local ownerCars = Registry.VehiclesForOwner(store, 'Elena Ruiz')
    assertEqual(ownerCars[1].plate, '91XYZ777')
end)

test('keybinds allow letters numbers F-keys and approved backslash', function()
    assertTrue(Keys.IsAllowedBind('F11'))
    assertTrue(Keys.IsAllowedBind('F16'))
    assertTrue(Keys.IsAllowedBind('F19'))
    assertTrue(Keys.IsAllowedBind('F21'))
    assertTrue(Keys.IsAllowedBind('F23'))
    assertTrue(Keys.IsAllowedBind('L'))
    assertTrue(Keys.IsAllowedBind('1'))
    assertTrue(not Keys.IsAllowedBind('\\'))
    assertTrue(Keys.IsAllowedBind('\\', { allowBackslash = true }))
    assertTrue(not Keys.IsAllowedBind('OEM_3'))
end)

test('radar hides on foot and while the full MDT is expanded', function()
    local Radar = DelibMdt.Radar
    assertTrue(Radar.ShouldShow(true, true, false))
    assertTrue(not Radar.ShouldShow(false, true, false))
    assertTrue(not Radar.ShouldShow(true, true, true))
    assertTrue(not Radar.ShouldShow(true, false, false))
    assertEqual(Radar.Format(0), '---')
    assertEqual(Radar.Mph(10), 22)
    local picked = Radar.PickAntenna({
        { dist = 30, mph = 40, plate = 'AAA111' },
        { dist = 12, mph = 55, plate = 'BBB222' },
        { dist = 18, mph = 71, plate = 'CCC333' },
    })
    assertEqual(picked.target, 55)
    assertEqual(picked.fast, 71)
    assertEqual(picked.plate, 'BBB222')
    assertEqual(Radar.HoldFast(63, 58), 63)
end)

test('json round-trip and postal nearest lookup', function()
    local encoded = Json.encode({ a = 1, b = { 'x', 'y' } })
    local decoded = Json.decode(encoded)
    assertEqual(decoded.a, 1)
    assertEqual(decoded.b[2], 'y')
    local file = io.open(root .. '/data/postals.json', 'r')
    assertTrue(file ~= nil, 'postals.json missing')
    local text = file:read('*a')
    file:close()
    local count = Postals.LoadJson(text, Json)
    assertTrue(count > 1000, 'expected bundled postals')
    local nearest = Postals.Nearest(2325.43, 5147.21)
    assertEqual(nearest.code, '2000')
    local found = Postals.Find('2000')
    assertEqual(found.code, '2000')
end)

test('tow log stores newest first and handover pending expires', function()
    local store = StoreLogic.Empty()
    StoreLogic.LogTow(store, { plate = '46ABC123', model = 'sultan', color = 'BLACK', location = 'Grove St', source = 'MDT' }, NOW)
    StoreLogic.LogTow(store, { plate = '91XYZ777', model = 'buffalo', color = 'RED', location = 'Alta St', source = 'MDT' }, NOW + 100)
    local newest = StoreLogic.TowNewestFirst(store)
    assertEqual(newest[1].plate, '91XYZ777')
    assertEqual(Handover.TypeForPrint('Citation'), 'Citation')
    assertEqual(Handover.TypeForPrint('Arrest report'), nil)
    local pending = Handover.Register({}, { name = 'Marcus Hale', type = 'Citation', number = 'CIT-1' }, 100)
    local found = Handover.Find(pending, 0, 'Marcus Hale', 120)
    assertEqual(found.type, 'Citation')
    local expired = Handover.Find(pending, 0, 'Marcus Hale', 1000)
    assertTrue(expired == nil)
end)

test('receipts are numbered and officer profile defaults to Jack Villa 923', function()
    local store = StoreLogic.Empty()
    local officer = StoreLogic.Officer(store, 'src:1', Config.DefaultOfficer)
    assertEqual(officer.name, 'Jack Villa')
    assertEqual(officer.unit, '923')
    assertEqual(officer.department, 'LSPD')
    local citation = Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale', fine = 150 }, officer, NOW)
    local receipt = Records.Receipt(store, citation, NOW)
    assertEqual(receipt.number, 'RCP-000001')
    local second = Records.Receipt(store, citation, NOW + 1)
    assertEqual(second.number, 'RCP-000002')
end)

test('incident reports persist suspect victim complainant and charges', function()
    local store = StoreLogic.Empty()
    local saved = Records.Save(store, {
        recordType = 'Incident report',
        suspect = { name = 'Elena Ruiz', dob = '1994-11-03', id = 'E1234567', notes = 'Fled south' },
        victim = { name = 'Priya Shah', dob = '2001-01-19', notes = 'Store clerk' },
        complainant = { name = 'Marcus Hale', dob = '1988-04-12', notes = 'Witness' },
        charges = { { name = 'Armed robbery', fine = 20000 } },
        location = 'Innocence Blvd',
        narrative = 'Follow-up investigation.',
    }, Config.DefaultOfficer, NOW)
    assertEqual(saved.subject, 'Elena Ruiz')
    assertEqual(saved.suspect.name, 'Elena Ruiz')
    assertEqual(saved.victim.name, 'Priya Shah')
    assertEqual(saved.complainant.name, 'Marcus Hale')
    assertEqual(saved.charges[1].name, 'Armed robbery')
    assertEqual(saved.fine, 20000)
    saved.victim.notes = 'Treated on scene'
    saved.charges[#saved.charges + 1] = { name = 'Assault with a deadly weapon', fine = 10000 }
    local updated = Records.Save(store, saved, Config.DefaultOfficer, NOW + 10)
    assertEqual(updated.victim.notes, 'Treated on scene')
    assertEqual(#updated.charges, 2)
    assertEqual(updated.fine, 30000)
    local found = Records.Filter(store, { query = 'Priya' })
    assertEqual(#found, 1)
end)

test('arrest reports attach to and detach from incident reports', function()
    local store = StoreLogic.Empty()
    local incident = Records.Save(store, {
        recordType = 'Incident report',
        suspect = { name = 'Elena Ruiz' },
        location = 'Grove St',
    }, Config.DefaultOfficer, NOW)
    local arrest = Records.Save(store, {
        recordType = 'Arrest report',
        subject = 'Elena Ruiz',
        charges = { { name = 'Robbery', fine = 10000 } },
    }, Config.DefaultOfficer, NOW)
    local linked, arrestOut = Records.AttachArrest(store, incident.id, arrest.id)
    assertTrue(linked ~= nil)
    assertEqual(arrestOut.linkedIncidentId, incident.id)
    assertEqual(incident.attachedArrestIds[1], arrest.id)
    local second = Records.Save(store, {
        recordType = 'Arrest report',
        subject = 'Devon Clarke',
        linkedIncidentId = incident.id,
    }, Config.DefaultOfficer, NOW + 5)
    incident = Records.Find(store, incident.id)
    assertEqual(#incident.attachedArrestIds, 2)
    assertEqual(second.linkedIncidentId, incident.id)
    Records.DetachArrest(store, incident.id, arrest.id)
    incident = Records.Find(store, incident.id)
    arrest = Records.Find(store, arrest.id)
    assertEqual(#incident.attachedArrestIds, 1)
    assertTrue(arrest.linkedIncidentId == nil)
    local other = Records.Save(store, { recordType = 'Incident report', subject = 'Marcus Hale' }, Config.DefaultOfficer, NOW + 8)
    Records.LinkArrestToIncident(store, second.id, other.id)
    incident = Records.Find(store, incident.id)
    other = Records.Find(store, other.id)
    second = Records.Find(store, second.id)
    assertEqual(#incident.attachedArrestIds, 0)
    assertEqual(other.attachedArrestIds[1], second.id)
    assertEqual(second.linkedIncidentId, other.id)
    local bad = Records.AttachArrest(store, incident.id, incident.id)
    assertTrue(bad == nil)
end)

test('lookup auto-suggest ignores far historical plates', function()
    assertTrue(not Lookup.AllowHistorySearch(''))
    assertTrue(Lookup.AllowHistorySearch('63WGV211'))
    assertTrue(Lookup.IsNearbyDistance(18, 25))
    assertTrue(not Lookup.IsNearbyDistance(80, 25))
    assertTrue(not Lookup.IsNearbyDistance(nil, 25))
    local nearby = Lookup.NearbyVehicles({
        { plate = '91XYZ777', distance = 18 },
        { plate = '63WGV211', distance = 140 },
        { plate = '46ABC123', distance = 12 },
    })
    assertEqual(#nearby, 2)
    assertEqual(nearby[1].plate, '46ABC123')
    local history = { { plate = '63WGV211', distance = 140 } }
    local plate, source = Lookup.AutoSuggest(nearby, '', history)
    assertEqual(plate, '46ABC123')
    assertEqual(source, 'nearby')
    plate, source = Lookup.AutoSuggest({}, '', history)
    assertEqual(plate, '')
    assertTrue(source == nil)
    plate, source = Lookup.AutoSuggest(nearby, '91XYZ777', history)
    assertEqual(plate, '91XYZ777')
    assertEqual(source, 'lpr')
    plate = Lookup.AutoSuggest({ { plate = '63WGV211', distance = 140 } }, '', history)
    assertEqual(plate, '')
end)

test('vehicle paint maps to colour words, custom RGB uses nearest colour', function()
    local C = DelibMdt.VehicleColors
    assertEqual(C.FromIndex(0), 'BLACK')
    assertEqual(C.FromIndex(27), 'RED')
    assertEqual(C.FromIndex(64), 'BLUE')
    assertEqual(C.FromIndex(134), 'WHITE')
    assertEqual(C.FromIndex(999), 'UNKNOWN')
    assertEqual(C.FromRgb(200, 20, 25), 'RED')
    assertEqual(C.FromRgb(10, 10, 12), 'BLACK')
end)

test('world cache evicts oldest entries and prunes dead handles', function()
    local cache = DelibMdt.WorldCache.New(2)
    cache:Set('a', 1)
    cache:Set('b', 2)
    cache:Set('c', 3)
    assertEqual(cache:Get('a'), nil)
    assertEqual(cache:Count(), 2)
    cache:Prune(function(key) return key ~= 'b' end)
    assertEqual(cache:Get('b'), nil)
    assertEqual(cache:Get('c'), 3)
    assertEqual(cache:Count(), 1)
end)

test('RunPlate resolves omitted plates and formats real lookup status', function()
    local plate, source = RunPlate.ResolvePlate('', '91xyz777', '46ABC123', '22HOT001')
    assertEqual(plate, '91XYZ777')
    assertEqual(source, 'vehicle')
    plate, source = RunPlate.ResolvePlate(nil, '', '46ABC123', '22HOT001')
    assertEqual(plate, '46ABC123')
    assertEqual(source, 'nearby')
    plate, source = RunPlate.ResolvePlate('', '', '', '')
    assertEqual(plate, '')
    assertTrue(source == nil)
    assertEqual(RunPlate.DisplayMode(true), 'lookup')
    assertEqual(RunPlate.DisplayMode(false), 'toast')
    local store = StoreLogic.Empty()
    Registry.SeedDemo(store)
    StoreLogic.ToggleHotlist(store, '91XYZ777')
    local result = RunPlate.BuildResult(store, '91xyz777', Registry, StoreLogic)
    assertEqual(result.plate, '91XYZ777')
    assertEqual(result.vehicle.owner, 'Elena Ruiz')
    assertTrue(result.vehicle.stolen)
    local flags = table.concat(result.alerts, ',')
    assertTrue(flags:find('STOLEN', 1, true) ~= nil)
    assertTrue(flags:find('WANTED', 1, true) ~= nil)
    assertTrue(result.status:find('Elena Ruiz', 1, true) ~= nil)
    assertTrue(result.status:find('STOLEN', 1, true) ~= nil)
    assertTrue(result.status:find('Armed robbery', 1, true) ~= nil)
end)

test('handPaperwork prefers printed citation or warning then draft', function()
    local store = StoreLogic.Empty()
    local officer = Config.DefaultOfficer
    local citation = Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale', fine = 150 }, officer, NOW)
    local warning = Records.Save(store, { recordType = 'Warning', subject = 'Elena Ruiz' }, officer, NOW + 10)
    warning.printed = true
    warning.printedAt = Records.Stamp(NOW + 11)
    local ready, kind = Handover.LatestReady(store, officer, nil, 'Elena Ruiz')
    assertEqual(kind, 'printed')
    assertEqual(ready.recordNumber, warning.recordNumber)
    Handover.MarkHandedOver(ready, { name = 'Elena Ruiz', handle = 44 }, NOW + 20)
    assertTrue(ready.handedOver)
    assertEqual(ready.handedTo.name, 'Elena Ruiz')
    assertEqual(ready.handedTo.handle, 44)
    ready, kind = Handover.LatestReady(store, officer, nil, 'Marcus Hale')
    assertEqual(kind, 'issued')
    assertEqual(ready.recordNumber, citation.recordNumber)
    citation.handedOver = true
    local draft = { record = { recordType = 'Citation', subject = 'Priya Shah' } }
    ready, kind = Handover.LatestReady(store, officer, draft, 'Priya Shah')
    assertEqual(kind, 'draft')
    assertEqual(ready.subject, 'Priya Shah')
    ready, kind = Handover.LatestReady(store, officer, nil, 'Nobody')
    assertTrue(ready == nil)
    assertTrue(kind == nil)
end)

test('rememberWorld sanitizes fields, caps batches, and bounds registry growth', function()
    assertTrue(Remember.OfficerAllowed(false, false))
    assertTrue(Remember.OfficerAllowed(true, true))
    assertTrue(not Remember.OfficerAllowed(true, false))
    assertEqual(Remember.SanitizePlate(' 91-xyz 777!! '), '91XYZ777')
    assertTrue(Remember.SanitizePlate('!') == nil)
    assertEqual(Remember.SanitizeName('  Elena Ruiz  '), 'Elena Ruiz')
    assertTrue(Remember.SanitizeName('@@@') == nil)
    local store = StoreLogic.Empty()
    local payload = { people = {}, vehicles = {} }
    for i = 1, 60 do
        payload.people[i] = { name = 'Person ' .. i, dob = '1990-01-01' }
        payload.vehicles[i] = { plate = string.format('AA%04d', i), owner = 'Person ' .. i, model = 'asea' }
    end
    payload.people[1] = { name = '<script>', plate = 'NOPE' }
    payload.vehicles[2] = { plate = '***', owner = 'Nobody' }
    local applied = Remember.Apply(store, payload, NOW)
    assertTrue(applied.people <= (Config.RememberBatchMax or 48))
    assertTrue(applied.vehicles <= (Config.RememberBatchMax or 48))
    local peopleCount, vehicleCount = 0, 0
    for _ in pairs(store.registryPeople) do peopleCount = peopleCount + 1 end
    for _ in pairs(store.registryVehicles) do vehicleCount = vehicleCount + 1 end
    -- Vehicle owners are remembered too, so people can exceed the people batch.
    assertTrue(peopleCount <= ((Config.RememberBatchMax or 48) * 2))
    assertTrue(vehicleCount <= (Config.RememberBatchMax or 48))
    Config.RegistryPeopleMax = 5
    Config.RegistryVehiclesMax = 5
    for i = 1, 12 do
        Remember.Apply(store, {
            people = { { name = 'Cap Person ' .. i } },
            vehicles = { { plate = string.format('CP%04d', i), owner = 'Cap Person ' .. i } },
        }, NOW + i)
    end
    peopleCount, vehicleCount = 0, 0
    for _ in pairs(store.registryPeople) do peopleCount = peopleCount + 1 end
    for _ in pairs(store.registryVehicles) do vehicleCount = vehicleCount + 1 end
    assertTrue(peopleCount <= 5, 'people registry grew past cap: ' .. peopleCount)
    assertTrue(vehicleCount <= 5, 'vehicle registry grew past cap: ' .. vehicleCount)
    Config.RegistryPeopleMax = 400
    Config.RegistryVehiclesMax = 400
end)

print(('\n%d passed, %d failed'):format(passed, failed))
if failed > 0 then
    os.exit(1)
end
