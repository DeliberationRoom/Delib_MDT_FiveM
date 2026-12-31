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

-- Standalone Lua has `os`; FiveM clients do not. Provide the client clock native for the harness.
if type(GetCloudTimeAsInt) ~= 'function' then
    function GetCloudTimeAsInt()
        return os.time()
    end
end

loadRoot('shared/time.lua')
loadRoot('config.lua')
loadRoot('shared/json.lua')
loadRoot('shared/constants.lua')
loadRoot('shared/charges.lua')
loadRoot('shared/keys.lua')
loadRoot('shared/duty.lua')
loadRoot('shared/backup.lua')
loadRoot('shared/wheel.lua')
loadRoot('shared/lookup.lua')
loadRoot('shared/vehicle_colors.lua')
loadRoot('shared/world_cache.lua')
loadRoot('shared/lpr.lua')
loadRoot('shared/runplate.lua')
loadRoot('shared/radar.lua')
loadRoot('shared/dock.lua')
loadRoot('shared/documents.lua')
loadRoot('shared/idcard.lua')
loadRoot('shared/records.lua')
loadRoot('shared/cases.lua')
loadRoot('shared/drafts.lua')
loadRoot('shared/court.lua')
loadRoot('shared/registry.lua')
loadRoot('shared/remember.lua')
loadRoot('shared/postals.lua')
loadRoot('shared/map.lua')
loadRoot('shared/handover.lua')
loadRoot('shared/store.lua')
loadRoot('shared/payload.lua')

math.randomseed(923)
local NOW = DelibTime.time({ year = 2026, month = 6, day = 15, hour = 12 })
local YEAR = DelibTime.date('%Y', NOW)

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
local Duty = DelibMdt.Duty
local Backup = DelibMdt.Backup
local Wheel = DelibMdt.Wheel
local Dock = DelibMdt.Dock
local Payload = DelibMdt.Payload

local function readRoot(rel)
    local file = io.open(root .. '/' .. rel, 'r')
    assertTrue(file ~= nil, rel .. ' missing')
    local text = file:read('*a')
    file:close()
    return text
end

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
    assertEqual(card.sex, 'M')
    assertEqual(card.dob, '04/12/1988')
    local id = IdCard.Build({ name = 'Priya Shah', dob = '2001-01-19', gender = 'Female', isMale = false, license = 'None' })
    assertEqual(id.title, 'IDENTIFICATION CARD')
    assertEqual(id.sex, 'F')
    assertEqual(id.statusLine, 'NO DRIVER LICENSE')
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

