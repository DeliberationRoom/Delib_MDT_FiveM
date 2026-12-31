(function () {
  const inGame = typeof GetParentResourceName === 'function';
  const resource = inGame ? GetParentResourceName() : 'DELIB_MDT';
  const preview = new URLSearchParams(location.search).get('preview');

  const state = {
    tab: 'dispatch',
    mode: 'all',
    officer: { name: 'Jack Villa', badge: '923', department: 'LSPD', unit: '923' },
    duty: 'In Service',
    shift: { calls: 1, stops: 2, citations: 1, warnings: 1, arrests: 0, reports: 1, fines: 150, plates: 6, hits: 2 },
    records: [],
    cases: [],
    hotlist: ['22HOT001'],
    safetyFlags: { 'ELENA RUIZ': ['Armed', 'Violent'] },
    draft: null,
    towLog: [],
    people: [],
    vehicles: [],
    violations: [],
    arrests: [],
    phrases: [],
    templates: [],
    safetyFlagNames: ['Armed', 'Violent', 'Flight Risk', 'Mental Health', 'Gang'],
    dutyStatuses: ['In Service', 'En Route', 'On Scene', 'Busy', 'Off Duty'],
    backupTypes: ['Code 2', 'Code 3', 'EMS', 'Tow', 'Fire', 'Prisoner Transport'],
    recentSearches: ['Elena Ruiz', '91XYZ777'],
    lprHistory: [],
    activeCall: null,
    offeredCall: null,
    callStarted: null,
    newCall: false,
    lprHit: false,
    callLog: [],
    lprAlerts: {},
    settings: { radarStyle: 'slim' },
  };

  const hud = {
    workspaceOpen: false,
    expanded: false,
    monitorVisible: false,
    inVehicle: false,
    location: { postal: '8047', street: 'Innocence Blvd', describe: 'Postal 8047, Innocence Blvd', x: 24.5, y: -1345.6 },
    lpr: { front: '', rear: '', frontOn: true, rearOn: true, locked: false, chip: 'SCANNING', frontAlerts: [], rearAlerts: [] },
    radar: { visible: false, on: false, locked: false, lockedAntenna: '', patrol: 0, limit: 35, frontText: '---', rearText: '---', frontFastText: '---', rearFastText: '---' },
    card: null,
    documents: null,
    docIndex: 1,
  };

  let editor = null;
  let selectedRecord = null;
  let lookup = { people: [], vehicles: [] };
  let lookupPerson = null;
  let lookupPersonRecord = null;
  let lookupVehicle = null;
  const mapImage = new Image();
  mapImage.src = 'map/gtav-sat.jpg';
  mapImage.onload = () => { if (state.tab === 'map') drawMap(); };
  const MAP_CAL = { size: 2816, ax: 0.20947801, bx: 1250.7030, ay: -0.23777012, by: 1930.2578 };
  let nearbySuggest = { nearby: [], lprPlate: '', suggestPlate: '', source: null };
  let confirmAction = null;
  let drag = null;
  let optionsOpen = false;
  let attachPickerOpen = false;
  let chargeQuery = '';
  let mapView = { zoom: 1, panX: 0, panY: 0, followUnit: true, dragging: false, lastX: 0, lastY: 0 };
  let mapBound = false;
  let mdtScale = 0.46;
  let brightness = 1;
  let radarStyle = 'slim';
  let lprHistoryOpen = false;
  let moreStatus = false;

  const $ = (id) => document.getElementById(id);
  const show = (el, on) => el && el.classList.toggle('hidden', !on);

  function esc(value) {
    return String(value == null ? '' : value)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function nui(name, data) {
    if (!inGame) return Promise.resolve({ ok: true });
    return fetch('https://' + resource + '/' + name, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data || {}),
    }).then((r) => r.json()).catch(() => ({ ok: false }));
  }

  function emptyParty() {
    return { name: '', dob: '', id: '', notes: '' };
  }

  function partyOf(value) {
    if (!value) return emptyParty();
    if (typeof value === 'string') return { name: value, dob: '', id: '', notes: '' };
    return {
      name: value.name || '',
      dob: value.dob || '',
      id: value.id || value.idNumber || '',
      notes: value.notes || value.contact || '',
    };
  }

  function findRecord(id) {
    return (state.records || []).find((record) => record.id === id) || null;
  }

  function arrestRecords() {
    return (state.records || []).filter((record) => record.recordType === 'Arrest report' && !record.voided);
  }

  function incidentRecords() {
    return (state.records || []).filter((record) => record.recordType === 'Incident report' && !record.voided);
  }

  function chargeCatalog() {
    if (!editor) return [];
    if (editor.recordType === 'Citation' || editor.recordType === 'Warning') return state.violations || [];
    return state.arrests || [];
  }

  function chargeTotal(charges) {
    return (charges || []).reduce((sum, item) => sum + (Number(item.fine) || 0) * (Number(item.count) || 1), 0);
  }

  function chargesSummary(record) {
    const charges = (record && record.charges) || [];
    if (charges.length) return charges.map((item) => item.name).join(', ');
    return (record && record.summary) || '';
  }

  function demo() {
    state.people = [
      { name: 'Marcus Hale', dob: '1988-04-12', gender: 'Male', license: 'Valid', wanted: false, parole: false, probation: true, address: '12 Grove St', repeatOffender: { count: 2, history: [{ time: '2026-12-20 18:02:00', type: 'Warning', summary: 'Tint' }, { time: '2026-12-28 01:10:00', type: 'Citation', summary: 'Red light violation' }] } },
      { name: 'Elena Ruiz', dob: '1994-11-03', gender: 'Female', license: 'Suspended', wanted: true, parole: false, probation: false, warrants: ['Armed robbery'], address: '88 Innocence Blvd', repeatOffender: { count: 3, history: [{ time: '2026-11-02 21:14:00', type: 'Arrest report', summary: 'Robbery' }, { time: '2026-12-11 16:40:00', type: 'Citation', summary: 'No proof of insurance' }, { time: '2026-12-28 01:12:00', type: 'Incident report', summary: 'Armed robbery follow-up' }] } },
    ];
    state.vehicles = [
      { plate: '46ABC123', model: 'sultan', color: 'BLACK', owner: 'Marcus Hale', registration: 'Valid', insurance: 'Valid', stolen: false, alerts: [], distance: 12 },
      { plate: '91XYZ777', model: 'buffalo', color: 'RED', owner: 'Elena Ruiz', registration: 'Expired', insurance: 'Uninsured', stolen: true, ownerWanted: true, alerts: ['STOLEN', 'BOLO', 'WANTED', 'REG EXPIRED', 'UNINSURED', 'LIC SUSPENDED'], distance: 18 },
      { plate: '63WGV211', model: 'asea', color: 'SILVER', owner: 'Devon Clarke', registration: 'Valid', insurance: 'Valid', stolen: false, alerts: [], distance: 140 },
    ];
    state.violations = [
      { name: 'Red light violation', fine: 150, group: 'Driving' },
      { name: 'Speeding (11-20 mph over)', fine: 200, group: 'Driving' },
      { name: 'No proof of insurance', fine: 250, group: 'Driving' },
    ];
    state.arrests = [
      { name: 'Driving under the influence', fine: 1000, group: 'Driving' },
      { name: 'Robbery', fine: 10000, group: 'Property' },
      { name: 'Armed robbery', fine: 20000, group: 'Property' },
      { name: 'Assault', fine: 1000, group: 'Person' },
      { name: 'Assault with a deadly weapon', fine: 10000, group: 'Person' },
      { name: 'Outstanding warrant', fine: 0, group: 'Warrants' },
    ];
    state.templates = [
      { name: 'Traffic Collision', narrative: 'RESPONSE / LOCATION:\n\nINVOLVED PARTIES / VEHICLES:\n\nSTATEMENTS:\n\nDAMAGE / INJURIES:\n\nINVESTIGATION / ACTION TAKEN:\n' },
      { name: 'DUI', narrative: 'REASON FOR STOP:\n\nDRIVING / PHYSICAL OBSERVATIONS:\n\nSTATEMENTS:\n\nTESTS OFFERED / RESULTS:\n\nEVIDENCE / DISPOSITION:\n' },
      { name: 'Pursuit', narrative: 'REASON FOR PURSUIT:\n\nROUTE / CONDITIONS:\n\nUNITS INVOLVED:\n\nSIGNIFICANT EVENTS:\n\nTERMINATION / DISPOSITION:\n' },
    ];
    state.records = [
      { id: '1', recordType: 'Citation', recordNumber: 'CIT-20261228-0001', caseNumber: 'INC-DEMO', subject: 'Marcus Hale', vehicle: '46ABC123', summary: 'Red light violation', fine: 150, location: 'Postal 8047, Innocence Blvd', narrative: 'Driver was cooperative.', createdAt: '2026-12-28 01:10:00', officer: state.officer, evidence: [], charges: [{ name: 'Red light violation', fine: 150 }], voided: false },
      { id: 'arr-1', recordType: 'Arrest report', recordNumber: 'ARR-20261228-0001', caseNumber: 'INC-DEMO', subject: 'Elena Ruiz', vehicle: '91XYZ777', summary: 'Armed robbery', fine: 20000, location: 'Postal 8047, Innocence Blvd', narrative: 'Suspect taken into custody.', createdAt: '2026-12-28 01:13:00', officer: state.officer, evidence: [], charges: [{ name: 'Armed robbery', fine: 20000 }], linkedIncidentId: '2', voided: false },
      { id: '2', recordType: 'Incident report', recordNumber: 'LSPD20260001', caseNumber: 'INC-DEMO', subject: 'Elena Ruiz', vehicle: '91XYZ777', summary: 'Armed robbery follow-up', fine: 20000, location: 'Postal 8047, Innocence Blvd', narrative: 'Suspect fled in red buffalo.', createdAt: '2026-12-28 01:12:00', officer: state.officer, evidence: [{ id: 'EV-1', description: 'Firearm', quantity: 1, recoveryLocation: 'Alley', custody: [{ time: '2026-12-28 01:12:00', handler: 'Jack Villa', action: 'Recovered' }] }], charges: [{ name: 'Armed robbery', fine: 20000 }], attachedArrestIds: ['arr-1'], suspect: { name: 'Elena Ruiz', dob: '1994-11-03', id: 'E1234567', notes: 'Fled in red buffalo' }, victim: { name: 'Priya Shah', dob: '2001-01-19', id: 'P7654321', notes: 'Store clerk' }, complainant: { name: 'Marcus Hale', dob: '1988-04-12', id: 'H1234567', notes: 'Witness, 555-0142' }, voided: false },
    ];
    state.activeCall = {
      type: 'Armed Robbery',
      location: 'Postal 8047, Innocence Blvd',
      advisory: 'Two suspects last seen in a red buffalo.',
      caution: 'CAUTION: suspects reported armed.',
      x: 24.5, y: -1345.6,
    };
    state.callStarted = Math.floor(Date.now() / 1000) - 185;
    state.newCall = true;
    state.lprHit = true;
    state.lprHistory = [
      { plate: '91XYZ777', vehicle: 'buffalo', camera: 'FRONT', alerts: ['STOLEN', 'WANTED'], time: '01:14:02' },
      { plate: '22HOT001', vehicle: 'oracle', camera: 'REAR', alerts: ['HOTLIST', 'UNINSURED'], time: '01:13:40' },
    ];
    hud.lpr = { front: '91XYZ777', rear: '22HOT001', frontOn: true, rearOn: true, locked: false, chip: 'HIT', frontAlerts: ['STOLEN', 'WANTED'], rearAlerts: ['HOTLIST'] };
    hud.radar = { visible: true, on: true, locked: true, lockedAntenna: 'front', patrol: 42, limit: 35, frontText: '58', rearText: '---', frontFastText: '63', rearFastText: '---' };
    state.settings = { radarStyle: preview === 'radar-full' ? 'full' : 'slim' };
    state.availableCalls = [
      { type: 'Traffic Collision', location: 'Postal 8047, Innocence Blvd', meta: 'BOARD' },
      { type: 'Suspicious Vehicle', location: 'Postal 8122, Grove St', meta: 'BOARD' },
    ];
    state.offeredCall = null;
    hud.monitorVisible = preview === 'monitor' || preview === 'popup' || preview === 'compact' || preview === 'radar' || preview === 'radar-full';
    hud.expanded = preview && preview !== 'monitor' && preview !== 'popup' && preview !== 'compact' && preview !== 'radar' && preview !== 'radar-full' && preview !== 'id' && preview !== 'docs';
    hud.workspaceOpen = hud.expanded || hud.monitorVisible;
    hud.inVehicle = true;
    hud.cardSeat = 'DRIVER';
    hud.cardInteractive = preview === 'docs' || preview === 'id';
    if (preview === 'radar' || preview === 'radar-full' || preview === 'compact') {
      hud.radar.visible = true;
      hud.radar.on = true;
    }
    if (preview === 'id') {
      hud.card = {
        title: 'DRIVER LICENSE', department: 'DEPARTMENT OF MOTOR VEHICLES', driverLicense: true,
        first: 'MARCUS', last: 'HALE', name: 'MARCUS HALE', signature: 'Marcus Hale',
        dob: '04/12/1988', sex: 'M', gender: 'MALE', licenseNumber: 'H1234567', number: 'H1234567',
        class: 'C', status: 'VALID', statusGood: true, address: '12 Grove St, San Andreas',
        expiry: '08/14/2028', exp: '08/14/2028', issued: '08/14/2023', iss: '08/14/2023',
      };
    }
    if (preview === 'docs') {
      hud.cardInteractive = true;
      hud.documents = [
        { kind: 'license', label: 'DRIVER LICENSE', produced: true, status: 'Suspended', stamp: 'SUSPENDED', driverLicense: true, title: 'DRIVER LICENSE', department: 'DEPARTMENT OF MOTOR VEHICLES', first: 'ELENA', last: 'RUIZ', name: 'ELENA RUIZ', signature: 'Elena Ruiz', dob: '11/03/1994', sex: 'F', licenseNumber: 'E1234567', number: 'E1234567', class: 'C', address: '88 Innocence Blvd, San Andreas', expiry: '10/01/2027', exp: '10/01/2027', issued: '10/01/2022', iss: '10/01/2022', statusLine: 'STATUS: SUSPENDED' },
        { kind: 'registration', label: 'VEHICLE REGISTRATION', produced: true, status: 'Expired', stamp: 'EXPIRED', plate: '91XYZ777', model: 'buffalo', color: 'RED', owner: 'Elena Ruiz', expiry: '2026-10-01' },
        { kind: 'insurance', label: 'PROOF OF INSURANCE', produced: false, note: 'NOT PRODUCED: no insurance on file' },
      ];
    }
    lookup.people = [];
    lookup.vehicles = [];
    nearbySuggest = {
      nearby: state.vehicles.filter((vehicle) => Number(vehicle.distance) <= 25),
      lprPlate: hud.lpr.front,
      suggestPlate: hud.lpr.front,
      source: 'lpr',
    };
  }

  function applyIncomingState(next) {
    if (!next) return;
    Object.assign(state, next);
    if (Object.prototype.hasOwnProperty.call(next, 'draft') && !next.draft) state.draft = null;
  }

  function fillOfficerFields() {
    if ($('set-name')) $('set-name').value = state.officer.name || '';
    if ($('set-unit')) $('set-unit').value = state.officer.unit || '';
    if ($('set-dept')) $('set-dept').value = state.officer.department || '';
    if ($('set-badge')) $('set-badge').value = state.officer.badge || '';
  }

  function setTab(tab) {
    state.tab = tab;
    document.querySelectorAll('.tab').forEach((btn) => btn.classList.toggle('active', btn.dataset.tab === tab));
    document.querySelectorAll('.tab-page').forEach((page) => show(page, page.id === 'tab-' + tab));
    if (inGame) nui('setTab', { tab: tab });
    if (tab === 'dispatch') nui('clearBadges', { kind: 'call' });
    if (tab === 'lookup') refreshNearbySuggest();
    render();
  }

  function plateText(value) {
    return value && value !== '' ? value : '';
  }

  function dutyLabel(status) {
    const raw = String(status || 'In Service').trim();
    const key = raw.toLowerCase().replace(/[_-]+/g, ' ').replace(/\s+/g, ' ');
    const labels = {
      available: 'AVAILABLE',
      'in service': 'AVAILABLE',
      enroute: 'EN ROUTE',
      'en route': 'EN ROUTE',
      on_scene: 'ON SCENE',
      'on scene': 'ON SCENE',
      busy: 'BUSY',
      off_duty: 'OFF DUTY',
      'off duty': 'OFF DUTY',
    };
    if (labels[key] || labels[key.replace(/ /g, '_')]) return labels[key] || labels[key.replace(/ /g, '_')];
    if (raw === 'In Service' || raw === 'Available') return 'AVAILABLE';
    return raw.toUpperCase();
  }

  let lastDockScale = null;
  let lastDockRadarHeight = null;
  let lastCompactRect = null;
  let lastRadarRect = null;
  let dockRectsPosted = false;
  let radarFlySettled = false;
  let radarFlyWait = 0;
  let radarFlyToken = 0;

  function measureRadarHeight() {
    const dock = $('radar-dock');
    const stage = $('mdt-stage');
    if (!dock || !stage) return 0;
    const dockWasHidden = dock.classList.contains('hidden');
    const stageWasHidden = stage.classList.contains('hidden');
    const stageWasExpanded = stage.classList.contains('expanded');
    const stageWasCompact = stage.classList.contains('compact');
    if (stageWasHidden) stage.classList.remove('hidden');
    if (dockWasHidden) dock.classList.remove('hidden');
    if (stageWasExpanded) {
      stage.classList.remove('expanded');
      stage.classList.add('compact');
    }
    const height = Math.round(dock.offsetHeight || 0);
    if (stageWasExpanded) {
      stage.classList.add('expanded');
      if (!stageWasCompact) stage.classList.remove('compact');
    }
    if (dockWasHidden) dock.classList.add('hidden');
    if (stageWasHidden) stage.classList.add('hidden');
    return height;
  }

  function reportDockMetrics() {
    const radarHeight = measureRadarHeight();
    if (radarHeight === lastDockRadarHeight && mdtScale === lastDockScale) return;
    lastDockRadarHeight = radarHeight;
    lastDockScale = mdtScale;
    nui('dockState', { scale: mdtScale, radarHeight: radarHeight });
  }

  function viewportRect(el) {
    if (!el) return null;
    const box = el.getBoundingClientRect();
    const vw = window.innerWidth || 1;
    const vh = window.innerHeight || 1;
    return {
      x: box.left / vw,
      y: box.top / vh,
      w: box.width / vw,
      h: box.height / vh,
    };
  }

  function rectsDiffer(a, b) {
    if (a == null && b == null) return false;
    if (a == null || b == null) return true;
    return Math.abs(a.x - b.x) > 0.001
      || Math.abs(a.y - b.y) > 0.001
      || Math.abs(a.w - b.w) > 0.001
      || Math.abs(a.h - b.h) > 0.001;
  }

  function radarDockUp() {
    const dock = $('radar-dock');
    return !!(dock && !dock.classList.contains('hidden') && dock.classList.contains('up'));
  }

  function postDockRects(compactRect, radarRect) {
    if (dockRectsPosted && !rectsDiffer(compactRect, lastCompactRect) && !rectsDiffer(radarRect, lastRadarRect)) {
      return;
    }
    dockRectsPosted = true;
    lastCompactRect = compactRect;
    lastRadarRect = radarRect;
    nui('dockRects', { compactRect: compactRect, radarRect: radarRect });
  }

  function measureAndPostDockRects(includeRadar) {
    const compactRect = viewportRect($('compact-monitor'));
    const radarRect = includeRadar && radarDockUp() ? viewportRect($('radar-dock')) : null;
    postDockRects(compactRect, radarRect);
  }

  function clearRadarFlyWait() {
    radarFlyToken += 1;
    if (radarFlyWait) {
      clearTimeout(radarFlyWait);
      radarFlyWait = 0;
    }
  }

  function waitForRadarFlyUp() {
    const dock = $('radar-dock');
    if (!dock) {
      radarFlySettled = true;
      measureAndPostDockRects(true);
      return;
    }
    clearRadarFlyWait();
    const token = radarFlyToken;
    const finish = () => {
      if (token !== radarFlyToken) return;
      dock.removeEventListener('transitionend', onEnd);
      radarFlyWait = 0;
      if (!radarDockUp()) return;
      radarFlySettled = true;
      measureAndPostDockRects(true);
    };
    const onEnd = (ev) => {
      if (ev && ev.target !== dock) return;
      if (ev && ev.propertyName && ev.propertyName !== 'transform') return;
      finish();
    };
    dock.addEventListener('transitionend', onEnd);
    radarFlyWait = setTimeout(finish, 320);
  }

  function reportDockRects() {
    if (!radarDockUp()) {
      radarFlySettled = false;
      clearRadarFlyWait();
      measureAndPostDockRects(false);
      return;
    }
    if (!radarFlySettled) {
      measureAndPostDockRects(false);
      if (!radarFlyWait) waitForRadarFlyUp();
      return;
    }
    measureAndPostDockRects(true);
  }

  function renderMonitor() {
    const stage = $('mdt-stage');
    const visible = hud.workspaceOpen || hud.monitorVisible;
    show(stage, visible);
    stage.classList.toggle('expanded', !!hud.expanded);
    stage.classList.toggle('compact', !hud.expanded);
    show($('compact-monitor'), !hud.expanded && visible);
    show($('workspace'), !!hud.expanded);
    document.documentElement.style.setProperty('--mdt-scale', String(mdtScale));
    document.documentElement.style.setProperty('--brightness', String(brightness));
    const radar = hud.radar || {};
    const showRadar = !hud.expanded && hud.inVehicle !== false && !!radar.on;
    applyRadarStyle();
    show($('radar-dock'), showRadar);
    $('radar-dock').classList.toggle('up', showRadar);
    renderRadar(radar);
    $('rail-officer').textContent = (state.officer.department || 'LSPD') + ' | UNIT ' + (state.officer.unit || '923');
    $('top-officer-name').textContent = (state.officer.name || 'Jack Villa') + ' · ' + (state.officer.badge || '923');
    $('top-duty').textContent = dutyLabel(state.duty);
    $('btn-lpr-toggle').textContent = (hud.lpr.frontOn || hud.lpr.rearOn) ? 'LPR ON F16' : 'LPR OFF F16';
    $('interact-hint').textContent = hud.expanded ? 'F11 CLOSE FULL · ALT+F11 COMPACT' : 'HOLD F11 TO INTERACT · ALT+F11 FULL';
    renderCompact();
    reportDockMetrics();
    reportDockRects();
  }

  function normalizeRadarStyle(value) {
    return value === 'full' ? 'full' : 'slim';
  }

  function applyRadarStyle(next) {
    if (next != null) radarStyle = normalizeRadarStyle(next);
    else if (state.settings && state.settings.radarStyle) radarStyle = normalizeRadarStyle(state.settings.radarStyle);
    const dock = $('radar-dock');
    if (!dock) return;
    dock.classList.toggle('radar-style-slim', radarStyle !== 'full');
    dock.classList.toggle('radar-style-full', radarStyle === 'full');
    document.querySelectorAll('[data-radar-style]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.radarStyle === radarStyle);
    });
  }

  function radarNumber(value) {
    const n = Number(value);
    return Number.isFinite(n) ? n : 0;
  }

  function overLimitClass(speed, limit) {
    if (speed <= 0 || speed <= limit) return '';
    return speed >= limit + 15 ? 'over-hard' : 'over';
  }

  function lockedAntennaOf(radar) {
    if (!radar || !radar.locked) return '';
    if (radar.lockedAntenna === 'front' || radar.lockedAntenna === 'rear') return radar.lockedAntenna;
    return radarNumber(radar.frontText) >= radarNumber(radar.rearText) ? 'front' : 'rear';
  }

  function paintRadarSpeed(el, text, limit) {
    if (!el) return;
    el.textContent = text;
    const cls = overLimitClass(radarNumber(text), limit);
    el.classList.toggle('over', cls === 'over');
    el.classList.toggle('over-hard', cls === 'over-hard');
  }

  function renderRadar(radar) {
    const limit = radarNumber(radar.limit) || 35;
    const lockedAntenna = lockedAntennaOf(radar);
    $('radar-lock').textContent = radar.locked ? 'LOCKED' : 'READY';
    $('radar-lock').classList.toggle('locked', !!radar.locked);
    paintRadarSpeed($('radar-front'), radar.frontText || '---', limit);
    paintRadarSpeed($('radar-rear'), radar.rearText || '---', limit);
    $('radar-front-fast').textContent = radar.frontFastText || '---';
    $('radar-rear-fast').textContent = radar.rearFastText || '---';
    $('radar-patrol').textContent = radar.patrol || 0;
    $('radar-limit').textContent = limit;
    if ($('radar-front-limit')) $('radar-front-limit').textContent = limit;
    if ($('radar-rear-limit')) $('radar-rear-limit').textContent = limit;
    if ($('radar-full-front')) $('radar-full-front').classList.toggle('locked', lockedAntenna === 'front');
    if ($('radar-full-rear')) $('radar-full-rear').classList.toggle('locked', lockedAntenna === 'rear');

    paintRadarSpeed($('radar-slim-front-target'), radar.frontText || '---', limit);
    paintRadarSpeed($('radar-slim-rear-target'), radar.rearText || '---', limit);
    $('radar-slim-front-fast').textContent = radar.frontFastText || '---';
    $('radar-slim-rear-fast').textContent = radar.rearFastText || '---';
    $('radar-slim-patrol').textContent = radar.patrol || 0;
    $('radar-slim-limit').textContent = limit;
    $('radar-slim-front').classList.toggle('locked', lockedAntenna === 'front');
    $('radar-slim-rear').classList.toggle('locked', lockedAntenna === 'rear');
    show($('radar-slim-front-lock'), lockedAntenna === 'front');
    show($('radar-slim-rear-lock'), lockedAntenna === 'rear');
    const dot = $('radar-status-dot');
    const status = radar.locked ? 'LOCKED' : (radar.on ? 'XMIT' : 'READY');
    dot.classList.toggle('ready', status === 'READY');
    dot.classList.toggle('xmit', status === 'XMIT');
    dot.classList.toggle('locked', status === 'LOCKED');
    dot.title = status;
    dot.setAttribute('aria-label', status);
  }

  function lprWarningText() {
    const alerts = [].concat(hud.lpr.frontAlerts || [], hud.lpr.rearAlerts || []);
    const flags = alerts.filter((item, index) => alerts.indexOf(item) === index);
    return flags.length ? flags.join(' · ') : '';
  }

  function renderCompact() {
    if (!$('compact-monitor')) return;
    const officer = state.officer || {};
    $('compact-dept').textContent = officer.department || 'LSPD';
    $('compact-unit').textContent = 'UNIT ' + (officer.unit || officer.badge || '923');
    $('compact-duty').textContent = dutyLabel(state.duty);
    const call = state.activeCall;
    if (call) {
      $('compact-call-title').textContent = call.title || call.type || 'Active call';
      const postal = call.postal || hud.location.postal || '';
      const street = call.street || hud.location.street || '';
      $('compact-call-loc').textContent = call.location || ((postal ? ('Postal ' + postal) : '') + (street ? (', ' + street) : '')) || 'Location pending';
      const priority = call.caution || (call.priority ? ('PRIORITY ' + call.priority) : '');
      $('compact-call-summary').textContent = [priority, call.advisory || ''].filter(Boolean).join(' · ');
    } else {
      $('compact-call-title').textContent = 'No active call';
      $('compact-call-loc').textContent = 'Stand by for dispatch.';
      $('compact-call-summary').textContent = '';
    }
    $('compact-lpr-front').textContent = plateText(hud.lpr.front) || '--------';
    $('compact-lpr-rear').textContent = plateText(hud.lpr.rear) || '--------';
    const warn = lprWarningText();
    show($('compact-lpr-warn'), !!warn);
    $('compact-lpr-warn').textContent = warn || 'CLEAR';
  }

  function renderOverview() {
    const totals = [
      ['CALLS', state.shift.calls], ['STOPS', state.shift.stops], ['CITATIONS', state.shift.citations],
      ['WARNINGS', state.shift.warnings], ['ARRESTS', state.shift.arrests], ['REPORTS', state.shift.reports],
      ['FINES', '$' + (state.shift.fines || 0)], ['PLATES', state.shift.plates], ['HITS', state.shift.hits],
    ];
    if ($('totals')) $('totals').innerHTML = totals.map((item) => '<div><span>' + item[0] + '</span><b>' + item[1] + '</b></div>').join('');
    if ($('backup-row')) $('backup-row').innerHTML = state.backupTypes.map((kind) => '<button data-backup="' + esc(kind) + '">' + esc(kind) + '</button>').join('');
  }

  function renderLpr() {
    $('lpr-front').textContent = plateText(hud.lpr.front);
    $('lpr-rear').textContent = plateText(hud.lpr.rear);
    $('lpr-front-flags').textContent = (hud.lpr.frontAlerts || []).join(' · ');
    $('lpr-rear-flags').textContent = (hud.lpr.rearAlerts || []).join(' · ');
    const history = (state.lprHistory || []).filter((hit) => (hit.alerts || []).length);
    show($('lpr-history'), lprHistoryOpen);
    $('lpr-history').innerHTML = history.map((hit) => '<div class="row"><div><b>' + esc(hit.plate) + '</b> · ' + esc(hit.vehicle || '') + '<div class="muted">' + esc((hit.alerts || []).join(', ')) + '</div></div><span>' + esc(hit.camera || '') + '</span></div>').join('') || '<div class="muted">No non-clean plates in history.</div>';
  }

  function personFlags(person) {
    return state.safetyFlags[(person.name || '').toUpperCase()] || person.safetyFlags || [];
  }

  function personRow(person) {
    const flags = personFlags(person);
    return '<div class="row lookup-row" data-person-open="' + esc(person.name) + '"><div><b>' + esc(person.name) + '</b>' +
      '<div class="muted">DOB ' + esc(person.dob || '—') + ' · ' + esc(person.gender || '—') + ' · License ' + esc(person.license || 'Unknown') + '</div></div>' +
      '<span>' + (person.wanted ? 'WANTED' : (flags.length ? esc(flags.join(', ')) : '')) + '</span></div>';
  }

  function personCard(person) {
    const flags = personFlags(person);
    const repeat = person.repeatOffender || { count: 0, history: [] };
    return '<article class="person-card"><div class="kicker">PERSON</div><h3>' + esc(person.name) + '</h3>' +
      '<p>DOB ' + esc(person.dob || '—') + ' · ' + esc(person.gender || '—') + '</p>' +
      '<p>License: ' + esc(person.license || 'Unknown') + '</p>' +
      '<p>Wanted: ' + (person.wanted ? 'YES' : 'No') + ' · Warrants: ' + esc((person.warrants || []).join(', ') || 'None') + '</p>' +
      '<p>Parole: ' + (person.parole ? 'Yes' : 'No') + ' · Probation: ' + (person.probation ? 'Yes' : 'No') + '</p>' +
      '<p><b>Repeat Offender:</b> ' + (repeat.count || 0) + ' prior contacts</p>' +
      '<div class="flags">' + state.safetyFlagNames.map((flag) => '<button class="flag' + (flags.indexOf(flag) >= 0 ? ' on' : '') + '" data-flag="' + esc(flag) + '" data-person="' + esc(person.name) + '">' + esc(flag) + '</button>').join('') + '</div>' +
      '<div class="btn-row wrap"><button data-vehicles="' + esc(person.name) + '">VEHICLES &gt;</button>' +
      '<button data-prefill="Citation" data-person="' + esc(person.name) + '">Cite</button>' +
      '<button data-prefill="Warning" data-person="' + esc(person.name) + '">Warn</button>' +
      '<button data-prefill="Arrest report" data-person="' + esc(person.name) + '">Arrest</button>' +
      '<button data-prefill="Incident report" data-person="' + esc(person.name) + '">Incident Report</button></div>' +
      ((repeat.history || []).slice(-4).map((item) => '<div class="muted">' + esc(item.time) + ' · ' + esc(item.type) + ' · ' + esc(item.summary || '') + '</div>').join('')) +
      '</article>';
  }

  function vehicleCard(vehicle) {
    return '<article class="vehicle-card"><div class="kicker">PLATE</div><h3>' + esc(vehicle.plate) + '</h3>' +
      '<p>' + esc(vehicle.color || '') + ' ' + esc(vehicle.model || '') + '</p>' +
      '<p>Owner: ' + esc(vehicle.owner || 'Unknown') + '</p>' +
      '<p>Reg: ' + esc(vehicle.registration || '—') + ' · Ins: ' + esc(vehicle.insurance || '—') + '</p>' +
      '<p>' + esc((vehicle.alerts || []).join(', ') || 'CLEAR') + '</p>' +
      '<div class="btn-row wrap"><button data-owner="' + esc(vehicle.owner || '') + '">OWNER &gt;</button>' +
      '<button data-cite-plate="' + esc(vehicle.plate) + '">CITE PLATE</button></div></article>';
  }

  function nearbyVehiclesOnly(list) {
    return (list || []).filter((vehicle) => Number(vehicle.distance) <= 25);
  }

  function refreshNearbySuggest() {
    if (!inGame) {
      nearbySuggest = {
        nearby: nearbyVehiclesOnly(state.vehicles),
        lprPlate: hud.lpr.front || '',
        suggestPlate: hud.lpr.front || ((nearbyVehiclesOnly(state.vehicles)[0] || {}).plate || ''),
        source: hud.lpr.front ? 'lpr' : 'nearby',
      };
      renderLookup();
      return;
    }
    nui('lookupSuggest').then((result) => {
      nearbySuggest = {
        nearby: result.nearby || [],
        lprPlate: result.lprPlate || '',
        suggestPlate: result.suggestPlate || '',
        source: result.source || null,
      };
      renderLookup();
    });
  }

  function renderLookup() {
    const query = ($('lookup-q') && $('lookup-q').value) || '';
    $('detect-label').textContent = query ? (state.mode === 'all' ? 'AUTO-DETECT' : state.mode.toUpperCase() + ' ONLY') : 'NEARBY ONLY';
    const nearby = nearbySuggest.nearby || [];
    const chips = [];
    if (nearbySuggest.suggestPlate) {
      chips.push('<button data-quick-plate="' + esc(nearbySuggest.suggestPlate) + '">Quick-fill ' + esc(nearbySuggest.suggestPlate) + (nearbySuggest.source === 'lpr' ? ' · LPR' : ' · nearby') + '</button>');
    }
    nearby.forEach((vehicle) => {
      if (vehicle.plate !== nearbySuggest.suggestPlate) {
        chips.push('<button data-quick-plate="' + esc(vehicle.plate) + '">' + esc(vehicle.plate) + ' · ' + Math.round(vehicle.distance || 0) + ' m</button>');
      }
    });
    $('lookup-nearby').innerHTML = chips.join('') || '<span class="muted">No nearby vehicle to auto-fill. Type a plate or name to search history.</span>';
    $('recent').innerHTML = (state.recentSearches || []).map((q) => '<button data-recent="' + esc(q) + '">' + esc(q) + '</button>').join('');
    const people = lookup.people || [];
    const vehicles = lookup.vehicles || [];
    if (lookupPerson) {
      const person = people.find((item) => item.name === lookupPerson) || lookupPersonRecord;
      $('lookup-results').innerHTML = '<button type="button" class="lookup-back" id="btn-lookup-back">BACK TO RESULTS</button>' +
        (person ? personCard(person) : '<div class="muted">Person record is no longer in these results.</div>');
      return;
    }
    if (lookupVehicle) {
      const vehicle = vehicles.find((item) => item.plate === lookupVehicle);
      $('lookup-results').innerHTML = '<button type="button" class="lookup-back" id="btn-lookup-back">BACK TO RESULTS</button>' +
        (vehicle ? vehicleCard(vehicle) : '<div class="muted">Plate record is no longer in these results.</div>');
      return;
    }
    $('lookup-results').innerHTML = (people.map(personRow).join('') || '<div class="muted">No people matched.</div>') +
      (vehicles.map((vehicle) => '<div class="row lookup-row" data-plate-open="' + esc(vehicle.plate) + '"><div><b>' + esc(vehicle.plate) + '</b><div class="muted">' + esc(vehicle.color || '') + ' ' + esc(vehicle.model || '') + ' · ' + esc(vehicle.owner || 'Unknown') + '</div></div><span>' + esc((vehicle.alerts || []).join(', ') || 'CLEAR') + '</span></div>').join('') || '<div class="muted">No plates matched.</div>');
  }

  function partyFields(role, party) {
    const key = role.toLowerCase();
    return '<div class="party-card"><h4>' + role.toUpperCase() + '</h4>' +
      '<input id="ed-' + key + '-name" placeholder="Name" value="' + esc(party.name) + '" />' +
      '<input id="ed-' + key + '-dob" placeholder="DOB / ID" value="' + esc(party.dob || party.id) + '" />' +
      '<input id="ed-' + key + '-notes" placeholder="Notes / contact" value="' + esc(party.notes) + '" /></div>';
  }

  function attachedArrestHtml(ids, editable) {
    const rows = (ids || []).map((id) => {
      const arrest = findRecord(id);
      if (!arrest) return '';
      return '<div class="attach-row" data-open="' + esc(arrest.id) + '"><div><b>' + esc(arrest.recordNumber || arrest.id) + '</b> · ' + esc(arrest.subject || '') +
        '<div class="muted">' + esc(chargesSummary(arrest) || 'No charges listed') + '</div></div>' +
        (editable ? '<button class="detach" data-detach-arrest="' + esc(arrest.id) + '" type="button">×</button>' : '') + '</div>';
    }).join('');
    return rows || '<div class="muted">No arrest reports attached.</div>';
  }

  function chargeSectionHtml() {
    const catalog = chargeCatalog();
    const q = (chargeQuery || '').toLowerCase();
    const matches = q ? catalog.filter((charge) => charge.name.toLowerCase().indexOf(q) >= 0).slice(0, 8) : [];
    return '<div class="charge-panel"><h4>CHARGES</h4>' +
      '<div class="charge-search"><input id="ed-charge-q" placeholder="Type a charge to add" value="' + esc(chargeQuery) + '" autocomplete="off" />' +
      '<div id="ed-charge-suggest" class="charge-suggest">' + matches.map((charge) => '<button type="button" data-add-charge="' + esc(charge.name) + '" data-fine="' + (charge.fine || 0) + '">' + esc(charge.name) + ' ($' + (charge.fine || 0) + ')</button>').join('') + '</div></div>' +
      '<div class="charge-list">' + ((editor.charges || []).map((charge, index) => '<div class="charge-row"><span>' + esc(charge.name) + ' · $' + (charge.fine || 0) + '</span><button type="button" data-remove-charge="' + index + '">×</button></div>').join('') || '<div class="muted">No charges added.</div>') + '</div>' +
      '<div class="btn-row wrap"><button id="btn-see-charges" type="button">See All Charges</button><button id="btn-add-charge" type="button">ADD CUSTOM CHARGE</button></div>' +
      '<div class="muted" id="ed-charge-total">Total $' + chargeTotal(editor.charges) + '</div></div>';
  }

  function optionsMenuHtml() {
    if (!optionsOpen) return '';
    const templates = (state.templates || []).map((item) => '<button type="button" data-template="' + esc(item.name) + '">' + esc(item.name) + '</button>').join('');
    return '<div class="options-menu" id="options-menu">' +
      '<div class="kicker">APPLY TEMPLATE</div><div class="submenu">' + (templates || '<div class="muted">No templates</div>') + '</div>' +
      '<button type="button" data-option="case">Set Case #</button>' +
      '<button type="button" data-option="evidence">Add Evidence Item</button>' +
      (editor.recordType === 'Incident report' ? '<button type="button" data-option="attach">Attach Arrest Report</button>' : '') +
      '<button type="button" data-option="clear">Clear Draft</button>' +
      '<div id="option-inline"></div></div>';
  }

  function openEditor(type, prefill) {
    prefill = prefill || {};
    const suspect = partyOf(prefill.suspect || prefill.subject);
    editor = {
      id: prefill.id || null,
      recordType: type,
      recordNumber: prefill.recordNumber || '',
      subject: prefill.subject || suspect.name || '',
      vehicle: prefill.vehicle || '',
      location: prefill.location || hud.location.describe || '',
      summary: prefill.summary || '',
      narrative: prefill.narrative || '',
      disposition: prefill.disposition || '',
      charges: prefill.charges || [],
      caseNumber: prefill.caseNumber || '',
      evidence: prefill.evidence || [],
      attachedArrestIds: prefill.attachedArrestIds || [],
      linkedIncidentId: prefill.linkedIncidentId || '',
      suspect: type === 'Incident report' ? suspect : undefined,
      victim: type === 'Incident report' ? partyOf(prefill.victim) : undefined,
      complainant: type === 'Incident report' ? partyOf(prefill.complainant) : undefined,
    };
    selectedRecord = null;
    optionsOpen = false;
    attachPickerOpen = false;
    chargeQuery = '';
    show($('record-detail'), false);
    show($('cases-view'), false);
    show($('tow-view'), false);
    setTab('records');
    renderEditor(true);
  }

  function syncEditorFields() {
    if (!editor) return;
    if ($('ed-subject')) editor.subject = $('ed-subject').value;
    if ($('ed-vehicle')) editor.vehicle = $('ed-vehicle').value;
    if ($('ed-location')) editor.location = $('ed-location').value;
    if ($('ed-summary')) editor.summary = $('ed-summary').value;
    if ($('ed-narrative')) editor.narrative = $('ed-narrative').value;
    if ($('ed-charge-q')) chargeQuery = $('ed-charge-q').value;
    if (editor.recordType === 'Incident report') {
      editor.suspect = {
        name: ($('ed-suspect-name') && $('ed-suspect-name').value) || '',
        dob: ($('ed-suspect-dob') && $('ed-suspect-dob').value) || '',
        id: ($('ed-suspect-dob') && $('ed-suspect-dob').value) || '',
        notes: ($('ed-suspect-notes') && $('ed-suspect-notes').value) || '',
      };
      editor.victim = {
        name: ($('ed-victim-name') && $('ed-victim-name').value) || '',
        dob: ($('ed-victim-dob') && $('ed-victim-dob').value) || '',
        id: ($('ed-victim-dob') && $('ed-victim-dob').value) || '',
        notes: ($('ed-victim-notes') && $('ed-victim-notes').value) || '',
      };
      editor.complainant = {
        name: ($('ed-complainant-name') && $('ed-complainant-name').value) || '',
        dob: ($('ed-complainant-dob') && $('ed-complainant-dob').value) || '',
        id: ($('ed-complainant-dob') && $('ed-complainant-dob').value) || '',
        notes: ($('ed-complainant-notes') && $('ed-complainant-notes').value) || '',
      };
      editor.subject = editor.suspect.name || editor.subject || '';
    }
    if ($('ed-linked-incident')) editor.linkedIncidentId = $('ed-linked-incident').value;
  }

  function renderEditor(force) {
    const box = $('record-editor');
    if (!editor) {
      show(box, false);
      box.innerHTML = '';
      box.dataset.open = '';
      return;
    }
    if (!force && box.dataset.open === '1' && $('ed-narrative')) {
      show(box, true);
      return;
    }
    show(box, true);
    box.dataset.open = '1';
    const incident = editor.recordType === 'Incident report';
    const arrest = editor.recordType === 'Arrest report';
    const linked = editor.linkedIncidentId ? findRecord(editor.linkedIncidentId) : null;
    box.innerHTML = '<div class="kicker">' + esc(editor.recordType.toUpperCase()) + (editor.recordNumber ? ' · ' + esc(editor.recordNumber) : '') + '</div>' +
      (incident
        ? '<div class="party-grid">' + partyFields('Suspect', partyOf(editor.suspect)) + partyFields('Victim', partyOf(editor.victim)) + partyFields('Complainant', partyOf(editor.complainant)) + '</div>'
        : '<input id="ed-subject" placeholder="Person" value="' + esc(editor.subject || '') + '" />') +
      '<div class="party-grid"><input id="ed-vehicle" placeholder="Vehicle / plate" value="' + esc(editor.vehicle || '') + '" /><input id="ed-location" placeholder="Street and postal" value="' + esc(editor.location || '') + '" /><input id="ed-summary" placeholder="Summary" value="' + esc(editor.summary || '') + '" /></div>' +
      chargeSectionHtml() +
      (incident ? '<div class="attach-panel"><h4>ATTACHED ARREST REPORTS</h4>' + attachedArrestHtml(editor.attachedArrestIds, true) +
        '<div class="btn-row wrap"><button id="btn-attach-existing" type="button">Attach Existing Arrest Report</button><button id="btn-new-arrest" type="button">+ New Arrest Report</button></div>' +
        (attachPickerOpen ? '<div class="picker-list" id="arrest-picker">' + (arrestRecords().filter((item) => (editor.attachedArrestIds || []).indexOf(item.id) < 0).map((item) => '<button type="button" data-attach-arrest="' + esc(item.id) + '">' + esc(item.recordNumber) + ' · ' + esc(item.subject || '') + ' · ' + esc(chargesSummary(item)) + '</button>').join('') || '<div class="muted">No unattached arrest reports.</div>') + '</div>' : '') +
        '</div>' : '') +
      (arrest ? '<div class="link-panel"><h4>LINKED INCIDENT REPORT</h4>' +
        (linked ? '<p><button class="linkish" type="button" data-open="' + esc(linked.id) + '">' + esc(linked.recordNumber) + ' · ' + esc(linked.summary || linked.subject || '') + '</button></p>' : '<p class="muted">Not linked to an incident report.</p>') +
        '<select id="ed-linked-incident"><option value="">Attach to incident report…</option>' +
        incidentRecords().map((item) => '<option value="' + esc(item.id) + '"' + (editor.linkedIncidentId === item.id ? ' selected' : '') + '>' + esc(item.recordNumber) + ' · ' + esc(item.subject || item.summary || '') + '</option>').join('') +
        '</select></div>' : '') +
      '<div class="btn-row wrap"><div class="options-wrap"><button id="btn-options" type="button">OPTIONS</button>' + optionsMenuHtml() + '</div>' +
      '<button id="btn-save-record" class="primary" type="button">SAVE</button>' +
      ((editor.recordType === 'Citation' || editor.recordType === 'Warning' || editor.recordType === 'Incident report')
        ? '<button id="btn-save-print-record" class="primary" type="button">Save and Print</button>'
        : '') +
      '<button id="btn-cancel-editor" type="button">Cancel</button></div>' +
      '<textarea id="ed-narrative" placeholder="Narrative">' + esc(editor.narrative || '') + '</textarea>';
    box.querySelectorAll('input, textarea, select').forEach((field) => {
      field.addEventListener('input', () => {
        syncEditorFields();
        if (field.id === 'ed-charge-q') {
          renderEditor(true);
          const again = $('ed-charge-q');
          if (again) {
            again.focus();
            again.setSelectionRange(again.value.length, again.value.length);
          }
          return;
        }
        nui('saveDraft', { record: editor });
      });
      field.addEventListener('change', () => {
        syncEditorFields();
        nui('saveDraft', { record: editor });
      });
    });
    const chargeBox = $('ed-charge-q');
    if (chargeBox) {
      chargeBox.addEventListener('keydown', (ev) => {
        if (ev.key === 'Enter') {
          ev.preventDefault();
          const first = chargeCatalog().find((charge) => charge.name.toLowerCase().indexOf((chargeQuery || '').toLowerCase()) >= 0);
          if (first) addCharge(first);
        }
      });
    }
  }

  function addCharge(charge) {
    if (!editor || !charge) return;
    syncEditorFields();
    if (!(editor.charges || []).some((item) => item.name === charge.name)) {
      editor.charges = editor.charges || [];
      editor.charges.push({ name: charge.name, fine: Number(charge.fine) || 0 });
    }
    chargeQuery = '';
    nui('saveDraft', { record: editor });
    renderEditor(true);
  }

  function renderChargeModal(filter) {
    const catalog = chargeCatalog();
    const q = (filter || '').toLowerCase();
    const groups = {};
    catalog.forEach((charge) => {
      if (q && charge.name.toLowerCase().indexOf(q) < 0) return;
      const group = charge.group || 'Other';
      groups[group] = groups[group] || [];
      groups[group].push(charge);
    });
    $('charge-modal-body').innerHTML = Object.keys(groups).map((group) => '<div><h4>' + esc(group) + '</h4>' +
      groups[group].map((charge) => '<button type="button" data-add-charge="' + esc(charge.name) + '" data-fine="' + (charge.fine || 0) + '">' + esc(charge.name) + ' · $' + (charge.fine || 0) + '</button>').join('') +
      '</div>').join('') || '<div class="muted">No charges match.</div>';
  }

  function renderRecords() {
    show($('draft-banner'), !!state.draft && !editor);
    show($('record-list'), !editor);
    const toolbar = document.querySelector('#tab-records .search-row');
    if (toolbar) toolbar.classList.toggle('hidden', !!editor);
    const type = $('record-type').value;
    const q = ($('record-q').value || '').toLowerCase();
    const rows = (state.records || []).filter((record) => (!type || record.recordType === type) && (!q || JSON.stringify(record).toLowerCase().indexOf(q) >= 0));
    $('record-list').innerHTML = rows.map((record) => '<div class="row' + (record.voided ? ' void' : '') + '" data-open="' + esc(record.id) + '"><div><b>' + esc(record.recordNumber || '') + '</b> · ' + esc(record.recordType) + '<div class="muted">' + esc(record.subject || (record.suspect && record.suspect.name) || '') + ' · ' + esc(record.summary || '') + '</div></div><span>' + (record.voided ? 'VOID' : esc(record.createdAt || '')) + '</span></div>').join('') || '<div class="muted">No records yet.</div>';
    renderEditor();
  }

  function partyLine(label, party) {
    party = partyOf(party);
    if (!party.name && !party.dob && !party.notes) return '<p>' + label + ': —</p>';
    return '<p>' + label + ': ' + esc(party.name || '—') + (party.dob ? ' · ' + esc(party.dob) : '') + (party.notes ? ' · ' + esc(party.notes) : '') + '</p>';
  }

  function renderDetail(record) {
    selectedRecord = record;
    const box = $('record-detail');
    show(box, true);
    const incident = record.recordType === 'Incident report';
    const arrest = record.recordType === 'Arrest report';
    const linked = record.linkedIncidentId ? findRecord(record.linkedIncidentId) : null;
    box.innerHTML = '<div class="kicker">' + esc(record.recordType) + '</div><h3>' + esc(record.recordNumber) + '</h3>' +
      '<p>Case ' + esc(record.caseNumber || '') + '</p>' +
      (incident
        ? partyLine('Suspect', record.suspect || record.subject) + partyLine('Victim', record.victim) + partyLine('Complainant', record.complainant)
        : '<p>' + esc(record.subject || '') + ' · ' + esc(record.vehicle || '') + '</p>') +
      '<p>' + esc(record.location || '') + '</p><p>' + esc(record.summary || '') + '</p><p>$' + (record.fine || 0) + '</p>' +
      '<div class="charge-panel"><h4>CHARGES</h4>' + (((record.charges || []).map((charge) => '<div class="charge-row"><span>' + esc(charge.name) + ' · $' + (charge.fine || 0) + '</span></div>').join('')) || '<div class="muted">No charges listed.</div>') + '</div>' +
      (incident ? '<div class="attach-panel"><h4>ATTACHED ARREST REPORTS</h4>' + attachedArrestHtml(record.attachedArrestIds, true) +
        '<div class="btn-row wrap"><button type="button" data-edit="' + esc(record.id) + '">Attach Existing Arrest Report</button><button type="button" id="btn-detail-new-arrest">+ New Arrest Report</button></div></div>' : '') +
      (arrest ? '<div class="link-panel"><h4>LINKED INCIDENT REPORT</h4>' +
        (linked ? '<p><button class="linkish" type="button" data-open="' + esc(linked.id) + '">' + esc(linked.recordNumber) + '</button></p>' : '<p class="muted">Not linked.</p>') +
        '<select id="detail-linked-incident" data-arrest-id="' + esc(record.id) + '"><option value="">Attach to incident report…</option>' +
        incidentRecords().map((item) => '<option value="' + esc(item.id) + '"' + (record.linkedIncidentId === item.id ? ' selected' : '') + '>' + esc(item.recordNumber) + '</option>').join('') +
        '</select></div>' : '') +
      '<pre>' + esc(record.narrative || '') + '</pre>' +
      (record.courtOutcome ? '<p>SIMULATED COURT: ' + esc(record.courtOutcome) + '</p>' : '') +
      '<div class="btn-row wrap"><button data-edit="' + esc(record.id) + '">EDIT</button>' +
      '<button data-void="' + esc(record.id) + '">' + (record.voided ? 'RESTORE' : 'VOID') + '</button>' +
      '<button data-delete="' + esc(record.id) + '" class="danger">DELETE</button>' +
      '<button data-print="' + esc(record.id) + '">PRINT</button>' +
      ((record.recordType === 'Citation' || record.recordType === 'Arrest report') ? '<button data-court="' + esc(record.id) + '">REVIEW / HOLD HEARING</button>' : '') +
      '</div>';
  }

  function renderDispatch() {
    const call = state.activeCall;
    const elapsed = state.callStarted ? Math.max(0, Math.floor(Date.now() / 1000) - state.callStarted) : 0;
    const mm = String(Math.floor(elapsed / 60)).padStart(2, '0');
    const ss = String(elapsed % 60).padStart(2, '0');
    const assigned = state.callStarted ? new Date(state.callStarted * 1000) : null;
    $('my-call').innerHTML = call
      ? '<div class="kicker">MY CALL</div><span class="active-pill">ACTIVE</span><h3>' + esc(call.type || call.title || 'Call') + '</h3><p>' + esc(call.location || '') + '</p><p class="muted">' + esc(call.distance || '0.4 mi') + ' · ETA ' + esc(call.eta || '1 min') + '</p>'
      : '<div class="kicker">MY CALL</div><p class="muted">No assigned call.</p>';
    const board = [];
    if (state.offeredCall) board.push({ type: state.offeredCall.type, location: state.offeredCall.location, meta: 'OFFERED', accept: true });
    (state.availableCalls || []).forEach((item) => board.push(item));
    $('available-calls').innerHTML = board.map((item) => '<div class="row"><div><b>' + esc(item.type || item.title || 'Call') + '</b><div class="muted">' + esc(item.location || '') + '</div></div><span>' + esc(item.meta || 'BOARD') + '</span></div>').join('') || '<div class="muted">No available calls.</div>';
    if (state.offeredCall) $('available-calls').innerHTML += '<button id="btn-accept" class="primary">ACCEPT CALL</button>';
    show($('call-active-pill'), !!call);
    $('call-type').textContent = call ? (call.type || call.title || 'Active call') : 'No active call';
    $('call-loc').textContent = call ? (call.street || call.location || '') : 'Stand by for dispatch.';
    $('call-cross').textContent = call ? ((call.crossStreet || '') + (call.postal ? ' · Postal ' + call.postal : '')) : '';
    $('call-advisory').textContent = call ? (call.advisory || call.details || '') : '';
    $('call-caution').textContent = call ? (call.caution || '') : '';
    $('call-suspect').textContent = call ? (call.suspect || call.subject || 'No suspect description.') : 'No suspect description.';
    $('call-meta').textContent = call ? ((hud.location.describe || '') + ' · ' + (call.distance || '0.4 mi') + ' · ETA ' + (call.eta || '1 min')) : (hud.location.describe || '');
    $('call-asg').textContent = assigned ? ('ASG ' + String(assigned.getHours()).padStart(2, '0') + ':' + String(assigned.getMinutes()).padStart(2, '0')) : 'ASG --:--';
    $('call-timer').textContent = call ? (mm + ':' + ss) : '00:00';
    $('call-updates').innerHTML = call
      ? '<div class="row"><div>' + esc(call.advisory || 'Call assigned.') + '</div><span>NOW</span></div>'
      : '<div class="muted">No updates.</div>';
    const primary = [
      ['En Route', 'EN ROUTE'],
      ['On Scene', 'ON SCENE >'],
      ['Traffic Stop', 'TRAFFIC STOP'],
      ['In Service', 'CLEAR / AVAIL'],
      ['Pursuit', 'PURSUIT'],
      ['Backup', 'REQ BACKUP'],
    ];
    const extra = moreStatus ? (state.dutyStatuses || []).map((status) => [status, String(status).toUpperCase()]) : [];
    $('duty-row').innerHTML = primary.concat(extra).map((item) => '<button data-duty="' + esc(item[0]) + '">' + esc(item[1]) + '</button>').join('') +
      '<button id="btn-more-status" type="button">MORE STATUS v</button>';
  }

  function mapLayout(w, h) {
    const scale = Math.min(w / MAP_CAL.size, h / MAP_CAL.size);
    const dw = MAP_CAL.size * scale;
    const dh = MAP_CAL.size * scale;
    return { x: (w - dw) / 2, y: (h - dh) / 2, scale: scale, w: dw, h: dh };
  }

  function baseProject(x, y, w, h) {
    const layout = mapLayout(w, h);
    const px = MAP_CAL.ax * (Number(x) || 0) + MAP_CAL.bx;
    const py = MAP_CAL.ay * (Number(y) || 0) + MAP_CAL.by;
    return [layout.x + px * layout.scale, layout.y + py * layout.scale];
  }

  function project(x, y, w, h) {
    const base = baseProject(x, y, w, h);
    const cx = w / 2;
    const cy = h / 2;
    return [
      cx + (base[0] - cx) * mapView.zoom + mapView.panX,
      cy + (base[1] - cy) * mapView.zoom + mapView.panY,
    ];
  }

  function clampMap() {
    const canvas = $('patrol-map');
    const maxX = canvas.width * 0.7;
    const maxY = canvas.height * 0.7;
    mapView.panX = Math.max(-maxX, Math.min(maxX, mapView.panX));
    mapView.panY = Math.max(-maxY, Math.min(maxY, mapView.panY));
    mapView.zoom = Math.max(0.6, Math.min(3.2, mapView.zoom));
  }

  function centerOnUnit() {
    mapView.followUnit = true;
    mapView.panX = 0;
    mapView.panY = 0;
    const canvas = $('patrol-map');
    const unit = baseProject(hud.location.x || 0, hud.location.y || 0, canvas.width, canvas.height);
    mapView.panX = (canvas.width / 2) - (canvas.width / 2 + (unit[0] - canvas.width / 2) * mapView.zoom);
    mapView.panY = (canvas.height / 2) - (canvas.height / 2 + (unit[1] - canvas.height / 2) * mapView.zoom);
    clampMap();
    drawMap();
  }

  function drawMap() {
    const canvas = $('patrol-map');
    const ctx = canvas.getContext('2d');
    const w = canvas.width, h = canvas.height;
    if (mapView.followUnit) {
      const unit = baseProject(hud.location.x || 0, hud.location.y || 0, w, h);
      mapView.panX = (w / 2) - (w / 2 + (unit[0] - w / 2) * mapView.zoom);
      mapView.panY = (h / 2) - (h / 2 + (unit[1] - h / 2) * mapView.zoom);
      clampMap();
    }
    ctx.fillStyle = '#071422';
    ctx.fillRect(0, 0, w, h);
    ctx.save();
    ctx.translate(mapView.panX, mapView.panY);
    ctx.translate(w / 2, h / 2);
    ctx.scale(mapView.zoom, mapView.zoom);
    ctx.translate(-w / 2, -h / 2);
    const layout = mapLayout(w, h);
    if (mapImage.complete && mapImage.naturalWidth) {
      ctx.drawImage(mapImage, layout.x, layout.y, layout.w, layout.h);
    } else {
      ctx.strokeStyle = 'rgba(77,163,255,0.18)';
      for (let x = 0; x < w; x += 40) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke(); }
      for (let y = 0; y < h; y += 40) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
    }
    ctx.restore();
    const player = project(hud.location.x || 0, hud.location.y || 0, w, h);
    ctx.fillStyle = '#4da3ff';
    ctx.beginPath(); ctx.arc(player[0], player[1], 7, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#e8f1ff';
    ctx.fillText('UNIT ' + state.officer.unit, player[0] + 10, player[1] - 8);
    if (state.activeCall && state.activeCall.x) {
      const pin = project(state.activeCall.x, state.activeCall.y, w, h);
      ctx.fillStyle = '#ff5d6c';
      ctx.beginPath(); ctx.arc(pin[0], pin[1], 7, 0, Math.PI * 2); ctx.fill();
      ctx.fillText('CALL', pin[0] + 10, pin[1] - 8);
    }
  }

  function bindMap() {
    if (mapBound) return;
    const canvas = $('patrol-map');
    if (!canvas) return;
    mapBound = true;
    canvas.addEventListener('mousedown', (ev) => {
      mapView.dragging = true;
      mapView.followUnit = false;
      mapView.lastX = ev.clientX;
      mapView.lastY = ev.clientY;
      canvas.classList.add('grabbing');
    });
    window.addEventListener('mousemove', (ev) => {
      if (!mapView.dragging) return;
      const rect = canvas.getBoundingClientRect();
      const scaleX = canvas.width / rect.width;
      const scaleY = canvas.height / rect.height;
      mapView.panX += (ev.clientX - mapView.lastX) * scaleX;
      mapView.panY += (ev.clientY - mapView.lastY) * scaleY;
      mapView.lastX = ev.clientX;
      mapView.lastY = ev.clientY;
      clampMap();
      drawMap();
    });
    const stopDrag = () => {
      mapView.dragging = false;
      canvas.classList.remove('grabbing');
    };
    window.addEventListener('mouseup', stopDrag);
    canvas.addEventListener('mouseleave', stopDrag);
    canvas.addEventListener('wheel', (ev) => {
      ev.preventDefault();
      mapView.followUnit = false;
      mapView.zoom += ev.deltaY < 0 ? 0.12 : -0.12;
      clampMap();
      drawMap();
    }, { passive: false });
  }

  function renderMap() {
    fillOfficerFields();
    bindMap();
    drawMap();
  }

  function coronerVisible() {
    return !!(state.activeCall || hud.deadNearby);
  }

  function renderCoronerButtons() {
    const on = coronerVisible();
    show($('btn-call-coroner'), on);
    show($('btn-call-coroner-map'), on);
    show($('btn-call-coroner-compact'), on);
  }

  function starSvg() {
    return '<svg class="sa-star" viewBox="0 0 34 34" aria-hidden="true"><polygon fill="#ECCC78" points="17,1.5 20.7,12.1 32,12.1 22.9,18.6 26.5,29.2 17,22.8 7.5,29.2 11.1,18.6 2,12.1 13.3,12.1"/></svg>';
  }

  function wavesSvg() {
    let paths = '';
    for (let i = 0; i < 14; i += 1) {
      const y0 = 70 + i * 17;
      let d = '';
      for (let j = 0; j <= 50; j += 1) {
        const x = j * 10;
        const y = y0 + Math.sin(x / 38 + i * 0.7) * 6 + Math.sin(x / 13) * 1.5;
        d += (j === 0 ? 'M' : 'L') + x + ' ' + y.toFixed(2) + ' ';
      }
      paths += '<path d="' + d + '" fill="none" stroke="rgba(40,90,150,0.13)" stroke-width="1"/>';
    }
    return '<svg class="sa-waves" viewBox="0 0 500 315" preserveAspectRatio="none">' + paths + '</svg>';
  }

  function sealSvg() {
    const cx = 318;
    const cy = 196;
    let ticks = '';
    for (let i = 0; i < 36; i += 1) {
      const a = i * Math.PI / 18;
      ticks += '<line x1="' + (cx + Math.cos(a) * 85) + '" y1="' + (cy + Math.sin(a) * 85) + '" x2="' + (cx + Math.cos(a) * 91) + '" y2="' + (cy + Math.sin(a) * 91) + '" stroke="rgba(22,52,96,0.13)" stroke-width="1"/>';
    }
    let rays = '';
    for (let i = 0; i < 9; i += 1) {
      const a = Math.PI + (i + 0.5) * Math.PI / 9;
      rays += '<line x1="' + (cx + Math.cos(a) * 34) + '" y1="' + (cy - 14 + Math.sin(a) * 34) + '" x2="' + (cx + Math.cos(a) * 46) + '" y2="' + (cy - 14 + Math.sin(a) * 46) + '" stroke="rgba(22,52,96,0.16)" stroke-width="2"/>';
    }
    const ring = 'STATE OF SAN ANDREAS';
    let letters = '';
    for (let i = 0; i < ring.length; i += 1) {
      const a = Math.PI * 0.86 + i * (Math.PI * 1.28 / (ring.length - 1));
      const rx = cx + Math.cos(a) * 73;
      const ry = cy + Math.sin(a) * 73;
      const rot = (a * 180 / Math.PI) + 90;
      letters += '<text x="' + rx + '" y="' + ry + '" fill="rgba(22,52,96,0.14)" font-family="Georgia, serif" font-size="10" font-weight="700" text-anchor="middle" dominant-baseline="middle" transform="rotate(' + rot + ' ' + rx + ' ' + ry + ')">' + ring[i] + '</text>';
    }
    return '<svg class="sa-seal" viewBox="0 0 500 315">' +
      '<circle cx="' + cx + '" cy="' + cy + '" r="92" fill="none" stroke="rgba(22,52,96,0.16)" stroke-width="2"/>' +
      '<circle cx="' + cx + '" cy="' + cy + '" r="84" fill="none" stroke="rgba(22,52,96,0.13)" stroke-width="1"/>' +
      '<circle cx="' + cx + '" cy="' + cy + '" r="62" fill="none" stroke="rgba(22,52,96,0.13)" stroke-width="1"/>' +
      ticks +
      '<path d="M' + (cx - 30) + ' ' + cy + ' A30 30 0 0 1 ' + (cx + 30) + ' ' + cy + ' Z" fill="rgba(22,52,96,0.10)"/>' +
      rays +
      '<polyline points="' + (cx - 60) + ',' + (cy + 30) + ' ' + (cx - 30) + ',' + (cy - 6) + ' ' + (cx - 14) + ',' + (cy + 10) + ' ' + (cx + 12) + ',' + (cy - 18) + ' ' + (cx + 60) + ',' + (cy + 30) + '" fill="none" stroke="rgba(22,52,96,0.16)" stroke-width="2"/>' +
      '<line x1="' + (cx - 62) + '" y1="' + (cy + 36) + '" x2="' + (cx + 62) + '" y2="' + (cy + 36) + '" stroke="rgba(22,52,96,0.16)" stroke-width="2"/>' +
      letters + '</svg>';
  }

  function photoHtml(txd, ghost) {
    if (txd) {
      const src = 'https://nui-img/' + txd + '/' + txd;
      return '<img alt="" src="' + src + '" />';
    }
    if (ghost) return '';
    return '<svg viewBox="0 0 124 156" width="124" height="156" aria-hidden="true"><rect width="124" height="156" fill="url(#none)"/><circle cx="62" cy="54" r="26" fill="#8090A2"/><path d="M14 156 C14 104 110 104 110 156 Z" fill="#8090A2"/></svg>';
  }

  function saChrome(title, dept) {
    return wavesSvg() + sealSvg() +
      '<div class="sa-header"></div><div class="sa-gold-stripe"></div><div class="sa-red-stripe"></div>' +
      '<div class="sa-bottom-red"></div><div class="sa-bottom-gold"></div>' +
      starSvg() +
      '<div class="sa-state">STATE OF SAN ANDREAS</div>' +
      '<div class="sa-title">' + esc(title) + '</div>' +
      '<div class="sa-dept">' + esc(dept) + '</div>';
  }

  function renderLicenseFace(card) {
    const driver = card.driverLicense !== false && card.kind !== 'id' && String(card.title || '').indexOf('IDENTIFICATION') < 0;
    const title = card.title || (driver ? 'DRIVER LICENSE' : 'IDENTIFICATION CARD');
    const dept = card.department || (driver ? 'DEPARTMENT OF MOTOR VEHICLES' : 'IDENTIFICATION BUREAU');
    const txd = card.photoTxd || hud.photoTxd;
    const exp = driver ? (card.exp || card.expiry || '-') : '-';
    const expired = !!card.expired || String(card.status || '').toUpperCase() === 'EXPIRED';
    const statusLine = card.statusLine || '';
    return saChrome(title, dept) +
      '<div class="sa-photo">' + photoHtml(txd, false) + '</div>' +
      (txd ? '<div class="sa-ghost">' + photoHtml(txd, true) + '</div>' : '') +
      '<div class="sa-sign">' + esc(card.signature || '') + '</div>' +
      '<div class="sa-sign-line"></div><div class="sa-sign-cap">SIGNATURE</div>' +
      '<div class="sa-label" style="left:158px;top:76px">' + (driver ? 'DL' : 'ID') + '</div>' +
      '<div class="sa-num">' + esc(card.number || card.licenseNumber || '') + '</div>' +
      (driver ? '<div class="sa-label" style="left:318px;top:76px">CLASS</div><div class="sa-value" style="left:350px;top:71px">C</div>' : '') +
      '<div class="sa-label" style="left:378px;top:76px">EXP</div>' +
      '<div class="sa-value ' + (expired ? 'sa-red' : 'sa-navy') + '" style="left:404px;top:73px;font-size:13px">' + esc(exp) + '</div>' +
      '<div class="sa-label" style="left:158px;top:101px">LN</div><div class="sa-value" style="left:178px;top:96px">' + esc(card.last || '') + '</div>' +
      '<div class="sa-label" style="left:158px;top:122px">FN</div><div class="sa-value" style="left:178px;top:117px">' + esc(card.first || '') + '</div>' +
      '<div class="sa-label" style="left:158px;top:145px">ADDRESS</div><div class="sa-value" style="left:158px;top:157px;font-size:13px">' + esc(card.address || '') + '</div>' +
      '<div class="sa-label" style="left:158px;top:182px">DOB</div><div class="sa-value sa-red" style="left:184px;top:177px">' + esc(card.dob || '') + '</div>' +
      '<div class="sa-label" style="left:312px;top:182px">SEX</div><div class="sa-value" style="left:336px;top:177px">' + esc(card.sex || '') + '</div>' +
      '<div class="sa-label" style="left:158px;top:206px">ISS</div><div class="sa-value" style="left:180px;top:203px;font-size:13px">' + esc(driver ? (card.iss || card.issued || '-') : '-') + '</div>' +
      (statusLine ? '<div class="sa-status">' + esc(statusLine) + '</div>' : '');
  }

  function documentList(docs) {
    if (!docs) return [];
    if (Array.isArray(docs)) return docs.filter(Boolean);
    return Object.keys(docs)
      .filter((key) => /^\d+$/.test(key))
      .sort((a, b) => Number(a) - Number(b))
      .map((key) => docs[key])
      .filter(Boolean);
  }

  function cardCanInteract() {
    return !!hud.cardInteractive || !!hud.expanded || !!hud.interactive || (!inGame && (preview === 'docs' || preview === 'id' || !!hud.expanded));
  }

  function currentDocuments() {
    return documentList(hud.documents);
  }

  function setDocIndex(index) {
    const docs = currentDocuments();
    if (!docs.length) return;
    const next = Math.max(1, Math.min(docs.length, Number(index) || 1));
    hud.documents = docs;
    hud.docIndex = next;
    renderCard();
  }

  function cycleDocuments(direction) {
    const docs = currentDocuments();
    if (docs.length <= 1) return;
    const count = docs.length;
    const current = hud.docIndex || 1;
    const delta = direction < 0 ? -1 : 1;
    hud.documents = docs;
    hud.docIndex = ((current - 1 + delta) % count + count) % count + 1;
    if (inGame) nui('cycleDocs', { direction: delta });
    renderCard();
  }

  function renderDocFace(item) {
    if (item.kind === 'registration' || item.kind === 'insurance') {
      const ins = item.kind === 'insurance';
      const title = item.label || (ins ? 'PROOF OF INSURANCE' : 'VEHICLE REGISTRATION');
      const dept = ins ? 'INSURANCE VERIFICATION' : 'DEPARTMENT OF MOTOR VEHICLES';
      const big = ins ? (item.policy || '-') : (item.plate || '-');
      const fields = ins
        ? [['INSURER', item.insurer], ['PLATE', item.plate], ['INSURED', item.owner], ['EXP', item.expiry], ['STATUS', item.status]]
        : [['OWNER', item.owner], ['MODEL', item.model], ['COLOR', item.color], ['EXP', item.expiry], ['STATUS', item.status]];
      let html = saChrome(title, dept) +
        '<div class="sa-label" style="left:26px;top:80px">' + (ins ? 'POLICY' : 'PLATE') + '</div>' +
        '<div class="sa-num" style="left:26px;top:94px;font-size:30px">' + esc(big) + '</div>';
      fields.forEach((pair, i) => {
        const x = 26 + (i % 2) * 235;
        const y = 140 + Math.floor(i / 2) * 41;
        html += '<div class="sa-label" style="left:' + x + 'px;top:' + y + 'px">' + pair[0] + '</div>' +
          '<div class="sa-value" style="left:' + x + 'px;top:' + (y + 12) + 'px;font-size:14px">' + esc(pair[1] || '-') + '</div>';
      });
      return html;
    }
    return renderLicenseFace(item);
  }

  function trayNotes(docs) {
    const notes = [];
    (docs || []).forEach((item) => {
      if (item && item.produced === false && item.note) notes.push(item.note);
    });
    return notes;
  }

  function renderCard() {
    const cardEl = $('id-card');
    const docs = currentDocuments();
    const card = hud.card;
    if (!card && !docs.length) {
      show(cardEl, false);
      return;
    }
    if (docs.length) hud.documents = docs;
    show(cardEl, true);
    const interactive = cardCanInteract();
    hud.cardInteractive = interactive;
    cardEl.classList.toggle('interactive', interactive);
    cardEl.classList.toggle('drag', interactive);
    show($('card-close'), interactive);
    const body = $('card-body');
    const count = docs.length || 1;
    const index = docs.length ? Math.max(1, Math.min(count, hud.docIndex || 1)) : 1;
    hud.docIndex = index;
    const item = docs.length ? (docs[index - 1] || docs[0]) : card;
    if (docs.length && item && item.produced === false && (item.kind === 'registration' || item.kind === 'insurance')) {
      body.innerHTML = saChrome(item.label || 'DOCUMENT', 'STATE OF SAN ANDREAS') +
        '<div class="sa-status" style="top:120px">' + esc(item.note || 'NOT PRODUCED') + '</div>';
    } else if (docs.length) {
      body.innerHTML = renderDocFace(item || {});
    } else {
      body.innerHTML = renderLicenseFace(card);
    }
    const title = (item && (item.label || item.title)) || 'DRIVER LICENSE';
    $('doc-count').textContent = index + '/' + count + '  ' + title;
    $('doc-seat').textContent = hud.cardSeat || 'ON FOOT';
    const notes = docs.length ? trayNotes(docs) : [];
    $('doc-notes').innerHTML = notes.map((note) => '<div>' + esc(note) + '</div>').join('');
    const canCycle = docs.length > 1;
    const prev = $('doc-prev');
    const next = $('doc-next');
    prev.disabled = !canCycle;
    next.disabled = !canCycle;
    show(prev, canCycle);
    show(next, canCycle);
    const tabs = $('doc-tabs');
    if (tabs) {
      tabs.innerHTML = canCycle ? docs.map((doc, i) => {
        const label = doc.kind === 'insurance' ? 'INSURANCE' : (doc.kind === 'registration' ? 'REGISTRATION' : 'LICENSE');
        return '<button type="button" data-doc-index="' + (i + 1) + '"' + (i + 1 === index ? ' class="on"' : '') + '>' + label + '</button>';
      }).join('') : '';
    }
    show($('card-cycle'), true);
  }

  function render() {
    renderMonitor();
    renderOverview();
    renderLpr();
    renderLookup();
    renderRecords();
    renderDispatch();
    if (state.tab === 'map') renderMap();
    if (state.tab === 'settings') fillOfficerFields();
    renderCoronerButtons();
    applyRadarStyle();
    renderCard();
    const now = new Date();
    $('top-clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  // Matches Delib-Police-Computer PrintSounds: play the full recording once, no loop.
  // Default volume is SoundVolume 1.0 * PrintSoundVolume 0.4.
  const PRINT_SOUND_VOLUME = 0.4;
  let printAudio = null;
  function playPrint() {
    try {
      if (printAudio && !printAudio.paused && !printAudio.ended) return;
      printAudio = new Audio('sounds/printer.ogg');
      printAudio.loop = false;
      printAudio.volume = PRINT_SOUND_VOLUME;
      const started = printAudio.play();
      if (started && started.catch) started.catch(() => {});
    } catch (e) {}
  }

  function closeWorkspace() {
    if (hud.expanded) {
      hud.expanded = false;
      hud.workspaceOpen = true;
      hud.monitorVisible = true;
      if (inGame) nui('collapse');
      render();
      return;
    }
    if (inGame) nui('close');
    else {
      hud.workspaceOpen = false;
      hud.monitorVisible = false;
      render();
    }
  }

  function persistLocalRecord(record) {
    const copy = JSON.parse(JSON.stringify(record));
    if (!copy.id) copy.id = String(Date.now());
    if (!copy.recordNumber) copy.recordNumber = copy.recordType === 'Incident report' ? 'LSPD20260002' : (copy.recordType === 'Arrest report' ? 'ARR-20261228-0002' : 'CIT-20261228-0002');
    const index = state.records.findIndex((item) => item.id === copy.id);
    if (index >= 0) state.records[index] = copy;
    else state.records.unshift(copy);
    if (copy.recordType === 'Incident report') {
      (copy.attachedArrestIds || []).forEach((id) => {
        const arrest = findRecord(id);
        if (arrest) arrest.linkedIncidentId = copy.id;
      });
    }
    if (copy.recordType === 'Arrest report' && copy.linkedIncidentId) {
      const incident = findRecord(copy.linkedIncidentId);
      if (incident) {
        incident.attachedArrestIds = incident.attachedArrestIds || [];
        if (incident.attachedArrestIds.indexOf(copy.id) < 0) incident.attachedArrestIds.push(copy.id);
      }
    }
    return copy;
  }

  function ensureEditorId() {
    if (editor && !editor.id) {
      const chars = '0123456789abcdef';
      let id = '';
      for (let i = 0; i < 32; i += 1) id += chars[Math.floor(Math.random() * 16)];
      editor.id = id;
    }
  }

  function saveEditor(printNow) {
    if (!editor) return null;
    syncEditorFields();
    ensureEditorId();
    editor.fine = chargeTotal(editor.charges);
    if (editor.recordType === 'Incident report') editor.attachedArrestIds = editor.attachedArrestIds || [];
    if (editor.recordType === 'Arrest report') editor.linkedIncidentId = editor.linkedIncidentId || '';
    if (printNow) editor.printNow = true;
    else delete editor.printNow;
    nui('saveRecord', { record: editor, printNow: !!printNow });
    if (!inGame) {
      const saved = persistLocalRecord(editor);
      if (printNow) {
        saved.printed = true;
        saved.printedAt = saved.createdAt || '';
        playPrint();
      }
      return saved;
    }
    return editor;
  }

  function startNewArrestFromIncident() {
    if (!editor && selectedRecord && selectedRecord.recordType === 'Incident report') {
      editor = JSON.parse(JSON.stringify(selectedRecord));
    }
    if (!editor || editor.recordType !== 'Incident report') return;
    const saved = saveEditor();
    const incident = saved || editor;
    const suspect = partyOf(incident.suspect || incident.subject);
    openEditor('Arrest report', {
      subject: suspect.name,
      vehicle: incident.vehicle,
      location: incident.location,
      caseNumber: incident.caseNumber,
      summary: incident.summary,
      charges: incident.charges || [],
      linkedIncidentId: incident.id,
    });
  }

  document.querySelectorAll('.tab').forEach((btn) => btn.addEventListener('click', () => setTab(btn.dataset.tab)));
  $('btn-new-report').addEventListener('click', () => openEditor('Incident report', { location: state.activeCall && state.activeCall.location }));
  $('btn-new-arrest').addEventListener('click', () => openEditor('Arrest report', { location: state.activeCall && state.activeCall.location, subject: state.activeCall && (state.activeCall.suspect || state.activeCall.subject) }));
  $('btn-waypoint').addEventListener('click', () => state.activeCall && nui('waypoint', { x: state.activeCall.x, y: state.activeCall.y }));
  $('btn-waypoint-right').addEventListener('click', () => state.activeCall && nui('waypoint', { x: state.activeCall.x, y: state.activeCall.y }));
  $('btn-quick-run').addEventListener('click', () => {
    $('lookup-q').value = $('quick-q').value;
    setTab('lookup');
    $('btn-search').click();
  });
  $('btn-lpr-history').addEventListener('click', () => { lprHistoryOpen = !lprHistoryOpen; renderLpr(); });
  $('btn-lpr-toggle').addEventListener('click', () => {
    hud.lpr.frontOn = !hud.lpr.frontOn;
    hud.lpr.rearOn = hud.lpr.frontOn;
    nui('toggleLpr');
    render();
  });
  $('btn-scale-up').addEventListener('click', () => { mdtScale = Math.min(0.7, mdtScale + 0.04); render(); });
  $('btn-scale-down').addEventListener('click', () => { mdtScale = Math.max(0.22, mdtScale - 0.04); render(); });
  $('btn-bright-up').addEventListener('click', () => { brightness = Math.min(1.3, brightness + 0.08); render(); });
  $('btn-bright-down').addEventListener('click', () => { brightness = Math.max(0.55, brightness - 0.08); render(); });
  $('btn-power').addEventListener('click', () => closeWorkspace());
  $('btn-tools-cases').addEventListener('click', () => { setTab('records'); $('btn-cases').click(); });
  $('btn-tools-tow').addEventListener('click', () => { setTab('records'); $('btn-tow').click(); });
  $('btn-end-call').addEventListener('click', () => {
    $('confirm-text').textContent = 'End the active call and return to In Service?';
    show($('confirm'), true);
    confirmAction = () => nui('endCall');
  });
  $('confirm-yes').addEventListener('click', () => { show($('confirm'), false); if (confirmAction) confirmAction(); });
  $('confirm-no').addEventListener('click', () => show($('confirm'), false));
  $('btn-center-unit').addEventListener('click', () => centerOnUnit());
  $('charge-modal-close').addEventListener('click', () => show($('charge-modal'), false));
  $('charge-modal-q').addEventListener('input', () => renderChargeModal($('charge-modal-q').value));
  $('charge-modal').addEventListener('click', (ev) => {
    if (ev.target.id === 'charge-modal') show($('charge-modal'), false);
    if (ev.target.dataset.addCharge) {
      addCharge({ name: ev.target.dataset.addCharge, fine: Number(ev.target.dataset.fine) || 0 });
      show($('charge-modal'), false);
    }
  });
  document.body.addEventListener('click', (ev) => {
    const t = ev.target.closest('[data-create], [data-backup], [data-duty], [data-mode], [data-recent], [data-flag], [data-vehicles], [data-owner], [data-prefill], [data-cite-plate], [data-open], [data-void], [data-delete], [data-print], [data-court], [data-edit], [data-quick-plate], [data-person-open], [data-plate-open], [data-paper], [data-detach-arrest], [data-attach-arrest], [data-add-charge], [data-remove-charge], [data-template], [data-option], #btn-accept, #btn-detail-new-arrest, #btn-lookup-back, #btn-call-coroner, #btn-call-coroner-map, #btn-call-coroner-compact') || ev.target;
    if (t.dataset.create) openEditor(t.dataset.create);
    if (t.dataset.backup) nui('requestBackup', { kind: t.dataset.backup });
    if (t.id === 'btn-more-status') { moreStatus = !moreStatus; renderDispatch(); }
    if (t.dataset.duty === 'Backup') nui('requestBackup', { kind: 'Code 3' });
    else if (t.dataset.duty) {
      if (t.dataset.duty === 'In Service' && state.activeCall) {
        $('confirm-text').textContent = 'Set In Service and end the active call?';
        show($('confirm'), true);
        confirmAction = () => { nui('endCall'); nui('setDuty', { status: 'In Service' }); };
      } else nui('setDuty', { status: t.dataset.duty });
    }
    if (t.dataset.mode) {
      state.mode = t.dataset.mode;
      document.querySelectorAll('.mode').forEach((btn) => btn.classList.toggle('active', btn.dataset.mode === state.mode));
    }
    if (t.dataset.recent) { $('lookup-q').value = t.dataset.recent; $('btn-search').click(); }
    if (t.dataset.quickPlate) { $('lookup-q').value = t.dataset.quickPlate; $('btn-search').click(); }
    if (t.dataset.personOpen) {
      lookupPerson = t.dataset.personOpen;
      lookupVehicle = null;
      lookupPersonRecord = (lookup.people || []).find((person) => person.name === lookupPerson) || null;
      renderLookup();
      return;
    }
    if (t.dataset.plateOpen) {
      lookupVehicle = t.dataset.plateOpen;
      lookupPerson = null;
      renderLookup();
      return;
    }
    if (t.id === 'btn-lookup-back') {
      lookupPerson = null;
      lookupVehicle = null;
      lookupPersonRecord = null;
      renderLookup();
      return;
    }
    if (t.dataset.flag) {
      const flags = state.safetyFlags[(t.dataset.person || '').toUpperCase()] || [];
      const turningOn = flags.indexOf(t.dataset.flag) < 0;
      $('confirm-text').textContent = (turningOn ? 'Set ' : 'Clear ') + t.dataset.flag + ' on ' + t.dataset.person + '?';
      show($('confirm'), true);
      confirmAction = () => nui('toggleFlag', { name: t.dataset.person, flag: t.dataset.flag });
      return;
    }
    if (t.dataset.vehicles) { $('lookup-q').value = t.dataset.vehicles; state.mode = 'plates'; $('btn-search').click(); }
    if (t.dataset.owner) { $('lookup-q').value = t.dataset.owner; state.mode = 'people'; setTab('lookup'); $('btn-search').click(); }
    if (t.dataset.prefill) openEditor(t.dataset.prefill, { subject: t.dataset.person, suspect: { name: t.dataset.person } });
    if (t.dataset.citePlate) openEditor('Citation', { vehicle: t.dataset.citePlate });
    if (t.dataset.detachArrest) {
      ev.preventDefault();
      ev.stopPropagation();
      const arrestId = t.dataset.detachArrest;
      const incidentId = (editor && editor.id) || (selectedRecord && selectedRecord.id);
      if (editor && editor.recordType === 'Incident report') {
        editor.attachedArrestIds = (editor.attachedArrestIds || []).filter((id) => id !== arrestId);
        renderEditor(true);
      }
      if (incidentId) nui('detachArrest', { incidentId: incidentId, arrestId: arrestId });
      if (!inGame) {
        const incident = findRecord(incidentId);
        const arrest = findRecord(arrestId);
        if (incident) incident.attachedArrestIds = (incident.attachedArrestIds || []).filter((id) => id !== arrestId);
        if (arrest) arrest.linkedIncidentId = '';
        if (selectedRecord) renderDetail(findRecord(selectedRecord.id) || selectedRecord);
      }
      return;
    }
    if (t.dataset.open && !t.dataset.detachArrest) {
      const rec = findRecord(t.dataset.open);
      if (rec) {
        editor = null;
        renderDetail(rec);
        setTab('records');
      }
    }
    if (t.dataset.void) nui('voidRecord', { id: t.dataset.void, voided: !(findRecord(t.dataset.void) || {}).voided });
    if (t.dataset.delete) {
      const rec = findRecord(t.dataset.delete) || {};
      $('confirm-text').textContent = 'Delete ' + (rec.recordNumber || 'this report') + '? This cannot be undone.';
      show($('confirm'), true);
      confirmAction = () => {
        nui('deleteRecord', { id: t.dataset.delete });
        if (!inGame) {
          state.records = (state.records || []).filter((item) => item.id !== t.dataset.delete);
          selectedRecord = null;
          show($('record-detail'), false);
          renderRecords();
        }
      };
      return;
    }
    if (t.id === 'btn-call-coroner' || t.id === 'btn-call-coroner-map' || t.id === 'btn-call-coroner-compact') {
      nui('callCoroner');
      return;
    }
    if (t.dataset.paper) {
      nui('handPaperworkItem', { id: t.dataset.paper, name: t.dataset.recipient || '', handle: Number(t.dataset.handle) || 0, subjectId: t.dataset.recipientId || '' });
      return;
    }
    if (t.dataset.print) {
      nui('printRecord', { id: t.dataset.print });
      if (!inGame) playPrint();
    }
    if (t.dataset.court) nui('court', { id: t.dataset.court });
    if (t.dataset.edit) {
      const rec = findRecord(t.dataset.edit);
      if (rec) {
        editor = JSON.parse(JSON.stringify(rec));
        editor.suspect = partyOf(editor.suspect || editor.subject);
        editor.victim = partyOf(editor.victim);
        editor.complainant = partyOf(editor.complainant);
        editor.attachedArrestIds = editor.attachedArrestIds || [];
        show($('record-detail'), false);
        renderEditor(true);
      }
    }
    if (t.id === 'btn-accept') nui('acceptCall');
    if (t.id === 'btn-detail-new-arrest') startNewArrestFromIncident();
  });
  $('record-detail').addEventListener('change', (ev) => {
    if (ev.target.id !== 'detail-linked-incident') return;
    const arrestId = ev.target.dataset.arrestId;
    const incidentId = ev.target.value;
    nui('linkArrestIncident', { arrestId: arrestId, incidentId: incidentId });
    if (!inGame) {
      const arrest = findRecord(arrestId);
      if (arrest) {
        if (arrest.linkedIncidentId) {
          const old = findRecord(arrest.linkedIncidentId);
          if (old) old.attachedArrestIds = (old.attachedArrestIds || []).filter((id) => id !== arrestId);
        }
        arrest.linkedIncidentId = incidentId;
        const incident = findRecord(incidentId);
        if (incident) {
          incident.attachedArrestIds = incident.attachedArrestIds || [];
          if (incident.attachedArrestIds.indexOf(arrestId) < 0) incident.attachedArrestIds.push(arrestId);
        }
        renderDetail(arrest);
      }
    }
  });
  $('btn-search').addEventListener('click', () => {
    const query = $('lookup-q').value;
    lookupPerson = null;
    lookupPersonRecord = null;
    lookupVehicle = null;
    nui('search', { query: query, mode: state.mode });
    if (!inGame) {
      if (!query) {
        lookup.people = [];
        lookup.vehicles = nearbyVehiclesOnly(state.vehicles);
      } else {
        lookup.people = state.people.filter((p) => p.name.toLowerCase().indexOf(query.toLowerCase()) >= 0);
        lookup.vehicles = state.vehicles.filter((v) => v.plate.toLowerCase().indexOf(query.toLowerCase()) >= 0 || (v.owner || '').toLowerCase().indexOf(query.toLowerCase()) >= 0);
      }
      renderLookup();
    }
  });
  $('btn-restore-draft').addEventListener('click', () => {
    if (!state.draft || !state.draft.record) return;
    editor = JSON.parse(JSON.stringify(state.draft.record));
    show($('draft-banner'), false);
    renderEditor(true);
  });
  $('btn-discard-draft').addEventListener('click', () => {
    nui('discardDraft');
    state.draft = null;
    editor = null;
    show($('draft-banner'), false);
    show($('record-editor'), false);
    renderRecords();
  });
  $('paperwork-close').addEventListener('click', () => {
    show($('paperwork-picker'), false);
    nui('closePaperwork');
  });
  $('btn-cases').addEventListener('click', () => {
    show($('cases-view'), true);
    $('cases-view').innerHTML = '<div class="kicker">CASES</div>' + (state.cases || []).map((item) => '<div class="row"><div><b>' + esc(item.caseNumber) + '</b><div class="muted">' + (item.records || []).length + ' records · ' + (item.evidence || []).length + ' evidence</div></div></div>').join('');
  });
  $('btn-tow').addEventListener('click', () => {
    show($('tow-view'), true);
    $('tow-view').innerHTML = '<div class="kicker">TOW LOG</div>' + (state.towLog || []).map((item) => '<div class="row"><div>' + esc(item.plate) + ' · ' + esc(item.model) + '</div><span>' + esc(item.time) + '</span></div>').join('') || '<div class="muted">No tows logged.</div>';
  });
  $('record-editor').addEventListener('click', (ev) => {
    if (!editor) return;
    const t = ev.target;
    if (t.id === 'btn-cancel-editor') { editor = null; optionsOpen = false; $('record-editor').dataset.open = ''; renderEditor(true); }
    if (t.id === 'btn-save-record' || t.id === 'btn-save-print-record') {
      saveEditor(t.id === 'btn-save-print-record');
      if (!inGame) {
        editor = null;
        $('record-editor').dataset.open = '';
        render();
      }
    }
    if (t.dataset.addCharge) addCharge({ name: t.dataset.addCharge, fine: Number(t.dataset.fine) || 0 });
    if (t.dataset.removeCharge) {
      syncEditorFields();
      editor.charges.splice(Number(t.dataset.removeCharge), 1);
      renderEditor(true);
    }
    if (t.id === 'btn-see-charges') {
      $('charge-modal-q').value = '';
      renderChargeModal('');
      show($('charge-modal'), true);
    }
    if (t.id === 'btn-add-charge') {
      syncEditorFields();
      const name = ($('ed-charge-q') && $('ed-charge-q').value) || '';
      if (!name) return;
      const charge = { name: name, fine: 100, group: 'Other' };
      if (editor.recordType === 'Arrest report' || editor.recordType === 'Incident report') state.arrests.push(charge);
      else state.violations.push(charge);
      nui('addCharge', { kind: (editor.recordType === 'Citation' || editor.recordType === 'Warning') ? 'violation' : 'arrest', name: name, fine: 100, group: 'Other' });
      addCharge(charge);
    }
    if (t.id === 'btn-options') {
      syncEditorFields();
      optionsOpen = !optionsOpen;
      renderEditor(true);
    }
    if (t.dataset.template) {
      const template = (state.templates || []).find((item) => item.name === t.dataset.template);
      if (template) editor.narrative = template.narrative;
      optionsOpen = false;
      renderEditor(true);
    }
    if (t.dataset.option === 'case') {
      $('option-inline').innerHTML = '<div class="inline-form"><input id="opt-case" placeholder="Case number" value="' + esc(editor.caseNumber || '') + '" /><button type="button" id="opt-case-save">Apply</button></div>';
    }
    if (t.id === 'opt-case-save') {
      editor.caseNumber = $('opt-case').value;
      optionsOpen = false;
      renderEditor(true);
    }
    if (t.dataset.option === 'evidence') {
      $('option-inline').innerHTML = '<div class="inline-form"><input id="opt-evidence" placeholder="Evidence description" /><button type="button" id="opt-evidence-save">Add</button></div>';
    }
    if (t.id === 'opt-evidence-save') {
      const description = $('opt-evidence').value;
      if (description) {
        editor.evidence = editor.evidence || [];
        editor.evidence.push({ description: description, quantity: 1, recoveryLocation: editor.location || '' });
        if (editor.id) nui('addEvidence', { id: editor.id, item: { description: description, location: editor.location } });
      }
      optionsOpen = false;
      renderEditor(true);
    }
    if (t.dataset.option === 'attach') {
      attachPickerOpen = true;
      optionsOpen = false;
      renderEditor(true);
    }
    if (t.dataset.option === 'clear') {
      editor.narrative = '';
      editor.summary = '';
      editor.charges = [];
      optionsOpen = false;
      nui('discardDraft');
      renderEditor(true);
    }
    if (t.id === 'btn-attach-existing') {
      attachPickerOpen = !attachPickerOpen;
      renderEditor(true);
    }
    if (t.dataset.attachArrest) {
      editor.attachedArrestIds = editor.attachedArrestIds || [];
      if (editor.attachedArrestIds.indexOf(t.dataset.attachArrest) < 0) editor.attachedArrestIds.push(t.dataset.attachArrest);
      if (editor.id) nui('attachArrest', { incidentId: editor.id, arrestId: t.dataset.attachArrest });
      attachPickerOpen = false;
      renderEditor(true);
    }
    if (t.id === 'btn-new-arrest') startNewArrestFromIncident();
  });
  $('btn-postal').addEventListener('click', () => nui('gotoPostal', { code: $('postal-q').value }));
  $('btn-save-officer').addEventListener('click', () => nui('saveOfficer', { name: $('set-name').value, unit: $('set-unit').value, department: $('set-dept').value, badge: $('set-badge').value }));
  document.querySelectorAll('[data-radar-style]').forEach((btn) => btn.addEventListener('click', () => {
    const next = normalizeRadarStyle(btn.dataset.radarStyle);
    state.settings = Object.assign({}, state.settings || {}, { radarStyle: next });
    applyRadarStyle(next);
    lastDockRadarHeight = null;
    nui('saveSettings', { radarStyle: next });
    render();
  }));
  $('card-close').addEventListener('click', () => { hud.card = null; hud.documents = null; nui('dismissCard'); renderCard(); });
  $('id-card').addEventListener('click', (ev) => {
    const tab = ev.target.closest('[data-doc-index]');
    if (tab) {
      setDocIndex(tab.dataset.docIndex);
      if (inGame) nui('cycleDocs', { index: Number(tab.dataset.docIndex) });
      return;
    }
    if (ev.target.closest('#doc-prev')) cycleDocuments(-1);
    if (ev.target.closest('#doc-next')) cycleDocuments(1);
  });
  window.addEventListener('keydown', (ev) => {
    if (ev.key === 'F11' || ev.code === 'F11') {
      ev.preventDefault();
      if (ev.altKey) {
        hud.expanded = !hud.expanded;
        hud.workspaceOpen = true;
        hud.monitorVisible = true;
        if (inGame) nui(hud.expanded ? 'expand' : 'collapse');
        render();
        return;
      }
      if (hud.expanded) closeWorkspace();
      return;
    }
    if (ev.key === 'Escape') {
      if (!$('charge-modal').classList.contains('hidden')) show($('charge-modal'), false);
      else closeWorkspace();
    }
    if ((hud.card || hud.documents) && ev.key === '\\') { hud.card = null; hud.documents = null; nui('dismissCard'); renderCard(); }
    if (currentDocuments().length > 1 && cardCanInteract() && ev.key === 'ArrowLeft') cycleDocuments(-1);
    if (currentDocuments().length > 1 && cardCanInteract() && ev.key === 'ArrowRight') cycleDocuments(1);
  });
  $('id-card').addEventListener('mousedown', (ev) => {
    if (!hud.cardInteractive && !( !inGame && hud.expanded )) return;
    drag = { x: ev.clientX - $('id-card').offsetLeft, y: ev.clientY - $('id-card').offsetTop };
  });
  window.addEventListener('mousemove', (ev) => {
    if (!drag) return;
    $('id-card').style.left = (ev.clientX - drag.x) + 'px';
    $('id-card').style.top = (ev.clientY - drag.y) + 'px';
    $('id-card').style.right = 'auto';
  });
  window.addEventListener('mouseup', () => { drag = null; });
  window.addEventListener('resize', () => {
    reportDockMetrics();
    reportDockRects();
  });

  window.addEventListener('message', (event) => {
    const data = event.data || {};
    if (data.action === 'open') { hud.workspaceOpen = true; hud.expanded = data.expanded !== false; applyIncomingState(data.state); applyRadarStyle(); setTab(data.tab || state.tab || 'dispatch'); }
    if (data.action === 'close') { hud.workspaceOpen = false; hud.expanded = false; hud.monitorVisible = false; render(); }
    if (data.action === 'compact') { hud.workspaceOpen = true; hud.expanded = false; hud.monitorVisible = true; applyIncomingState(data.state); applyRadarStyle(); if (data.tab) setTab(data.tab); else render(); }
    if (data.action === 'tab') setTab(data.tab);
    if (data.action === 'state') { applyIncomingState(data.state || {}); applyRadarStyle(); render(); }
    if (data.action === 'draftCleared') { state.draft = null; editor = null; show($('draft-banner'), false); renderRecords(); }
    if (data.action === 'paperwork') {
      const items = data.items || [];
      $('paperwork-recipient').textContent = data.recipient ? ('For ' + data.recipient) : 'Select a document';
      $('paperwork-list').innerHTML = items.map((item) => '<button type="button" data-paper="' + esc(item.id) + '" data-recipient="' + esc(data.recipient || '') + '" data-recipient-id="' + esc(data.recipientId || '') + '" data-handle="' + esc(data.handle || 0) + '"><b>' + esc(item.recordType) + '</b> · ' + esc(item.recordNumber || '') + '<div class="muted">' + esc(item.subject || '') + ' · ' + esc(item.summary || '') + '</div></button>').join('') || '<div class="muted">' + esc(data.message || 'No printed paperwork for this person.') + '</div>';
      show($('paperwork-picker'), true);
    }
    if (data.action === 'paperworkDone') show($('paperwork-picker'), false);
    if (data.action === 'postal' && data.postal && data.postal.x) {
      mapView.followUnit = false;
      const canvas = $('patrol-map');
      if (canvas) {
        const point = baseProject(data.postal.x, data.postal.y, canvas.width, canvas.height);
        mapView.panX = (canvas.width / 2) - (canvas.width / 2 + (point[0] - canvas.width / 2) * mapView.zoom);
        mapView.panY = (canvas.height / 2) - (canvas.height / 2 + (point[1] - canvas.height / 2) * mapView.zoom);
        clampMap();
        drawMap();
      }
    }
    if (data.action === 'hud') {
      const keepIndex = hud.docIndex;
      const hadDocs = currentDocuments().length > 0;
      Object.assign(hud, data);
      if (data.documents) hud.documents = documentList(data.documents);
      if (hadDocs && currentDocuments().length) hud.docIndex = keepIndex;
      if (data.interactive != null || data.cardInteractive != null) hud.cardInteractive = !!(data.interactive || data.cardInteractive);
      else if (data.expanded) hud.cardInteractive = true;
      if (data.officer) state.officer = data.officer;
      if (data.duty) state.duty = data.duty;
      if (data.activeCall !== undefined) state.activeCall = data.activeCall;
      if (data.radarStyle) { state.settings = Object.assign({}, state.settings || {}, { radarStyle: data.radarStyle }); applyRadarStyle(data.radarStyle); }
      render();
    }
    if (data.action === 'searchResult') { lookup = data.result || lookup; renderLookup(); }
    if (data.action === 'runPlatePending') {
      if ($('lookup-q')) $('lookup-q').value = data.plate || '';
      state.mode = 'plates';
      setTab('lookup');
    }
    if (data.action === 'runPlate') {
      if ($('lookup-q')) $('lookup-q').value = data.plate || '';
      state.mode = 'plates';
      lookup = data.result || lookup;
      setTab('lookup');
      renderLookup();
    }
    if (data.action === 'recordSaved') { editor = null; render(); }
    if (data.action === 'printed') {
      playPrint();
      const receipt = data.receipt || {};
      $('receipt').innerHTML = '<b>RECEIPT ' + esc(receipt.number || '') + '</b><br>' + esc(receipt.recordType || '') + ' ' + esc(receipt.recordNumber || '') + '<br>' + esc(receipt.subject || '') + '<br>$' + (receipt.fine || 0);
      show($('receipt'), true);
      setTimeout(() => show($('receipt'), false), 3500);
    }
    if (data.action === 'card') { hud.card = data.card || null; hud.documents = documentList(data.documents); hud.docIndex = data.docIndex || 1; hud.cardInteractive = !!data.interactive || !!data.draggable || !!hud.expanded; hud.cardSeat = data.seat || hud.cardSeat || 'ON FOOT'; hud.photoTxd = data.photoTxd || hud.photoTxd; renderCard(); }
    if (data.action === 'dismissCard') { hud.card = null; hud.documents = null; hud.docIndex = 1; renderCard(); }
  });

  function tickClock() {
    const elapsed = state.callStarted ? Math.max(0, Math.floor(Date.now() / 1000) - state.callStarted) : 0;
    const mm = String(Math.floor(elapsed / 60)).padStart(2, '0');
    const ss = String(elapsed % 60).padStart(2, '0');
    $('call-timer').textContent = state.activeCall ? (mm + ':' + ss) : '00:00';
    const now = new Date();
    $('top-clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  if (!inGame) {
    document.body.classList.add('preview');
    demo();
    if (preview === 'lookup' || preview === 'records' || preview === 'dispatch' || preview === 'map') setTab(preview);
    else if (preview === 'incident' || preview === 'editor') {
      const rec = findRecord('2');
      editor = JSON.parse(JSON.stringify(rec));
      optionsOpen = true;
      setTab('records');
      renderEditor(true);
    } else setTab('dispatch');
    render();
    if (preview === 'incident' || preview === 'editor') {
      optionsOpen = true;
      renderEditor(true);
    }
    setInterval(tickClock, 1000);
  } else {
    render();
    setInterval(tickClock, 1000);
  }
})();