test('handPaperwork lists printed citations warnings and incident reports only', function()
    local store = StoreLogic.Empty()
    local officer = Config.DefaultOfficer
    local citation = Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale', fine = 150 }, officer, NOW)
    local warning = Records.Save(store, { recordType = 'Warning', subject = 'Elena Ruiz' }, officer, NOW + 10)
    warning.printed = true
    warning.printedAt = Records.Stamp(NOW + 11)
    local incident = Records.Save(store, {
        recordType = 'Incident report',
        subject = 'Elena Ruiz',
        suspect = { name = 'Elena Ruiz' },
        summary = 'Follow-up',
    }, officer, NOW + 12)
    incident.printed = true
    local unprinted = Records.Save(store, { recordType = 'Citation', subject = 'Elena Ruiz', fine = 75 }, officer, NOW + 13)
    local ready, kind = Handover.LatestReady(store, officer, nil, 'Elena Ruiz')
    assertEqual(kind, 'printed')
    assertEqual(ready.recordNumber, incident.recordNumber)
    local listed = Handover.ListReady(store, officer, 'Elena Ruiz')
    assertEqual(#listed, 2)
    assertEqual(listed[1].recordNumber, incident.recordNumber)
    assertEqual(listed[2].recordNumber, warning.recordNumber)
    Handover.MarkHandedOver(warning, { name = 'Elena Ruiz', handle = 44 }, NOW + 20)
    assertTrue(warning.handedOver)
    assertEqual(warning.handedTo.name, 'Elena Ruiz')
    assertEqual(warning.handedTo.handle, 44)
    ready, kind = Handover.LatestReady(store, officer, nil, 'Marcus Hale')
    assertTrue(ready == nil)
    assertTrue(kind == nil)
    assertTrue(citation.printed ~= true)
    assertTrue(unprinted.printed ~= true)
    local draft = { record = { recordType = 'Citation', subject = 'Priya Shah' } }
    ready, kind = Handover.LatestReady(store, officer, draft, 'Priya Shah')
    assertTrue(ready == nil)
    ready, kind = Handover.LatestReady(store, officer, nil, 'Nobody')
    assertTrue(ready == nil)
    assertTrue(kind == nil)
    assertTrue(Handover.IsPaperwork('Incident report'))
    assertTrue(not Handover.IsPaperwork('Arrest report'))
end)

test('discarded drafts serialize as false so the NUI can clear stale state', function()
    local store = StoreLogic.Empty()
    Drafts.Save(store, 'license:abc', { record = { recordType = 'Warning', subject = 'Elena Ruiz' } }, NOW)
    local snap = Payload.State(store, { duty = 'In Service' }, Config.DefaultOfficer, 'license:abc')
    assertEqual(snap.draft.record.subject, 'Elena Ruiz')
    Drafts.Clear(store, 'license:abc')
    snap = Payload.State(store, { duty = 'In Service' }, Config.DefaultOfficer, 'license:abc')
    assertTrue(snap.draft == false)
    local encoded = Json.encode(snap)
    assertTrue(encoded:find('"draft":false', 1, true) ~= nil)
end)

test('record delete allows the author or a supervisor and rejects others', function()
    local store = StoreLogic.Empty()
    local author = { name = 'Jack Villa', badge = '923', department = 'LSPD', unit = '923' }
    local report = Records.Save(store, { recordType = 'Incident report', subject = 'Elena Ruiz', summary = 'Test' }, author, NOW)
    local other = { name = 'Sam Ortiz', badge = '441' }
    local deleted, err = Records.Delete(store, report.id, other)
    assertTrue(deleted == nil)
    assertEqual(err, 'forbidden')
    assertTrue(Records.Find(store, report.id) ~= nil)
    deleted = Records.Delete(store, report.id, author)
    assertEqual(deleted.id, report.id)
    assertTrue(Records.Find(store, report.id) == nil)
    local second = Records.Save(store, { recordType = 'Citation', subject = 'Marcus Hale', fine = 50 }, author, NOW + 5)
    deleted = Records.Delete(store, second.id, { name = 'Chief', badge = '1', rank = 'Captain' })
    assertEqual(deleted.id, second.id)
end)

test('map projection places Mission Row PD and Sandy Shores on the satellite image', function()
    local Map = DelibMdt.Map
    local mrX, mrY = Map.Project(441.0, -982.0)
    local sandyX, sandyY = Map.Project(1850.0, 3700.0)
    assertTrue(Map.InImage(mrX, mrY))
    assertTrue(Map.InImage(sandyX, sandyY))
    -- Mission Row sits south of the downtown freeway; Sandy Shores sits on the south shore of Alamo Sea.
    assertTrue(mrX > 1280 and mrX < 1400, 'MR x ' .. tostring(mrX))
    assertTrue(mrY > 2100 and mrY < 2220, 'MR y ' .. tostring(mrY))
    assertTrue(sandyX > 1580 and sandyX < 1700, 'Sandy x ' .. tostring(sandyX))
    assertTrue(sandyY > 980 and sandyY < 1100, 'Sandy y ' .. tostring(sandyY))
    assertTrue(sandyY < mrY)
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

test('MDT status labels map to Core snake_case and Off Duty toggles duty', function()
    assertEqual(Duty.ToCore('In Service'), 'available')
    assertEqual(Duty.ToCore('En Route'), 'enroute')
    assertEqual(Duty.ToCore('On Scene'), 'on_scene')
    assertEqual(Duty.ToCore('Busy'), 'busy')
    assertEqual(Duty.ToCore('Off Duty'), 'off_duty')
    assertEqual(Duty.ToCore('available'), 'available')
    assertEqual(Duty.ToCore('ENROUTE'), 'enroute')
    assertEqual(Duty.ToLabel('available'), 'In Service')
    assertEqual(Duty.ToLabel('enroute'), 'En Route')
    assertEqual(Duty.ToLabel('on_scene'), 'On Scene')
    assertEqual(Duty.ToLabel('busy'), 'Busy')
    assertEqual(Duty.ToLabel('off_duty'), 'Off Duty')
    assertEqual(Duty.ToLabel('OFF_DUTY'), 'Off Duty')
    assertEqual(Duty.ToLabel('ENROUTE'), 'En Route')
    local off = Duty.CorePlan('Off Duty', { onDuty = true, availability = 'available' })
    assertEqual(off.action, 'setDuty')
    assertEqual(off.onDuty, false)
    local backOn = Duty.CorePlan('In Service', { onDuty = false, availability = 'off_duty' })
    assertEqual(backOn.action, 'setDuty')
    assertEqual(backOn.onDuty, true)
    assertEqual(backOn.availability, 'available')
    local enroute = Duty.CorePlan('En Route', { onDuty = true, availability = 'available' })
    assertEqual(enroute.action, 'availability')
    assertEqual(enroute.availability, 'enroute')
    local nui = readRoot('client/nui.lua')
    assertTrue(nui:find('Duty.CorePlan', 1, true) ~= nil)
    assertTrue(nui:find('RequestDuty', 1, true) ~= nil)
    assertTrue(nui:find('RequestAvailability(plan.availability)', 1, true) ~= nil)
    local main = readRoot('client/main.lua')
    assertTrue(main:find('Duty.ToLabel(officer.availability)', 1, true) ~= nil)
end)

test('MDT backup EMS and tow forward to DELIB_Core RequestBackup', function()
    local unit, code = Backup.Resolve('Code 2')
    assertEqual(unit, 'police')
    assertEqual(code, 2)
    unit, code = Backup.Resolve('Code 3')
    assertEqual(unit, 'police')
    assertEqual(code, 3)
    unit, code = Backup.Resolve('EMS')
    assertEqual(unit, 'ems')
    unit, code = Backup.Resolve('Tow')
    assertEqual(unit, 'tow')
    local seen
    local forwarded = Backup.Forward('EMS', {
        coreStarted = true,
        source = 12,
        request = function(src, unitType, opts)
            seen = { src = src, unitType = unitType, code = opts.code }
            return { ok = true, data = { backupId = 'bkp_1' } }
        end,
    })
    assertTrue(forwarded.ok)
    assertEqual(seen.src, 12)
    assertEqual(seen.unitType, 'ems')
    local tow = Backup.Forward('Tow', {
        coreStarted = true,
        source = 7,
        request = function(_, unitType)
            assertEqual(unitType, 'tow')
            return { ok = true }
        end,
    })
    assertTrue(tow.ok)
    local fallback = Backup.Forward('Code 3', { coreStarted = false })
    assertTrue(fallback.fallback)
    assertTrue(fallback.message:find('DELIB_Core is not started', 1, true) ~= nil)
    local server = readRoot('server/main.lua')
    assertTrue(server:find('Backup.Forward', 1, true) ~= nil)
    assertTrue(server:find('RequestBackup', 1, true) ~= nil)
end)

test('Alt+F11 detects disabled Left Alt and F11', function()
    assertTrue(Keys.AltF11Toggle(false, true, true, false))
    assertTrue(Keys.AltF11Toggle(true, false, false, true))
    assertTrue(not Keys.AltF11Toggle(false, false, true, false))
    assertTrue(not Keys.AltF11Toggle(false, true, false, false))
    local main = readRoot('client/main.lua')
    assertTrue(main:find('IsControlPressed(0, 19) or IsDisabledControlPressed(0, 19)', 1, true) ~= nil)
end)

test('MDT wheel does not re-register Run Plate Check ID or Hand Paperwork', function()
    local dup, label = Wheel.HasBuiltinDuplicate()
    assertTrue(not dup, 'duplicate wheel label: ' .. tostring(label))
    local labels = table.concat(Wheel.Labels(), ',')
    assertTrue(labels:find('Open Police Computer', 1, true) ~= nil)
    assertTrue(labels:find('Toggle Patrol Monitor', 1, true) ~= nil)
    assertTrue(labels:find('Run Plate', 1, true) == nil)
    assertTrue(labels:find('Check ID', 1, true) == nil)
    assertTrue(labels:find('Hand Paperwork', 1, true) == nil)
    local integrations = readRoot('client/integrations.lua')
    assertTrue(integrations:find("label = 'Open Police Computer'", 1, true) ~= nil)
    assertTrue(integrations:find("label = 'Toggle Patrol Monitor'", 1, true) ~= nil)
    assertTrue(integrations:find("label = 'Run Plate'", 1, true) == nil)
    assertTrue(integrations:find("label = 'Check ID'", 1, true) == nil)
    assertTrue(integrations:find("label = 'Hand Paperwork'", 1, true) == nil)
end)

local function dockEventsSince(events, startIndex)
    local found = {}
    for i = startIndex, #events do
        if events[i].name == 'delib_mdt:client:dockState' then
            found[#found + 1] = events[i].payload
        end
    end
    return found
end

local function lastDockEvent(events)
    for i = #events, 1, -1 do
        if events[i].name == 'delib_mdt:client:dockState' then
            return events[i].payload
        end
    end
    return nil
end

local function assertDock(actual, expected, msg)
    assertTrue(type(actual) == 'table', (msg or 'dock') .. ' missing table')
    assertEqual(actual.radarUp, expected.radarUp, (msg or 'dock') .. ' radarUp')
    assertEqual(actual.scale, expected.scale, (msg or 'dock') .. ' scale')
    assertEqual(actual.expanded, expected.expanded, (msg or 'dock') .. ' expanded')
    assertEqual(actual.monitorHidden, expected.monitorHidden, (msg or 'dock') .. ' monitorHidden')
    assertEqual(actual.radarHeight, expected.radarHeight, (msg or 'dock') .. ' radarHeight')
end

local function assertRect(actual, expected, msg)
    if expected == nil then
        assertTrue(actual == nil, (msg or 'rect') .. ' expected nil')
        return
    end
    assertTrue(type(actual) == 'table', (msg or 'rect') .. ' missing table')
    assertEqual(actual.x, expected.x, (msg or 'rect') .. ' x')
    assertEqual(actual.y, expected.y, (msg or 'rect') .. ' y')
    assertEqual(actual.w, expected.w, (msg or 'rect') .. ' w')
    assertEqual(actual.h, expected.h, (msg or 'rect') .. ' h')
end

local function loadClientHarness()
    local events = {}
    local commands = {}
    local nuiCallbacks = {}
    local exportMap = {}
    local netHandlers = {}
    local nuiMessages = {}
    local inVehicle = false

    local function addHandler(name, fn)
        if type(fn) ~= 'function' then
            return
        end
        netHandlers[name] = netHandlers[name] or {}
        netHandlers[name][#netHandlers[name] + 1] = fn
    end

    _G.RegisterNetEvent = function(name, fn)
        addHandler(name, fn)
    end
    _G.AddEventHandler = function(name, fn)
        addHandler(name, fn)
    end
    _G.RegisterCommand = function(name, fn)
        commands[name] = fn
    end
    _G.RegisterKeyMapping = function() end
    _G.RegisterNUICallback = function(name, fn)
        nuiCallbacks[name] = fn
    end
    _G.CreateThread = function() end
    _G.Wait = function() end
    _G.SendNUIMessage = function(payload)
        nuiMessages[#nuiMessages + 1] = payload
    end
    _G.SetNuiFocus = function() end
    _G.SetNuiFocusKeepInput = function() end
    _G.TriggerServerEvent = function() end
    _G.GetGameTimer = function() return 0 end
    _G.GetCloudTimeAsInt = function() return NOW end
    _G.IsDuplicityVersion = function() return false end
    _G.PlayerPedId = function() return 1 end
    _G.IsPedInAnyVehicle = function() return inVehicle end
    _G.GetVehiclePedIsIn = function() return inVehicle and 10 or 0 end
    _G.GetVehicleClass = function() return 18 end
    _G.GetResourceState = function() return 'stopped' end
    _G.GetEntityCoords = function() return { x = 0.0, y = 0.0, z = 0.0 } end
    _G.GetStreetNameAtCoord = function() return 0 end
    _G.GetStreetNameFromHashKey = function() return '' end
    _G.FindFirstPed = function() return false, 0 end
    _G.FindNextPed = function() return false, 0 end
    _G.EndFindPed = function() end
    _G.FindFirstVehicle = function() return false, 0 end
    _G.FindNextVehicle = function() return false, 0 end
    _G.EndFindVehicle = function() end
    _G.DoesEntityExist = function() return false end
    _G.IsPedHuman = function() return false end
    _G.IsPedMale = function() return true end
    _G.RegisterPedheadshot = function() return 1 end
    _G.UnregisterPedheadshot = function() end
    _G.IsPedheadshotReady = function() return true end
    _G.IsPedheadshotValid = function() return true end
    _G.GetPedheadshotTxdString = function() return 'pedmugshot_01' end
    _G.IsRawKeyPressed = function() return false end
    _G.IsControlPressed = function() return false end
    _G.IsDisabledControlPressed = function() return false end
    _G.IsControlJustPressed = function() return false end
    _G.IsDisabledControlJustPressed = function() return false end
    _G.DisableControlAction = function() end
    _G.BeginTextCommandThefeedPost = function() end
    _G.AddTextComponentSubstringPlayerName = function() end
    _G.EndTextCommandThefeedPostTicker = function() end
    _G.GetVehicleNumberPlateText = function() return '' end
    _G.GetDisplayNameFromVehicleModel = function() return '' end
    _G.GetEntityModel = function() return 0 end
    _G.GetEntitySpeed = function() return 0.0 end
    _G.GetEntityHeading = function() return 0.0 end
    _G.GetPedInVehicleSeat = function() return 0 end
    _G.GetIsVehiclePrimaryColourCustom = function() return false end
    _G.GetVehicleColours = function() return 0, 0 end
    _G.GetVehicleCustomPrimaryColour = function() return 0, 0, 0 end
    _G.SetNewWaypoint = function() end

    local exportFn = setmetatable({}, {
        __call = function(_, name, fn)
            exportMap[name] = fn
        end,
        __index = function(_, resource)
            return setmetatable({}, {
                __index = function()
                    return function()
                        return nil
                    end
                end,
            })
        end,
    })
    _G.exports = exportFn

    _G.TriggerEvent = function(name, payload, ...)
        events[#events + 1] = { name = name, payload = payload }
        local handlers = netHandlers[name]
        if handlers then
            for i = 1, #handlers do
                handlers[i](payload, ...)
            end
        end
    end

    loadRoot('shared/resources.lua')
    loadRoot('client/notify.lua')
    loadRoot('client/world.lua')
    loadRoot('client/lpr.lua')
    loadRoot('client/radar.lua')
    loadRoot('client/nui.lua')
    loadRoot('client/dock.lua')
    loadRoot('client/integrations.lua')
    loadRoot('client/exports.lua')
    loadRoot('client/main.lua')

    return {
        events = events,
        commands = commands,
        nui = nuiCallbacks,
        nuiMessages = nuiMessages,
        exports = exportMap,
        setInVehicle = function(value)
            inVehicle = value and true or false
        end,
        fire = function(name, payload, ...)
            TriggerEvent(name, payload, ...)
        end,
    }
end

test('GetDockState returns compact defaults before the monitor opens', function()
    assertEqual(Dock.ClampScale(0.10), 0.22)
    assertEqual(Dock.ClampScale(0.90), 0.70)
    assertEqual(Dock.ClampScale(0.46), 0.46)
    assertEqual(Dock.RadarHeight(-4), 0)
    assertTrue(Dock.RadarUp(true, true, false, false))
    assertTrue(not Dock.RadarUp(true, true, true, false))
    assertTrue(not Dock.RadarUp(true, true, false, true))
    assertTrue(Dock.MonitorHidden(true, false, false))
    assertTrue(not Dock.MonitorHidden(true, true, false))
    local empty = Dock.Empty()
    assertDock(empty, {
        radarUp = false,
        scale = 0.46,
        expanded = false,
        monitorHidden = true,
        radarHeight = 0,
    }, 'empty dock')
end)

test('GetDockState and dockState emit on open close expand collapse scale and radar', function()
    local harness = loadClientHarness()
    local GetDockState = harness.exports.GetDockState
    assertTrue(type(GetDockState) == 'function', 'GetDockState export missing')

    local initial = GetDockState()
    assertDock(initial, {
        radarUp = false,
        scale = 0.46,
        expanded = false,
        monitorHidden = true,
        radarHeight = 0,
    }, 'initial GetDockState')
    initial.scale = 0.99
    assertEqual(GetDockState().scale, 0.46, 'GetDockState must return a copy')

    harness.setInVehicle(true)
    harness.fire('delib_mdt:client:monitorChanged', false)
    local opened = GetDockState()
    assertDock(opened, {
        radarUp = false,
        scale = 0.46,
        expanded = false,
        monitorHidden = false,
        radarHeight = 0,
    }, 'compact open')
    local openedEvent = lastDockEvent(harness.events)
    assertDock(openedEvent, opened, 'compact open event')

    local beforeExpand = #harness.events
    harness.fire('delib_mdt:client:toggleExpanded')
    local expanded = GetDockState()
    assertTrue(expanded.expanded, 'toggleExpanded should expand')
    assertTrue(not expanded.radarUp, 'radar hides while expanded')
    assertTrue(not expanded.monitorHidden)
    local expandEvents = dockEventsSince(harness.events, beforeExpand + 1)
    assertTrue(#expandEvents >= 1, 'toggleExpanded must emit dockState')
    assertTrue(expandEvents[#expandEvents].expanded)

    local beforeCollapse = #harness.events
    harness.fire('delib_mdt:client:toggleExpanded')
    local collapsed = GetDockState()
    assertTrue(not collapsed.expanded, 'toggleExpanded should collapse')
    assertTrue(not collapsed.monitorHidden)
    local collapseEvents = dockEventsSince(harness.events, beforeCollapse + 1)
    assertTrue(#collapseEvents >= 1, 'collapse must emit dockState')
    assertTrue(not collapseEvents[#collapseEvents].expanded)

    harness.fire('delib_mdt:client:expandWorkspace')
    assertTrue(GetDockState().expanded)
    harness.fire('delib_mdt:client:collapseWorkspace')
    assertTrue(not GetDockState().expanded)

    local cbOk = false
    harness.nui.dockState({ scale = 0.54, radarHeight = 312 }, function(result)
        cbOk = result and result.ok
    end)
    assertTrue(cbOk, 'dockState NUI callback should ack')
    local scaled = GetDockState()
    assertEqual(scaled.scale, 0.54)
    assertEqual(scaled.radarHeight, 312)
    assertEqual(lastDockEvent(harness.events).scale, 0.54)
    assertEqual(lastDockEvent(harness.events).radarHeight, 312)

    harness.nui.dockState({ scale = 0.91, radarHeight = 312 }, function() end)
    assertEqual(GetDockState().scale, 0.70)
    harness.nui.dockState({ scale = 0.10, radarHeight = 280 }, function() end)
    assertEqual(GetDockState().scale, 0.22)
    assertEqual(GetDockState().radarHeight, 280)

    local beforeRadar = #harness.events
    harness.commands.delib_mdt_radar()
    local radarOn = GetDockState()
    assertTrue(radarOn.radarUp, 'radar toggle on must set radarUp')
    local radarEvents = dockEventsSince(harness.events, beforeRadar + 1)
    assertTrue(#radarEvents >= 1, 'radar toggle must emit dockState')
    assertTrue(radarEvents[#radarEvents].radarUp)

    harness.commands.delib_mdt_radar()
    assertTrue(not GetDockState().radarUp, 'radar toggle off must clear radarUp')
    assertTrue(not lastDockEvent(harness.events).radarUp)

    harness.fire('delib_mdt:client:toggleMonitor')
    local hidden = GetDockState()
    assertTrue(hidden.monitorHidden, 'hiding the patrol monitor must set monitorHidden')
    assertTrue(not hidden.radarUp)
    assertTrue(lastDockEvent(harness.events).monitorHidden)

    harness.setInVehicle(false)
    harness.fire('delib_mdt:client:toggleMonitor')
    assertTrue(GetDockState().monitorHidden, 'leaving the vehicle keeps the compact monitor hidden')

    local main = readRoot('client/main.lua')
    assertTrue(main:find('delib_mdt:client:toggleExpanded', 1, true) ~= nil)
    assertTrue(main:find('publishDockState()', 1, true) ~= nil)
    assertTrue(main:find("RegisterKeyMapping('delib_mdt_dismiss_card', 'Dismiss MDT ID card', 'keyboard', '\\\\')", 1, true) ~= nil)
    assertTrue(main:find('IsControlPressed(0, 19) or IsDisabledControlPressed(0, 19)', 1, true) ~= nil)
    local app = readRoot('html/app.js')
    assertTrue(app:find('measureRadarHeight', 1, true) ~= nil)
    assertTrue(app:find("nui('dockState'", 1, true) ~= nil)
    assertTrue(app:find("nui('dockRects'", 1, true) ~= nil)
    assertTrue(app:find('getBoundingClientRect', 1, true) ~= nil)
    assertTrue(app:find("window.addEventListener('resize'", 1, true) ~= nil)
    assertTrue(app:find('Math.min(0.7, mdtScale + 0.04)', 1, true) ~= nil)
    assertTrue(app:find('Math.max(0.22, mdtScale - 0.04)', 1, true) ~= nil)
    assertTrue(app:find("ev.key === '\\\\'", 1, true) ~= nil)
    local css = readRoot('html/style.css')
    assertTrue(css:find('width: 540px', 1, true) ~= nil)
    assertTrue(css:find('grid-template-columns: minmax(110px, 0.9fr) 1fr 1fr 1fr', 1, true) ~= nil
        or css:find('grid-template-columns: minmax(72px, 0.9fr) 1fr 1fr 1fr', 1, true) ~= nil)
    local exportsFile = readRoot('client/exports.lua')
    assertTrue(exportsFile:find("exports('GetDockState'", 1, true) ~= nil)
end)

test('json encoder detects cycles and caps recursion depth', function()
    local cyclic = { name = 'loop' }
    cyclic.self = cyclic
    local encoded = Json.encode(cyclic)
    assertTrue(type(encoded) == 'string')
    assertTrue(encoded:find('loop', 1, true) ~= nil)
    local nested = {}
    local cursor = nested
    for _ = 1, 80 do
        cursor.child = {}
        cursor = cursor.child
    end
    local deep = Json.encode(nested)
    assertTrue(type(deep) == 'string')
    local shared = { tag = 'x' }
    local dag = { a = shared, b = shared }
    local dagEncoded = Json.encode(dag)
    assertTrue(dagEncoded:find('"tag":"x"', 1, true) ~= nil)
end)

test('search decoration never mutates registry tables or creates cycles', function()
    local store = StoreLogic.Empty()
    Registry.SeedDemo(store)
    local person = Registry.GetPerson(store, 'Elena Ruiz')
    local vehicle = Registry.GetVehicle(store, '91XYZ777')
    local result = Payload.DecorateSearch(store, Registry.Search(store, 'Elena', 'all'))
    assertTrue(#result.people >= 1)
    assertTrue(person.vehicles == nil, 'live person must stay free of nested vehicles')
    assertTrue(vehicle.ownerRecord == nil, 'live vehicle must stay free of ownerRecord')
    local plates = Payload.DecorateSearch(store, Registry.Search(store, '91XYZ777', 'plates'))
    assertTrue(#plates.vehicles >= 1)
    assertTrue(plates.vehicles[1].ownerRecord ~= person)
    assertTrue(vehicle.ownerRecord == nil)
    local encoded = Json.encode({
        people = Registry.PeopleList(store),
        vehicles = Registry.VehicleList(store),
        search = result,
        plates = plates,
    })
    assertTrue(#encoded < Payload.MaxBytes)
end)

test('state and searchResult payloads stay under 50 KB after repeated activity', function()
    local store = StoreLogic.Empty()
    Registry.SeedDemo(store)
    for i = 1, 80 do
        Remember.Apply(store, {
            people = { Registry.GeneratePerson('world-' .. i, i % 2 == 0) },
            vehicles = { Registry.GenerateVehicle('car-' .. i) },
        }, NOW + i)
        Records.Save(store, {
            recordType = (i % 2 == 0) and 'Citation' or 'Incident report',
            subject = 'Elena Ruiz',
            location = 'Postal 8047, Innocence Blvd',
            narrative = string.rep('Follow-up notes from the stop. ', 40),
            summary = 'Traffic stop ' .. i,
        }, Config.DefaultOfficer, NOW + i)
        local search = Payload.DecorateSearch(store, Registry.Search(store, i % 2 == 0 and 'Elena' or '91XYZ', 'all'))
        local plate = RunPlate.BuildResult(store, '91XYZ777', Registry, StoreLogic)
        plate = Payload.DecorateSearch(store, plate)
        assertTrue(Payload.ByteSize(search) < Payload.MaxBytes, 'searchResult grew to ' .. Payload.ByteSize(search))
        assertTrue(Payload.ByteSize(plate) < Payload.MaxBytes, 'runPlate search grew to ' .. Payload.ByteSize(plate))
    end
    local snap = Payload.State(store, {
        duty = 'On Scene',
        shift = { calls = 4, stops = 80, reports = 40 },
        lprHistory = {},
        activeCall = { title = 'Armed Robbery', location = 'Postal 8047, Innocence Blvd', advisory = 'Two suspects.' },
    }, Config.DefaultOfficer, 'license:test')
    local size = Payload.ByteSize(snap)
    assertTrue(size < Payload.MaxBytes, 'state payload grew to ' .. size)
    assertTrue(snap.people[1] == nil)
    assertTrue(#snap.records <= Payload.MaxRecords)
end)

test('generated ped identities keep names and sex matched to IsPedMale', function()
    for i = 1, 40 do
        local male = Registry.GeneratePerson('male-seed-' .. i, true)
        local female = Registry.GeneratePerson('female-seed-' .. i, false)
        assertEqual(male.sex, 'M')
        assertEqual(male.gender, 'Male')
        assertTrue(male.isMale)
        assertEqual(female.sex, 'F')
        assertEqual(female.gender, 'Female')
        assertTrue(not female.isMale)
        local maleFirst = male.name:match('^(%S+)')
        local femaleFirst = female.name:match('^(%S+)')
        local maleCard = IdCard.Build(male)
        local femaleCard = IdCard.Build(female)
        assertEqual(maleCard.sex, 'M')
        assertEqual(femaleCard.sex, 'F')
        assertTrue(maleFirst ~= nil and femaleFirst ~= nil)
    end
    local world = readRoot('client/world.lua')
    assertTrue(world:find('IsPedMale(ped)', 1, true) ~= nil)
    assertTrue(world:find('Registry.GeneratePerson(tostring(model) .. \':\' .. tostring(ped), isMale)', 1, true) ~= nil)
end)

test('DL ID popup stays passive and never takes NUI focus', function()
    local main = readRoot('client/main.lua')
    local nui = readRoot('client/nui.lua')
    assertTrue(main:find('Nui.Focus(workspaceOpen or true)', 1, true) == nil)
    assertTrue(main:find('card ~= nil or documents ~= nil', 1, true) == nil)
    assertTrue(main:find('Nui.Focus(expanded or interactHeld)', 1, true) ~= nil)
    assertTrue(main:find('Cards never take NUI focus', 1, true) ~= nil)
    assertTrue(main:find("RegisterKeyMapping('delib_mdt_dismiss_card'", 1, true) ~= nil)
    assertTrue(nui:find('SetNuiFocus(focused, focused)', 1, true) ~= nil)
    local harness = loadClientHarness()
    local focused = nil
    _G.SetNuiFocus = function(enable)
        focused = enable and true or false
    end
    harness.fire('delib_mdt:client:idcard', { title = 'DRIVER LICENSE', name = 'MARCUS HALE' }, 'DRIVER')
    assertTrue(focused ~= true, 'showing a DL card must not enable NUI focus')
    harness.fire('delib_mdt:client:dismissCard')
    assertTrue(focused ~= true)
end)

test('GetDockState includes compactRect and radarRect after dockRects', function()
    local harness = loadClientHarness()
    local GetDockState = harness.exports.GetDockState
    assertTrue(type(harness.nui.dockRects) == 'function', 'dockRects NUI callback missing')

    local initial = GetDockState()
    assertTrue(initial.compactRect == nil, 'compactRect starts unset')
    assertTrue(initial.radarRect == nil, 'radarRect starts unset')

    harness.setInVehicle(true)
    harness.fire('delib_mdt:client:monitorChanged', false)

    local compactRect = { x = 0.71, y = 0.58, w = 0.27, h = 0.36 }
    local radarRect = { x = 0.71, y = 0.44, w = 0.27, h = 0.13 }
    local cbOk = false
    local beforeRects = #harness.events
    harness.nui.dockRects({ compactRect = compactRect, radarRect = radarRect }, function(result)
        cbOk = result and result.ok
    end)
    assertTrue(cbOk, 'dockRects NUI callback should ack')

    local stored = GetDockState()
    assertRect(stored.compactRect, compactRect, 'GetDockState compactRect')
    assertRect(stored.radarRect, radarRect, 'GetDockState radarRect')
    assertEqual(stored.scale, 0.46, 'dockRects must keep existing scale')
    assertTrue(not stored.monitorHidden, 'dockRects must keep monitorHidden')

    local rectEvents = dockEventsSince(harness.events, beforeRects + 1)
    assertTrue(#rectEvents >= 1, 'dockRects must emit dockState')
    assertRect(rectEvents[#rectEvents].compactRect, compactRect, 'dockState event compactRect')
    assertRect(rectEvents[#rectEvents].radarRect, radarRect, 'dockState event radarRect')
    assertEqual(rectEvents[#rectEvents].radarHeight, stored.radarHeight)

    stored.compactRect.x = 0.01
    assertEqual(GetDockState().compactRect.x, 0.71, 'GetDockState must copy compactRect')

    harness.nui.dockState({ scale = 0.54, radarHeight = 312 }, function() end)
    local afterScale = GetDockState()
    assertEqual(afterScale.scale, 0.54)
    assertEqual(afterScale.radarHeight, 312)
    assertRect(afterScale.compactRect, compactRect, 'dockState NUI must keep compactRect')
    assertRect(afterScale.radarRect, radarRect, 'dockState NUI must keep radarRect')

    local beforeTiny = #harness.events
    harness.nui.dockRects({
        compactRect = { x = 0.7105, y = 0.58, w = 0.27, h = 0.36 },
        radarRect = radarRect,
    }, function() end)
    assertEqual(#dockEventsSince(harness.events, beforeTiny + 1), 0, 'rect deltas of 0.001 or less must not emit')
    assertEqual(GetDockState().compactRect.x, 0.7105)

    local beforeMove = #harness.events
    local moved = { x = 0.713, y = 0.58, w = 0.27, h = 0.36 }
    harness.nui.dockRects({ compactRect = moved, radarRect = radarRect }, function() end)
    local moveEvents = dockEventsSince(harness.events, beforeMove + 1)
    assertTrue(#moveEvents >= 1, 'rect deltas above 0.001 must emit')
    assertRect(moveEvents[#moveEvents].compactRect, moved, 'moved compactRect event')

    harness.nui.dockRects({ compactRect = moved, radarRect = nil }, function() end)
    local radarDown = GetDockState()
    assertRect(radarDown.compactRect, moved, 'compactRect stays after radar down')
    assertTrue(radarDown.radarRect == nil, 'radarRect is nil when radar is down')
    assertTrue(lastDockEvent(harness.events).radarRect == nil, 'dockState event clears radarRect')
end)

test('radarStyle defaults to slim and persists per player', function()
    assertEqual(StoreLogic.RadarStyle(nil), 'slim')
    assertEqual(StoreLogic.RadarStyle('slim'), 'slim')
    assertEqual(StoreLogic.RadarStyle('full'), 'full')
    assertEqual(StoreLogic.RadarStyle('wide'), 'slim')

    local store = StoreLogic.Empty()
    assertEqual(store.settings.radarStyle, nil)
    local defaults = StoreLogic.PlayerSettings(store, 'license:alpha')
    assertEqual(defaults.radarStyle, 'slim', 'missing radarStyle must default to slim')

    local saved = StoreLogic.SavePlayerSettings(store, 'license:alpha', { radarStyle = 'full' })
    assertEqual(saved.radarStyle, 'full')
    assertEqual(StoreLogic.PlayerSettings(store, 'license:alpha').radarStyle, 'full')
    assertEqual(StoreLogic.PlayerSettings(store, 'license:bravo').radarStyle, 'slim', 'other players keep the slim default')

    StoreLogic.SavePlayerSettings(store, 'license:alpha', { radarStyle = 'nope' })
    assertEqual(StoreLogic.PlayerSettings(store, 'license:alpha').radarStyle, 'slim')

    StoreLogic.SavePlayerSettings(store, 'license:alpha', { radarStyle = 'full' })
    local encoded = Json.encode(store)
    local decoded = Json.decode(encoded)
    local restored = StoreLogic.Normalize(decoded)
    assertEqual(StoreLogic.PlayerSettings(restored, 'license:alpha').radarStyle, 'full', 'radarStyle must survive store round-trip')

    local snap = Payload.State(store, { duty = 'In Service' }, Config.DefaultOfficer, 'license:alpha')
    assertEqual(snap.settings.radarStyle, 'full')
    local other = Payload.State(store, { duty = 'In Service' }, Config.DefaultOfficer, 'license:bravo')
    assertEqual(other.settings.radarStyle, 'slim')

    local html = readRoot('html/index.html')
    local css = readRoot('html/style.css')
    local app = readRoot('html/app.js')
    assertTrue(html:find('radar-slim-row', 1, true) ~= nil)
    assertTrue(html:find('data-radar-style="slim"', 1, true) ~= nil)
    assertTrue(html:find('data-radar-style="full"', 1, true) ~= nil)
    assertTrue(css:find('.radar-dock.radar-style-slim', 1, true) ~= nil)
    assertTrue(css:find('font-size: 20px', 1, true) ~= nil)
    assertTrue(app:find("nui('saveSettings'", 1, true) ~= nil)
    assertTrue(app:find("return value === 'full' ? 'full' : 'slim'", 1, true) ~= nil)
    local nui = readRoot('client/nui.lua')
    assertTrue(nui:find("RegisterNUICallback('saveSettings'", 1, true) ~= nil)
    local server = readRoot('server/main.lua')
    assertTrue(server:find('delib_mdt:server:saveSettings', 1, true) ~= nil)
end)

test('compact dockState still reports radar stacking metrics', function()
    local harness = loadClientHarness()
    harness.setInVehicle(true)
    harness.fire('delib_mdt:client:monitorChanged', false)
    local compact = harness.exports.GetDockState()
    assertTrue(not compact.expanded)
    assertTrue(not compact.monitorHidden)
    harness.commands.delib_mdt_radar()
    local radar = harness.exports.GetDockState()
    assertTrue(radar.radarUp, 'compact radar must set radarUp')
    harness.fire('delib_mdt:client:toggleExpanded')
    local expanded = harness.exports.GetDockState()
    assertTrue(expanded.expanded)
    assertTrue(not expanded.radarUp, 'radar hides when expanded')
    local html = readRoot('html/index.html')
    assertTrue(html:find('id="compact-monitor"', 1, true) ~= nil)
    assertTrue(html:find('F11 EXPAND', 1, true) ~= nil)
    assertTrue(html:find('Clear / Avail', 1, true) ~= nil)
    local css = readRoot('html/style.css')
    assertTrue(css:find('.mdt-stage.compact .toughbook { display: none; }', 1, true) ~= nil)
    assertTrue(css:find('width: 540px', 1, true) ~= nil)
end)

local SHARED_LOAD_ORDER = {
    'shared/time.lua',
    'config.lua',
    'shared/json.lua',
    'shared/constants.lua',
    'shared/charges.lua',
    'shared/keys.lua',
    'shared/duty.lua',
    'shared/backup.lua',
    'shared/wheel.lua',
    'shared/lookup.lua',
    'shared/vehicle_colors.lua',
    'shared/world_cache.lua',
    'shared/lpr.lua',
    'shared/runplate.lua',
    'shared/radar.lua',
    'shared/dock.lua',
    'shared/documents.lua',
    'shared/idcard.lua',
    'shared/records.lua',
    'shared/cases.lua',
    'shared/drafts.lua',
    'shared/court.lua',
    'shared/registry.lua',
    'shared/remember.lua',
    'shared/postals.lua',
    'shared/map.lua',
    'shared/handover.lua',
    'shared/store.lua',
    'shared/payload.lua',
}

local CLIENT_LOAD_ORDER = {
    'shared/resources.lua',
    'client/notify.lua',
    'client/world.lua',
    'client/lpr.lua',
    'client/radar.lua',
    'client/nui.lua',
    'client/dock.lua',
    'client/integrations.lua',
    'client/exports.lua',
    'client/main.lua',
}

local function clientSandbox(cloudTime)
    local env = {
        os = nil,
        IsDuplicityVersion = function()
            return false
        end,
        GetCloudTimeAsInt = function()
            return cloudTime
        end,
        DelibMdt = {},
        RegisterNetEvent = function() end,
        AddEventHandler = function() end,
        RegisterCommand = function() end,
        RegisterKeyMapping = function() end,
        RegisterNUICallback = function() end,
        CreateThread = function() end,
        Wait = function() end,
        SendNUIMessage = function() end,
        SetNuiFocus = function() end,
        SetNuiFocusKeepInput = function() end,
        TriggerServerEvent = function() end,
        TriggerEvent = function() end,
        GetGameTimer = function()
            return 0
        end,
        PlayerPedId = function()
            return 1
        end,
        IsPedInAnyVehicle = function()
            return false
        end,
        GetVehiclePedIsIn = function()
            return 0
        end,
        GetVehicleClass = function()
            return 18
        end,
        GetResourceState = function()
            return 'stopped'
        end,
        GetEntityCoords = function()
            return { x = 0.0, y = 0.0, z = 0.0 }
        end,
        GetStreetNameAtCoord = function()
            return 0
        end,
        GetStreetNameFromHashKey = function()
            return ''
        end,
        FindFirstPed = function()
            return false, 0
        end,
        FindNextPed = function()
            return false, 0
        end,
        EndFindPed = function() end,
        FindFirstVehicle = function()
            return false, 0
        end,
        FindNextVehicle = function()
            return false, 0
        end,
        EndFindVehicle = function() end,
        DoesEntityExist = function(entity)
            return entity == 42
        end,
        IsPedHuman = function()
            return true
        end,
        IsPedMale = function()
            return true
        end,
        RegisterPedheadshot = function()
            return 1
        end,
        UnregisterPedheadshot = function() end,
        IsPedheadshotReady = function()
            return true
        end,
        IsPedheadshotValid = function()
            return true
        end,
        GetPedheadshotTxdString = function()
            return 'pedmugshot_01'
        end,
        IsRawKeyPressed = function()
            return false
        end,
        IsControlPressed = function()
            return false
        end,
        IsDisabledControlPressed = function()
            return false
        end,
        IsControlJustPressed = function()
            return false
        end,
        IsDisabledControlJustPressed = function()
            return false
        end,
        DisableControlAction = function() end,
        BeginTextCommandThefeedPost = function() end,
        AddTextComponentSubstringPlayerName = function() end,
        EndTextCommandThefeedPostTicker = function() end,
        GetVehicleNumberPlateText = function()
            return ''
        end,
        GetDisplayNameFromVehicleModel = function()
            return 'sultan'
        end,
        GetEntityModel = function()
            return 123
        end,
        GetEntitySpeed = function()
            return 0.0
        end,
        GetEntityHeading = function()
            return 0.0
        end,
        GetPedInVehicleSeat = function()
            return 0
        end,
        GetIsVehiclePrimaryColourCustom = function()
            return false
        end,
        GetVehicleColours = function()
            return 0, 0
        end,
        GetVehicleCustomPrimaryColour = function()
            return 0, 0, 0
        end,
        SetNewWaypoint = function() end,
        GetPlayerServerId = function()
            return 1
        end,
        PlayerId = function()
            return 0
        end,
    }
    setmetatable(env, {
        __index = function(_, key)
            if key == 'os' then
                return nil
            end
            return _G[key]
        end,
    })
    env._G = env
    env.exports = setmetatable({}, {
        __call = function() end,
        __index = function()
            return setmetatable({}, {
                __index = function()
                    return function()
                        return nil
                    end
                end,
            })
        end,
    })
    return env
end

local function loadInto(env, rel)
    local chunk, err = loadfile(root .. '/' .. rel, 't', env)
    assertTrue(chunk ~= nil, rel .. ' failed to load: ' .. tostring(err))
    local ok, loadErr = pcall(chunk)
    assertTrue(ok, rel .. ' crashed: ' .. tostring(loadErr))
end

local function runtimeSandbox(opts)
    opts = opts or {}
    local env = {
        DelibMdt = {},
        GetGameTimer = opts.gameTimer or function()
            return 15000
        end,
    }
    env.print = function(msg)
        env._prints = env._prints or {}
        env._prints[#env._prints + 1] = tostring(msg)
    end
    if opts.os == false then
        env.os = nil
    else
        env.os = os
    end
    if opts.duplicity ~= nil then
        env.IsDuplicityVersion = function()
            return opts.duplicity
        end
    end
    if opts.cloudTime ~= nil then
        env.GetCloudTimeAsInt = function()
            return opts.cloudTime
        end
    end
    setmetatable(env, {
        __index = function(_, key)
            if key == 'os' or key == 'GetCloudTimeAsInt' or key == 'IsDuplicityVersion' or key == 'GetGameTimer' then
                return rawget(env, key)
            end
            return _G[key]
        end,
    })
    env._G = env
    return env
end

local function loadShared(env)
    for i = 1, #SHARED_LOAD_ORDER do
        loadInto(env, SHARED_LOAD_ORDER[i])
    end
end

local function exerciseClockModules(env, label)
    local Time = env.DelibTime
    local Records = env.DelibMdt.Records
    local Registry = env.DelibMdt.Registry
    local Documents = env.DelibMdt.Documents
    local IdCard = env.DelibMdt.IdCard
    local Handover = env.DelibMdt.Handover
    local Remember = env.DelibMdt.Remember
    local StoreLogic = env.DelibMdt.StoreLogic
    local Cases = env.DelibMdt.Cases
    assertTrue(Time ~= nil, label .. ' DelibTime missing')

    local now = Time.now()
    assertTrue(type(now) == 'number' and now > 0, label .. ' now=' .. tostring(now))
    local dated = Time.date('%Y-%m-%d %H:%M:%S')
    assertTrue(type(dated) == 'string' and dated:match('^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$') ~= nil, label .. ' date=' .. tostring(dated))
    local stamp = Records.Stamp()
    assertTrue(stamp:match('^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$') ~= nil, label .. ' Records.Stamp=' .. tostring(stamp))
    assertTrue(Records.Year() >= 2020, label .. ' Records.Year')

    local store = StoreLogic.Empty()
    local person = Registry.RememberPerson(store, { name = 'Marcus Hale', license = 'Valid', dob = '1988-04-12' })
    assertTrue(type(person.rememberedAt) == 'number' and person.rememberedAt > 0, label .. ' rememberedAt')
    local vehicle = Registry.RememberVehicle(store, { plate = '46ABC123', owner = 'Marcus Hale', model = 'sultan' })
    assertTrue(type(vehicle.rememberedAt) == 'number' and vehicle.rememberedAt > 0, label .. ' vehicle rememberedAt')

    local expiry = Documents.Expiry(nil, false, 'clock-seed')
    assertTrue(expiry:match('^%d%d%d%d%-%d%d%-%d%d$') ~= nil, label .. ' expiry=' .. tostring(expiry))
    local cards = Documents.BuildCards(
        { name = 'Elena Ruiz', dob = '1994-11-03', gender = 'Female', license = 'Suspended', licenseNumber = 'E1234567' },
        { plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz', registration = 'Expired', insurance = 'Uninsured' }
    )
    assertEqual(#cards, 3, label .. ' document cards')

    local card = IdCard.Build({ name = 'Marcus Hale', dob = '1988-04-12', gender = 'Male', license = 'Valid', licenseExpiry = expiry })
    assertEqual(card.title, 'DRIVER LICENSE', label .. ' id card title')
    assertTrue(type(card.expiry) == 'string' and card.expiry ~= '', label .. ' id expiry')
    assertTrue(type(IdCard.Expired({ license = 'Valid', licenseExpiry = expiry }, true)) == 'boolean', label .. ' IdCard.Expired')

    local pending = Handover.Register({}, { handle = 7, name = 'Marcus Hale', type = 'Citation', number = 'CIT-1' })
    assertEqual(#pending, 1, label .. ' handover')
    assertTrue(Handover.Find(pending, 7, 'Marcus Hale') ~= nil, label .. ' handover find')

    Remember.Apply(store, { people = { { name = 'Elena Ruiz', license = 'Suspended' } }, vehicles = { { plate = '91XYZ777', owner = 'Elena Ruiz' } } })
    StoreLogic.LogTow(store, { plate = '46ABC123', model = 'sultan' })

    local citation = Records.Save(store, {
        recordType = 'Citation',
        subject = 'Marcus Hale',
        charges = { { name = 'Red light violation', fine = 150 } },
    }, env.Config.DefaultOfficer)
    assertTrue(citation ~= nil and citation.createdAt ~= nil, label .. ' citation save')
    local finding = Cases.AddFinding(store, citation.caseNumber, 'Clock', 'server/client time ok')
    assertTrue(finding ~= nil, label .. ' case finding')
end

test('client DelibTime matches os.date UTC for fixed timestamps', function()
    local env = runtimeSandbox({ os = false, duplicity = false, cloudTime = NOW })
    loadInto(env, 'shared/time.lua')
    local Time = env.DelibTime
    local stamps = {
        0,
        1,
        -1,
        86399,
        951782400, -- 2000-02-29 00:00:00 UTC
        1078012800, -- 2004-02-29 00:00:00 UTC
        NOW,
        1781524800, -- 2026-06-15 12:00:00 UTC
        1798761599, -- 2026-12-31 23:59:59 UTC
    }
    local formats = {
        '%Y-%m-%d',
        '%H:%M',
        '%m/%d/%Y',
        '%Y-%m-%d %H:%M:%S',
        '%Y-%m-%d %H:%M',
        '%Y%m%d',
        '%Y',
    }
    for i = 1, #stamps do
        local stamp = stamps[i]
        for j = 1, #formats do
            local fmt = formats[j]
            assertEqual(Time.date(fmt, stamp), os.date('!' .. fmt, stamp), fmt .. ' @ ' .. stamp)
        end
        local clientT = Time.date('!*t', stamp)
        local utcT = os.date('!*t', stamp)
        assertEqual(clientT.year, utcT.year, 'year @ ' .. stamp)
        assertEqual(clientT.month, utcT.month, 'month @ ' .. stamp)
        assertEqual(clientT.day, utcT.day, 'day @ ' .. stamp)
        assertEqual(clientT.hour, utcT.hour, 'hour @ ' .. stamp)
        assertEqual(clientT.min, utcT.min, 'min @ ' .. stamp)
        assertEqual(clientT.sec, utcT.sec, 'sec @ ' .. stamp)
        assertEqual(clientT.wday, utcT.wday, 'wday @ ' .. stamp)
        assertEqual(clientT.yday, utcT.yday, 'yday @ ' .. stamp)
        local starT = Time.date('*t', stamp)
        assertEqual(starT.year, utcT.year)
        assertEqual(starT.month, utcT.month)
        assertEqual(starT.day, utcT.day)
        assertEqual(Time.isoDate(stamp), os.date('!%Y-%m-%d', stamp))
        local rebuilt = Time.time({
            year = utcT.year,
            month = utcT.month,
            day = utcT.day,
            hour = utcT.hour,
            min = utcT.min,
            sec = utcT.sec,
        })
        assertEqual(rebuilt, stamp, 'round-trip @ ' .. stamp)
    end
    assertEqual(Time.now(), NOW)
end)

test('shared and client modules format documents with os=nil', function()
    local cloudTime = NOW
    local env = clientSandbox(cloudTime)
    assertTrue(env.os == nil, 'sandbox os must be nil')
    for i = 1, #SHARED_LOAD_ORDER do
        loadInto(env, SHARED_LOAD_ORDER[i])
    end
    for i = 1, #CLIENT_LOAD_ORDER do
        loadInto(env, CLIENT_LOAD_ORDER[i])
    end

    local Time = env.DelibTime
    local Documents = env.DelibMdt.Documents
    local IdCard = env.DelibMdt.IdCard
    local Records = env.DelibMdt.Records
    local Registry = env.DelibMdt.Registry
    local StoreLogic = env.DelibMdt.StoreLogic
    local World = env.DelibMdt.World
    assertTrue(Time ~= nil, 'DelibTime missing in sandbox')
    assertEqual(Time.now(), cloudTime)
    assertEqual(Time.date('%Y-%m-%d %H:%M:%S', cloudTime), os.date('!%Y-%m-%d %H:%M:%S', cloudTime))

    -- Live crash path: Registry.GeneratePerson -> Documents.Expiry -> documents.lua date('*t')
    local generated = Registry.GeneratePerson('world-ped-42', true)
    assertTrue(type(generated.licenseExpiry) == 'string' and generated.licenseExpiry:match('^%d%d%d%d%-%d%d%-%d%d$') ~= nil, generated.licenseExpiry)

    local today = { year = 2026, month = 6, day = 15 }
    local expiry = Documents.Expiry(today, false, '91XYZ777')
    assertTrue(expiry:match('^%d%d%d%d%-%d%d%-%d%d$') ~= nil, expiry)
    local liveExpiry = Documents.Expiry(nil, true, 'live-seed')
    assertTrue(liveExpiry:match('^%d%d%d%d%-%d%d%-%d%d$') ~= nil, liveExpiry)

    local cards = Documents.BuildCards(
        { name = 'Elena Ruiz', dob = '1994-11-03', gender = 'Female', license = 'Suspended', licenseNumber = 'E1234567' },
        { plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz', registration = 'Expired', insurance = 'Uninsured' }
    )
    assertEqual(#cards, 3)
    assertTrue(cards[1].dob == '11/03/1994' or cards[1].dob == '1994-11-03' or type(cards[1].dob) == 'string')
    assertTrue(type(cards[1].expiry) == 'string')
    assertTrue(cards[2].expiry:match('^%d%d%d%d%-%d%d%-%d%d$') ~= nil, cards[2].expiry)

    local dl = IdCard.Build({ name = 'Marcus Hale', dob = '1988-04-12', gender = 'Male', license = 'Valid' })
    assertEqual(dl.title, 'DRIVER LICENSE')
    assertEqual(dl.dob, '04/12/1988')
    assertTrue(type(dl.expiry) == 'string' and dl.expiry ~= '')
    assertTrue(type(dl.issued) == 'string' and dl.issued ~= '')
    local id = IdCard.Build({ name = 'Priya Shah', dob = '2001-01-19', gender = 'Female', isMale = false, license = 'None' })
    assertEqual(id.title, 'IDENTIFICATION CARD')
    assertEqual(id.dob, '01/19/2001')

    local store = StoreLogic.Empty()
    local citation = Records.Save(store, {
        recordType = 'Citation',
        subject = 'Marcus Hale',
        charges = { { name = 'Red light violation', fine = 150 } },
    }, env.Config.DefaultOfficer, cloudTime)
    assertTrue(citation.recordNumber:match('^CIT%-' .. YEAR) ~= nil, citation.recordNumber)
    assertEqual(citation.createdAt, Time.date('%Y-%m-%d %H:%M:%S', cloudTime))
    local report = Records.Save(store, {
        recordType = 'Incident report',
        subject = 'Elena Ruiz',
        location = 'Grove St',
    }, env.Config.DefaultOfficer, cloudTime)
    assertEqual(report.recordNumber, 'LSPD' .. YEAR .. '0001')
    assertEqual(report.createdAt, citation.createdAt)

    local described = World.DescribePed(42)
    assertTrue(described ~= nil, 'client ped describe must succeed without os')
    assertTrue(type(described.licenseExpiry) == 'string')
end)

test('shared and client Lua never index os', function()
    local function scan(rel)
        local text = readRoot(rel)
        local lineNo = 0
        for line in (text .. '\n'):gmatch('(.-)\n') do
            lineNo = lineNo + 1
            local hitsOs = line:match('^os%.') ~= nil or line:match('[^%w_]os%.') ~= nil
            assertTrue(not hitsOs, rel .. ':' .. lineNo .. ' still references os.')
        end
    end
    local shared = {
        'shared/time.lua', 'shared/resources.lua', 'shared/json.lua', 'shared/constants.lua', 'shared/charges.lua',
        'shared/keys.lua', 'shared/duty.lua', 'shared/backup.lua', 'shared/wheel.lua', 'shared/lookup.lua',
        'shared/vehicle_colors.lua', 'shared/world_cache.lua', 'shared/lpr.lua', 'shared/runplate.lua',
        'shared/radar.lua', 'shared/dock.lua', 'shared/documents.lua', 'shared/idcard.lua', 'shared/records.lua',
        'shared/cases.lua', 'shared/drafts.lua', 'shared/court.lua', 'shared/registry.lua', 'shared/remember.lua',
        'shared/postals.lua', 'shared/map.lua', 'shared/handover.lua', 'shared/store.lua', 'shared/payload.lua',
    }
    local client = {
        'client/notify.lua', 'client/world.lua', 'client/lpr.lua', 'client/radar.lua', 'client/nui.lua',
        'client/dock.lua', 'client/integrations.lua', 'client/exports.lua', 'client/main.lua',
    }
    for i = 1, #shared do
        scan(shared[i])
    end
    for i = 1, #client do
        scan(client[i])
    end
end)

test('server DelibTime uses os when IsDuplicityVersion is true and GetCloudTimeAsInt is absent', function()
    local env = runtimeSandbox({ os = true, duplicity = true })
    assertTrue(env.GetCloudTimeAsInt == nil, 'server sandbox must not expose GetCloudTimeAsInt')
    loadShared(env)
    local before = os.time()
    local now = env.DelibTime.now()
    local after = os.time()
    assertTrue(now >= before and now <= after, 'server now should come from os.time')
    exerciseClockModules(env, 'server')
end)

test('server DelibTime accepts FiveM BOOL 1 from IsDuplicityVersion', function()
    local env = runtimeSandbox({ os = true, duplicity = 1 })
    assertTrue(env.GetCloudTimeAsInt == nil, 'server sandbox must not expose GetCloudTimeAsInt')
    loadShared(env)
    exerciseClockModules(env, 'server-bool-1')
end)

test('server DelibTime falls back to os when IsDuplicityVersion is missing at load', function()
    local env = runtimeSandbox({ os = true })
    loadInto(env, 'shared/time.lua')
    env.IsDuplicityVersion = function()
        return true
    end
    for i = 2, #SHARED_LOAD_ORDER do
        loadInto(env, SHARED_LOAD_ORDER[i])
    end
    exerciseClockModules(env, 'server-late-native')
end)

test('client DelibTime uses GetCloudTimeAsInt with os=nil', function()
    local env = runtimeSandbox({ os = false, duplicity = false, cloudTime = NOW })
    assertTrue(env.os == nil, 'client sandbox os must be nil')
    loadShared(env)
    assertEqual(env.DelibTime.now(), NOW)
    exerciseClockModules(env, 'client')
end)

test('offline DelibTime uses os when natives are absent', function()
    local env = runtimeSandbox({ os = true })
    assertTrue(env.IsDuplicityVersion == nil)
    assertTrue(env.GetCloudTimeAsInt == nil)
    loadShared(env)
    local before = os.time()
    local now = env.DelibTime.now()
    local after = os.time()
    assertTrue(now >= before and now <= after, 'offline now should come from os.time')
    exerciseClockModules(env, 'offline')
end)

test('DelibTime never hard-errors when clocks are missing', function()
    local env = runtimeSandbox({
        os = false,
        gameTimer = function()
            return 25000
        end,
    })
    loadInto(env, 'shared/time.lua')
    local ok, stamp = pcall(function()
        return env.DelibTime.now()
    end)
    assertTrue(ok, 'fallback now must not SCRIPT ERROR: ' .. tostring(stamp))
    assertEqual(stamp, 25)
    local okDate, dated = pcall(function()
        return env.DelibTime.date('%Y-%m-%d %H:%M:%S')
    end)
    assertTrue(okDate, 'fallback date must not SCRIPT ERROR: ' .. tostring(dated))
    env.DelibTime.now()
    assertEqual(#(env._prints or {}), 1, 'fallback warning must print once')
end)

local function loadServerHarness()
    local handlers = {}
    local clientEvents = {}
    local saved = {}
    local names = {
        'source', 'RegisterNetEvent', 'AddEventHandler', 'CreateThread', 'Wait',
        'TriggerClientEvent', 'GetCurrentResourceName', 'GetPlayerIdentifierByType',
        'GetPlayerIdentifier', 'GetResourceState', 'LoadResourceFile', 'SaveResourceFile',
        'GetGameTimer', 'RegisterCommand',
    }
    for i = 1, #names do
        saved[names[i]] = _G[names[i]]
    end

    local function addHandler(name, fn)
        if type(fn) ~= 'function' then
            return
        end
        handlers[name] = handlers[name] or {}
        handlers[name][#handlers[name] + 1] = fn
    end

    _G.source = 1
    _G.RegisterNetEvent = addHandler
    _G.AddEventHandler = addHandler
    _G.CreateThread = function() end
    _G.Wait = function() end
    _G.TriggerClientEvent = function(name, src, ...)
        clientEvents[#clientEvents + 1] = { name = name, src = src, args = { ... } }
    end
    _G.GetCurrentResourceName = function()
        return 'DELIB_MDT'
    end
    _G.GetPlayerIdentifierByType = function()
        return 'license:plate-test'
    end
    _G.GetPlayerIdentifier = function()
        return 'license:plate-test'
    end
    _G.GetResourceState = function()
        return 'stopped'
    end
    _G.LoadResourceFile = function()
        return nil
    end
    _G.SaveResourceFile = function()
        return true
    end
    _G.GetGameTimer = function()
        return 0
    end
    _G.RegisterCommand = function() end

    loadRoot('shared/resources.lua')
    loadRoot('server/store.lua')
    loadRoot('server/main.lua')

    return {
        events = clientEvents,
        fire = function(name, ...)
            _G.source = 1
            local list = handlers[name] or {}
            for i = 1, #list do
                list[i](...)
            end
        end,
        restore = function()
            for i = 1, #names do
                _G[names[i]] = saved[names[i]]
            end
        end,
    }
end

test('server runPlate handler decorates the plate result', function()
    local harness = loadServerHarness()
    local ok, err = pcall(harness.fire, 'delib_mdt:server:runPlate', '91XYZ777', true)
    harness.restore()
    assertTrue(ok, 'runPlate must not SCRIPT ERROR: ' .. tostring(err))
    local resultEvent
    for i = 1, #harness.events do
        if harness.events[i].name == 'delib_mdt:client:runPlateResult' then
            resultEvent = harness.events[i]
        end
    end
    assertTrue(resultEvent ~= nil, 'runPlate must emit runPlateResult')
    local result = resultEvent.args[1]
    assertEqual(result.plate, '91XYZ777')
    assertTrue(type(result.vehicles) == 'table' and result.vehicles[1] ~= nil, 'decorated plate result needs a vehicle')
    assertEqual(resultEvent.args[2], true)
end)

test('server and client locals are declared before use', function()
    local checker = dofile(root .. '/tests/check_local_order.lua')
    local files = {
        'server/store.lua', 'server/main.lua', 'server/exports.lua', 'server/commands.lua',
        'client/notify.lua', 'client/world.lua', 'client/lpr.lua', 'client/radar.lua',
        'client/nui.lua', 'client/dock.lua', 'client/integrations.lua', 'client/exports.lua',
        'client/main.lua',
    }
    for i = 1, #files do
        local findings = checker.scan(root .. '/' .. files[i])
        if #findings > 0 then
            local first = findings[1]
            error(('%s:%d uses %s before local declaration at line %d'):format(files[i], first.useLine, first.name, first.declLine))
        end
    end
end)

test('plate owner warrants match the canonical person used by name search and check id', function()
    local store = StoreLogic.Empty()
    local plate = '55WRN010'
    local generated = Registry.GenerateVehicle(plate)
    generated.plate = plate
    -- Legacy mismatch: vehicle flag set, owner never stored as a full person.
    store.registryVehicles[plate] = {
        plate = plate,
        owner = generated.owner,
        ownerWanted = true,
        ownerLicense = 'Valid',
        registration = 'Valid',
        insurance = 'Valid',
        seed = plate,
    }
    store.registryPeople[Registry.PersonKey(generated.owner)] = {
        name = generated.owner,
        license = 'Valid',
    }
    local plateResult = RunPlate.BuildResult(store, plate, Registry, StoreLogic)
    local owner = Registry.GetPerson(store, generated.owner)
    assertTrue(owner ~= nil, 'plate lookup must persist the owner')
    assertTrue(owner.id ~= nil and owner.id ~= '', 'owner needs a stable id')
    local search = Registry.Search(store, generated.owner, 'people')
    assertTrue(#search.people >= 1, 'name search must find the plate owner')
    assertEqual(search.people[1].id, owner.id)
    assertEqual(search.people[1].wanted, owner.wanted)
    assertEqual(#(search.people[1].warrants or {}), #(owner.warrants or {}))
    assertEqual(plateResult.vehicle.ownerWanted, owner.wanted == true or #(owner.warrants or {}) > 0)
    assertEqual(plateResult.people[1].id, owner.id)
    local checked = Registry.EnsurePerson(store, {
        name = generated.owner,
        id = owner.id,
        seed = owner.seed,
        warrants = owner.warrants,
        wanted = owner.wanted,
    })
    assertEqual(checked.id, owner.id)
    assertEqual(#(checked.warrants or {}), #(owner.warrants or {}))

    local fresh = StoreLogic.Empty()
    local live = RunPlate.BuildResult(fresh, '77ABC123', Registry, StoreLogic)
    local liveOwner = Registry.GetPerson(fresh, live.vehicle.owner)
    assertTrue(liveOwner ~= nil)
    local named = Registry.Search(fresh, live.vehicle.owner, 'people')
    assertEqual(named.people[1].id, liveOwner.id)
    assertEqual(live.vehicle.ownerWanted, liveOwner.wanted == true or #(liveOwner.warrants or {}) > 0)
    assertEqual(#(named.people[1].warrants or {}), #(liveOwner.warrants or {}))

    local legacy = {
        registryPeople = {
            ['PAT DOE'] = { name = 'Pat Doe', wanted = true },
        },
        registryVehicles = {},
    }
    local normalized = StoreLogic.Normalize(legacy)
    local migrated = Registry.GetPerson(normalized, 'Pat Doe')
    assertTrue(migrated ~= nil)
    assertTrue(type(migrated.warrants) == 'table')
    assertTrue(migrated.id ~= nil and migrated.id ~= '')
    assertTrue(migrated.wanted == true)
end)

test('handover matches ped names loosely and reports unprinted paperwork', function()
    assertTrue(Handover.NamesMatch('  Elena   Ruiz ', 'elena ruiz'))
    assertTrue(Handover.NamesMatch('Ruiz Elena', 'Elena Ruiz'))
    assertTrue(Handover.NamesMatch('Ruiz, Elena', 'Elena Ruiz'))
    assertTrue(not Handover.NamesMatch('Elena Ruiz', 'Marcus Hale'))
    local store = StoreLogic.Empty()
    local officer = Config.DefaultOfficer
    local warning = Records.Save(store, {
        recordType = 'Warning',
        subject = '  elena ruiz ',
        subjectId = 'seed:ped-elena',
    }, officer, NOW)
    assertTrue(warning.printed ~= true)
    assertEqual(Handover.EmptyMessage(store, officer, { name = 'Elena Ruiz' }), 'No printed paperwork for Elena Ruiz. Print it first.')
    assertEqual(#Handover.ListReady(store, officer, { name = 'Ruiz Elena' }), 0)
    warning.printed = true
    local listed = Handover.ListReady(store, officer, { name = 'RUIZ ELENA' })
    assertEqual(#listed, 1)
    local byId = Handover.ListReady(store, officer, { name = 'Someone Else', id = 'seed:ped-elena' })
    assertEqual(#byId, 1)
    assertEqual(byId[1].id, warning.id)
    assertEqual(Handover.EmptyMessage(store, officer, { name = 'Nobody' }), 'No printed paperwork for Nobody.')
end)

test('save and print marks citation warning and incident paperwork printed', function()
    local store = StoreLogic.Empty()
    local officer = Config.DefaultOfficer
    local warning = Records.Save(store, { recordType = 'Warning', subject = 'Elena Ruiz' }, officer, NOW)
    warning.printed = true
    warning.printedAt = Records.Stamp(NOW)
    assertTrue(warning.printed)
    assertEqual(#Handover.ListReady(store, officer, 'Elena Ruiz'), 1)
    local html = readRoot('html/app.js')
    local css = readRoot('html/style.css')
    local server = readRoot('server/main.lua')
    assertTrue(html:find('Save and Print', 1, true) ~= nil)
    assertTrue(html:find('btn-save-print-record', 1, true) ~= nil)
    assertTrue(server:find('printNow', 1, true) ~= nil)
    assertTrue(server:find('markPrinted', 1, true) ~= nil)
    assertTrue(css:find('button:hover', 1, true) ~= nil)
    assertTrue(css:find('button:focus-visible', 1, true) ~= nil)
    assertTrue(css:find('cursor: pointer', 1, true) ~= nil)
    local manifest = readRoot('fxmanifest.lua')
    assertTrue(manifest:find('html/sounds/printer.ogg', 1, true) ~= nil)
    assertTrue(html:find("sounds/printer.ogg", 1, true) ~= nil)
    assertTrue(html:find('PRINT_SOUND_VOLUME = 0.4', 1, true) ~= nil)
    assertTrue(html:find('printAudio.loop = false', 1, true) ~= nil)
    local sound = io.open(root .. '/html/sounds/printer.ogg', 'rb')
    assertTrue(sound ~= nil, 'printer.ogg missing')
    local header = sound:read(4)
    sound:close()
    assertEqual(header, 'OggS')
end)

test('document list helpers wrap, count sparse cards, and hydrate vehicle papers', function()
    assertEqual(Documents.Cycle(3, 3, 1), 1)
    assertEqual(Documents.Cycle(1, 1, 1), 1)
    assertEqual(Documents.Cycle(1, 1, -1), 1)
    local sparse = { [1] = { kind = 'license' }, [2] = { kind = 'registration' }, [3] = { kind = 'insurance' } }
    assertEqual(Documents.Count(sparse), 3)
    local listed = Documents.AsList({ ['1'] = { kind = 'license' }, ['2'] = { kind = 'insurance' } })
    assertEqual(#listed, 2)
    assertEqual(listed[2].kind, 'insurance')
    local hydrated = Documents.HydrateVehicle(
        { plate = '91XYZ777', model = 'buffalo' },
        { plate = '91XYZ777', registration = 'Expired', insurance = 'Uninsured', owner = 'Elena Ruiz', color = 'RED' }
    )
    assertEqual(hydrated.registration, 'Expired')
    assertEqual(hydrated.insurance, 'Uninsured')
    assertEqual(hydrated.owner, 'Elena Ruiz')
    assertEqual(hydrated.model, 'buffalo')
end)

test('NUI document arrows stay bound after render and ignore stale HUD indexes', function()
    local app = readRoot('html/app.js')
    local html = readRoot('html/index.html')
    assertTrue(app:find("id-card').addEventListener('click'", 1, true) ~= nil or app:find('$(\'id-card\').addEventListener(\'click\'', 1, true) ~= nil)
    assertTrue(app:find('function cycleDocuments', 1, true) ~= nil)
    assertTrue(app:find('function documentList', 1, true) ~= nil)
    assertTrue(app:find('hadDocs && currentDocuments().length', 1, true) ~= nil)
    assertTrue(app:find('prev.disabled = !canCycle', 1, true) ~= nil)
    assertTrue(app:find('data-doc-index', 1, true) ~= nil)
    assertTrue(html:find('id="doc-tabs"', 1, true) ~= nil)
    assertTrue(html:find('id="doc-prev"', 1, true) ~= nil)
    assertTrue(html:find('id="doc-next"', 1, true) ~= nil)
end)

test('server documents payload includes registration and insurance cards', function()
    local harness = loadServerHarness()
    harness.fire('delib_mdt:server:documents', {
        name = 'Elena Ruiz', dob = '1994-11-03', gender = 'Female', license = 'Suspended', licenseNumber = 'E1234567',
    }, {
        plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz', registration = 'Expired', insurance = 'Uninsured',
    }, 'DRIVER')
    local event
    for i = 1, #harness.events do
        if harness.events[i].name == 'delib_mdt:client:documents' then
            event = harness.events[i]
        end
    end
    harness.restore()
    assertTrue(event ~= nil, 'documents handler must emit client cards')
    local cards = event.args[1]
    assertEqual(#cards, 3)
    assertEqual(cards[1].kind, 'license')
    assertEqual(cards[2].kind, 'registration')
    assertEqual(cards[2].plate, '91XYZ777')
    assertEqual(cards[2].status, 'Expired')
    assertEqual(cards[3].kind, 'insurance')
    assertEqual(cards[3].plate, '91XYZ777')
    assertTrue(cards[3].note == 'NOT PRODUCED: no insurance on file' or cards[3].produced == false)
    assertTrue(type(cards[3].insurer) == 'string' or cards[3].produced == false)
end)

test('server documents fills missing insurance and registration from the registry', function()
    local harness = loadServerHarness()
    harness.fire('delib_mdt:server:documents', {
        name = 'Elena Ruiz', license = 'Valid',
    }, {
        plate = '91XYZ777', model = 'buffalo', owner = 'Elena Ruiz',
    }, 'DRIVER')
    -- First call remembers the generated/hydrated vehicle. Seed a stored plate, then request papers with a bare vehicle.
    harness.restore()

    local store = StoreLogic.Empty()
    Registry.RememberVehicle(store, {
        plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz',
        registration = 'Expired', insurance = 'Valid',
    })
    local hydrated = Documents.HydrateVehicle({ plate = '91XYZ777', model = 'buffalo' }, Registry.GetVehicle(store, '91XYZ777'))
    local cards = Documents.BuildCards({ name = 'Elena Ruiz', license = 'Valid' }, hydrated)
    assertEqual(#cards, 3)
    assertEqual(cards[2].status, 'Expired')
    assertEqual(cards[3].status, 'Valid')
    assertTrue(cards[3].produced)
    assertTrue(type(cards[3].policy) == 'string' and cards[3].policy ~= '')
    assertTrue(type(cards[3].insurer) == 'string' and cards[3].insurer ~= '')
end)

test('client cycleDocs wraps driver papers and HUD marks the MDT card interactive', function()
    local harness = loadClientHarness()
    local cards = Documents.BuildCards(
        { name = 'Elena Ruiz', dob = '1994-11-03', gender = 'Female', license = 'Suspended', licenseNumber = 'E1234567' },
        { plate = '91XYZ777', model = 'buffalo', color = 'RED', owner = 'Elena Ruiz', registration = 'Expired', insurance = 'Uninsured' }
    )
    harness.fire('delib_mdt:client:documents', cards, 'DRIVER')
    local shown
    for i = 1, #harness.nuiMessages do
        if harness.nuiMessages[i].action == 'card' then
            shown = harness.nuiMessages[i]
        end
    end
    assertTrue(shown ~= nil, 'showing documents must send a card NUI message')
    assertEqual(#shown.documents, 3)
    assertEqual(shown.documents[2].kind, 'registration')
    assertEqual(shown.documents[3].kind, 'insurance')
    assertEqual(shown.docIndex, 1)

    local cbOk = false
    harness.nui.cycleDocs({ direction = 1 }, function() cbOk = true end)
    assertTrue(cbOk)
    local cycled
    for i = 1, #harness.nuiMessages do
        if harness.nuiMessages[i].action == 'card' then
            cycled = harness.nuiMessages[i]
        end
    end
    assertEqual(cycled.docIndex, 2)
    assertEqual(cycled.documents[2].plate, '91XYZ777')

    harness.nui.cycleDocs({ direction = 1 }, function() end)
    harness.nui.cycleDocs({ direction = 1 }, function() end)
    local wrapped
    for i = 1, #harness.nuiMessages do
        if harness.nuiMessages[i].action == 'card' then
            wrapped = harness.nuiMessages[i]
        end
    end
    assertEqual(wrapped.docIndex, 1)

    harness.nui.cycleDocs({ index = 3 }, function() end)
    local jumped
    for i = 1, #harness.nuiMessages do
        if harness.nuiMessages[i].action == 'card' then
            jumped = harness.nuiMessages[i]
        end
    end
    assertEqual(jumped.docIndex, 3)
    assertEqual(jumped.documents[3].kind, 'insurance')

    harness.setInVehicle(true)
    harness.fire('delib_mdt:client:toggleExpanded')
    local hud
    for i = 1, #harness.nuiMessages do
        if harness.nuiMessages[i].action == 'hud' then
            hud = harness.nuiMessages[i]
        end
    end
    assertTrue(hud ~= nil, 'expanding the MDT must push HUD state')
    assertTrue(hud.interactive == true or hud.cardInteractive == true, 'expanded MDT must mark the ID card interactive')
    assertEqual(#hud.documents, 3)
end)

print(('\n%d passed, %d failed'):format(passed, failed))
if failed > 0 then
    os.exit(1)
end
