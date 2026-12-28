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
    backupTypes: ['Code 2', 'Code 3', 'EMS', 'Fire', 'Prisoner Transport'],
    recentSearches: ['Elena Ruiz', '91XYZ777'],
    lprHistory: [],
    activeCall: null,
    offeredCall: null,
    callStarted: null,
    newCall: false,
    lprHit: false,
    callLog: [],
    lprAlerts: {},
  };

  const hud = {
    workspaceOpen: false,
    monitorVisible: false,
    location: { postal: '8047', street: 'Innocence Blvd', describe: 'Postal 8047, Innocence Blvd', x: 24.5, y: -1345.6 },
    lpr: { front: '', rear: '', frontOn: true, rearOn: true, locked: false, chip: 'SCANNING', frontAlerts: [], rearAlerts: [] },
    card: null,
    documents: null,
    docIndex: 1,
  };

  let editor = null;
  let selectedRecord = null;
  let lookup = { people: [], vehicles: [] };
  let confirmAction = null;
  let drag = null;

  const $ = (id) => document.getElementById(id);
  const show = (el, on) => el.classList.toggle('hidden', !on);

  function nui(name, data) {
    if (!inGame) return Promise.resolve({ ok: true });
    return fetch('https://' + resource + '/' + name, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data || {}),
    }).then((r) => r.json()).catch(() => ({ ok: false }));
  }

  function demo() {
    state.people = [
      { name: 'Marcus Hale', dob: '1988-04-12', gender: 'Male', license: 'Valid', wanted: false, parole: false, probation: true, address: '12 Grove St', repeatOffender: { count: 2, history: [{ time: '2026-12-20 18:02:00', type: 'Warning', summary: 'Tint' }, { time: '2026-12-28 01:10:00', type: 'Citation', summary: 'Red light violation' }] } },
      { name: 'Elena Ruiz', dob: '1994-11-03', gender: 'Female', license: 'Suspended', wanted: true, parole: false, probation: false, warrants: ['Armed robbery'], address: '88 Innocence Blvd', repeatOffender: { count: 3, history: [{ time: '2026-11-02 21:14:00', type: 'Arrest report', summary: 'Robbery' }, { time: '2026-12-11 16:40:00', type: 'Citation', summary: 'No proof of insurance' }, { time: '2026-12-28 01:12:00', type: 'Incident report', summary: 'Armed robbery follow-up' }] } },
    ];
    state.vehicles = [
      { plate: '46ABC123', model: 'sultan', color: 'BLACK', owner: 'Marcus Hale', registration: 'Valid', insurance: 'Valid', stolen: false, alerts: [] },
      { plate: '91XYZ777', model: 'buffalo', color: 'RED', owner: 'Elena Ruiz', registration: 'Expired', insurance: 'Uninsured', stolen: true, ownerWanted: true, alerts: ['STOLEN', 'BOLO', 'WANTED', 'REG EXPIRED', 'UNINSURED', 'LIC SUSPENDED'] },
    ];
    state.violations = [
      { name: 'Red light violation', fine: 150, group: 'Driving' },
      { name: 'Speeding (11-20 mph over)', fine: 200, group: 'Driving' },
      { name: 'No proof of insurance', fine: 250, group: 'Driving' },
    ];
    state.arrests = [
      { name: 'Driving under the influence', fine: 1000, group: 'Driving' },
      { name: 'Robbery', fine: 10000, group: 'Property' },
      { name: 'Assault', fine: 1000, group: 'Person' },
      { name: 'Outstanding warrant', fine: 0, group: 'Warrants' },
    ];
    state.phrases = ['Driver was cooperative.', 'Odor of alcohol detected.'];
    state.templates = [
      { name: 'Traffic Collision', narrative: 'RESPONSE / LOCATION:\n' },
      { name: 'DUI', narrative: 'REASON FOR STOP:\n' },
    ];
    state.records = [
      { id: '1', recordType: 'Citation', recordNumber: 'CIT-20261228-0001', caseNumber: 'INC-DEMO', subject: 'Marcus Hale', vehicle: '46ABC123', summary: 'Red light violation', fine: 150, location: 'Postal 8047, Innocence Blvd', narrative: 'Driver was cooperative.', createdAt: '2026-12-28 01:10:00', officer: state.officer, evidence: [], voided: false },
      { id: '2', recordType: 'Incident report', recordNumber: 'LSPD20260001', caseNumber: 'INC-DEMO', subject: 'Elena Ruiz', vehicle: '91XYZ777', summary: 'Armed robbery follow-up', fine: 0, location: 'Postal 8047, Innocence Blvd', narrative: 'Suspect fled in red buffalo.', createdAt: '2026-12-28 01:12:00', officer: state.officer, evidence: [{ id: 'EV-1', description: 'Firearm', quantity: 1, recoveryLocation: 'Alley', custody: [{ time: '2026-12-28 01:12:00', handler: 'Jack Villa', action: 'Recovered' }] }], voided: false },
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
    hud.monitorVisible = preview === 'monitor' || preview === 'popup';
    hud.workspaceOpen = preview && preview !== 'monitor' && preview !== 'popup' && preview !== 'id' && preview !== 'docs';
    if (preview === 'id') {
      hud.card = { title: 'DRIVER LICENSE', first: 'MARCUS', last: 'HALE', name: 'MARCUS HALE', dob: '1988-04-12', gender: 'MALE', licenseNumber: 'H1234567', status: 'VALID', address: '12 GROVE ST' };
    }
    if (preview === 'docs') {
      hud.documents = [
        { kind: 'license', label: 'DRIVER LICENSE', produced: true, status: 'Suspended', stamp: 'SUSPENDED', name: 'Elena Ruiz', dob: '1994-11-03', licenseNumber: 'E1234567' },
        { kind: 'registration', label: 'VEHICLE REGISTRATION', produced: true, status: 'Expired', stamp: 'EXPIRED', plate: '91XYZ777', model: 'buffalo', color: 'RED', owner: 'Elena Ruiz', expiry: '2026-10-01' },
        { kind: 'insurance', label: 'PROOF OF INSURANCE', produced: false, note: 'NOT PRODUCED: no insurance on file' },
      ];
    }
    lookup.people = state.people;
    lookup.vehicles = state.vehicles;
  }

  function setTab(tab) {
    state.tab = tab;
    document.querySelector('#workspace main').scrollTop = 0;
    document.querySelectorAll('.tab').forEach((btn) => btn.classList.toggle('active', btn.dataset.tab === tab));
    document.querySelectorAll('.tab-page').forEach((page) => show(page, page.id === 'tab-' + tab));
    const titles = {
      overview: ['OVERVIEW', 'Active Call First'],
      lpr: ['LPR', 'Plate Readers'],
      lookup: ['LOOKUP', 'People and Plates'],
      records: ['RECORDS', 'Paperwork and Cases'],
      dispatch: ['DISPATCH', 'Calls and Status'],
      map: ['MAP', 'Patrol Tools'],
    };
    $('page-kicker').textContent = titles[tab][0];
    $('page-title').textContent = titles[tab][1];
    if (tab === 'overview' || tab === 'dispatch') nui('clearBadges', { kind: 'call' });
    if (tab === 'lpr') nui('clearBadges', { kind: 'lpr' });
    render();
  }

  function plateText(value) {
    return value && value !== '' ? value : '--------';
  }

  function renderMonitor() {
    show($('monitor'), hud.monitorVisible && !hud.workspaceOpen);
    show($('lpr-popup'), preview === 'popup');
    $('mon-unit').textContent = 'UNIT ' + (state.officer.unit || '923') + ' · ' + (state.officer.department || 'LSPD');
    $('mon-front').textContent = plateText(hud.lpr.locked ? hud.lpr.front : hud.lpr.front);
    $('mon-rear').textContent = plateText(hud.lpr.rear);
    for (const side of ['front','rear']) {
      const plate = $('mon-' + side);
      if (!hud.lpr[side+'On']) plate.textContent = 'OFF';
      plate.parentElement.classList.toggle('flagged', !!hud.lpr[side+'On'] && !!hud.lpr[side+'Alerts']?.length);
    }
    $('mon-chip').textContent = hud.lpr.chip || 'SCANNING';
    $('mon-chip').classList.toggle('hit', !!state.lprHit || hud.lpr.chip === 'HIT');
    $('mon-duty').textContent = state.duty || 'In Service';
    $('mon-loc').textContent = hud.location.describe || ('Postal ' + (hud.location.postal || '—') + ', ' + (hud.location.street || '—'));
    const call = state.activeCall || state.offeredCall;
    $('mon-call').textContent = state.activeCall ? 'Active' : state.offeredCall ? 'Offered' : 'Available';
    $('mon-dest').textContent = state.offeredCall && state.activeCall ? 'New offer' : state.activeCall?.id || 'Dispatch';
    $('mini-status').textContent = call ? (state.activeCall ? 'Active call' : 'Offered call') : 'Call details';
    $('mini-detail').textContent = call?.type || call?.title || 'No active call';
    $('mini-note').textContent = call?.location || 'Standing by';
    $('popup-chip').textContent = hud.lpr.chip || 'SCANNING';
    const rows = [];
    if (hud.lpr.front) rows.push({ plate: hud.lpr.front, camera: 'FRONT', alerts: hud.lpr.frontAlerts || [] });
    if (hud.lpr.rear) rows.push({ plate: hud.lpr.rear, camera: 'REAR', alerts: hud.lpr.rearAlerts || [] });
    $('popup-rows').innerHTML = rows.map((row) => '<div class="popup-row ' + (row.alerts.length ? 'hit' : 'clean') + '"><span>' + row.plate + '</span><span>' + row.camera + '</span></div>').join('') || '<div class="popup-row clean"><span>NO READ</span></div>';
  }

  function renderOverview() {
    const call = state.activeCall;
    $('call-type').textContent = call ? (call.type || call.title || 'Active call') : 'No active call';
    $('call-loc').textContent = call ? (call.location || '') : 'Stand by for dispatch.';
    $('call-advisory').textContent = call ? (call.advisory || '') : '';
    $('call-caution').textContent = call ? (call.caution || '') : '';
    $('ov-officer').textContent = state.officer.name;
    $('ov-unit').textContent = 'Unit ' + state.officer.unit + ' · ' + state.officer.department + ' · Badge ' + state.officer.badge;
    $('rail-officer').textContent = state.officer.department + '   UNIT ' + state.officer.unit;
    $('top-duty').textContent = state.duty;
    const totals = [
      ['CALLS', state.shift.calls], ['STOPS', state.shift.stops], ['CITATIONS', state.shift.citations],
      ['WARNINGS', state.shift.warnings], ['ARRESTS', state.shift.arrests], ['REPORTS', state.shift.reports],
      ['FINES', '$' + (state.shift.fines || 0)], ['PLATES', state.shift.plates], ['HITS', state.shift.hits],
    ];
    $('totals').innerHTML = totals.map((item) => '<div><span>' + item[0] + '</span><b>' + item[1] + '</b></div>').join('');
    $('backup-row').innerHTML = state.backupTypes.map((kind) => '<button data-backup="' + kind + '">' + kind + '</button>').join('');
  }

  function renderLpr() {
    $('lpr-front').textContent = plateText(hud.lpr.front);
    $('lpr-rear').textContent = plateText(hud.lpr.rear);
    $('lpr-front-flags').textContent = Object.values(hud.lpr.frontAlerts || {}).join(' · ');
    $('lpr-rear-flags').textContent = Object.values(hud.lpr.rearAlerts || {}).join(' · ');
    $('btn-front').textContent = hud.lpr.frontOn ? 'FRONT ON' : 'FRONT OFF';
    $('btn-rear').textContent = hud.lpr.rearOn ? 'REAR ON' : 'REAR OFF';
    $('btn-lock').textContent = hud.lpr.locked ? 'UNLOCK (L)' : 'LOCK (L)';
    const history = (state.lprHistory || []).filter((hit) => (hit.alerts || []).length);
    $('lpr-history').innerHTML = history.map((hit) => '<div class="row"><div><b>' + hit.plate + '</b> · ' + (hit.vehicle || '') + '<div class="muted">' + (hit.alerts || []).join(', ') + '</div></div><span>' + (hit.camera || '') + '</span></div>').join('') || '<div class="muted">No non-clean plates in history.</div>';
  }

  function personCard(person) {
    const flags = state.safetyFlags[(person.name || '').toUpperCase()] || person.safetyFlags || [];
    const repeat = person.repeatOffender || { count: 0, history: [] };
    return '<article class="person-card"><div class="kicker">PERSON</div><h3>' + person.name + '</h3>' +
      '<p>DOB ' + (person.dob || '—') + ' · ' + (person.gender || '—') + '</p>' +
      '<p>License: ' + (person.license || 'Unknown') + '</p>' +
      '<p>Wanted: ' + (person.wanted ? 'YES' : 'No') + ' · Warrants: ' + ((person.warrants || []).join(', ') || 'None') + '</p>' +
      '<p>Parole: ' + (person.parole ? 'Yes' : 'No') + ' · Probation: ' + (person.probation ? 'Yes' : 'No') + '</p>' +
      '<p><b>Repeat Offender:</b> ' + (repeat.count || 0) + ' prior contacts</p>' +
      '<div class="flags">' + state.safetyFlagNames.map((flag) => '<button class="flag' + (flags.indexOf(flag) >= 0 ? ' on' : '') + '" data-flag="' + flag + '" data-person="' + person.name + '">' + flag + '</button>').join('') + '</div>' +
      '<div class="btn-row wrap"><button data-vehicles="' + person.name + '">VEHICLES &gt;</button>' +
      '<button data-prefill="Citation" data-person="' + person.name + '">Cite</button>' +
      '<button data-prefill="Warning" data-person="' + person.name + '">Warn</button>' +
      '<button data-prefill="Arrest report" data-person="' + person.name + '">Arrest</button>' +
      '<button data-prefill="Incident report" data-person="' + person.name + '">Incident Report</button></div>' +
      ((repeat.history || []).slice(-4).map((item) => '<div class="muted">' + item.time + ' · ' + item.type + ' · ' + (item.summary || '') + '</div>').join('')) +
      '</article>';
  }

  function vehicleCard(vehicle) {
    return '<article class="vehicle-card"><div class="kicker">PLATE</div><h3>' + vehicle.plate + '</h3>' +
      '<p>' + (vehicle.color || '') + ' ' + (vehicle.model || '') + '</p>' +
      '<p>Owner: ' + (vehicle.owner || 'Unknown') + '</p>' +
      '<p>Reg: ' + (vehicle.registration || '—') + ' · Ins: ' + (vehicle.insurance || '—') + '</p>' +
      '<p>' + ((vehicle.alerts || []).join(', ') || 'CLEAR') + '</p>' +
      '<div class="btn-row wrap"><button data-owner="' + (vehicle.owner || '') + '">OWNER &gt;</button>' +
      '<button data-cite-plate="' + vehicle.plate + '">CITE PLATE</button></div></article>';
  }

  function renderLookup() {
    $('detect-label').textContent = state.mode === 'all' ? 'AUTO-DETECT' : state.mode.toUpperCase() + ' ONLY';
    $('recent').innerHTML = (state.recentSearches || []).map((q) => '<button data-recent="' + q + '">' + q + '</button>').join('');
    const people = lookup.people || [];
    const vehicles = lookup.vehicles || [];
    $('lookup-results').innerHTML = (people.map(personCard).join('') || '<div class="muted">No people matched.</div>') +
      (vehicles.map(vehicleCard).join('') || '<div class="muted">No plates matched.</div>');
  }

  function chargeTotal(charges) {
    return (charges || []).reduce((sum, item) => sum + (Number(item.fine) || 0) * (Number(item.count) || 1), 0);
  }

  function openEditor(type, prefill) {
    prefill = prefill || {};
    editor = {
      recordType: type,
      subject: prefill.subject || '',
      vehicle: prefill.vehicle || '',
      location: prefill.location || hud.location.describe || '',
      summary: prefill.summary || '',
      narrative: prefill.narrative || '',
      disposition: '',
      charges: prefill.charges || [],
      caseNumber: prefill.caseNumber || '',
    };
    selectedRecord = null;
    show($('record-detail'), false);
    show($('cases-view'), false);
    show($('tow-view'), false);
    setTab('records');
    renderEditor(true);
  }

  function syncEditorFields() {
    if (!editor || !$('ed-subject')) return;
    editor.subject = $('ed-subject').value;
    editor.vehicle = $('ed-vehicle').value;
    editor.location = $('ed-location').value;
    editor.summary = $('ed-summary').value;
    editor.narrative = $('ed-narrative').value;
  }

  function renderEditor(force) {
    const box = $('record-editor');
    if (!editor) {
      show(box, false);
      box.innerHTML = '';
      return;
    }
    if (!force && box.dataset.open === '1' && $('ed-subject')) {
      show(box, true);
      return;
    }
    show(box, true);
    box.dataset.open = '1';
    const catalog = editor.recordType === 'Arrest report' ? state.arrests : state.violations;
    const groups = {};
    catalog.forEach((charge) => {
      const g = charge.group || 'Other';
      groups[g] = groups[g] || [];
      groups[g].push(charge);
    });
    box.innerHTML = '<div class="kicker">' + editor.recordType.toUpperCase() + '</div>' +
      '<input id="ed-subject" placeholder="Person" value="' + (editor.subject || '') + '" />' +
      '<input id="ed-vehicle" placeholder="Vehicle / plate" value="' + (editor.vehicle || '') + '" />' +
      '<input id="ed-location" placeholder="Street and postal" value="' + (editor.location || '') + '" />' +
      '<input id="ed-summary" placeholder="Summary" value="' + (editor.summary || '') + '" />' +
      (editor.recordType !== 'Incident report' ? '<div class="charge-grid">' + Object.keys(groups).map((group) => '<div><b>' + group + '</b>' + groups[group].map((charge) => '<label><input type="checkbox" data-charge="' + charge.name + '" data-fine="' + charge.fine + '"' + (editor.charges.some((c) => c.name === charge.name) ? ' checked' : '') + '/> ' + charge.name + ' ($' + charge.fine + ')</label>').join('') + '</div>').join('') + '</div>' : '') +
      '<textarea id="ed-narrative" placeholder="Narrative">' + (editor.narrative || '') + '</textarea>' +
      '<div class="btn-row wrap"><button id="btn-phrases">PHRASES</button><button id="btn-add-charge">ADD CHARGE</button><button id="btn-options">OPTIONS</button><button id="btn-save-record" class="primary">SAVE</button><button id="btn-cancel-editor">Cancel</button></div>' +
      '<div class="muted">Total $' + chargeTotal(editor.charges) + '</div>';
    box.querySelectorAll('input, textarea').forEach((field) => {
      field.addEventListener('input', () => {
        syncEditorFields();
        nui('saveDraft', { record: editor });
      });
    });
  }

  function renderRecords() {
    show($('draft-banner'), !!state.draft && !editor);
    const type = $('record-type').value;
    const q = ($('record-q').value || '').toLowerCase();
    const rows = (state.records || []).filter((record) => (!type || record.recordType === type) && (!q || JSON.stringify(record).toLowerCase().indexOf(q) >= 0));
    $('record-list').innerHTML = rows.map((record) => '<div class="row' + (record.voided ? ' void' : '') + '" data-open="' + record.id + '"><div><b>' + (record.recordNumber || '') + '</b> · ' + record.recordType + '<div class="muted">' + (record.subject || '') + ' · ' + (record.summary || '') + '</div></div><span>' + (record.voided ? 'VOID' : (record.createdAt || '')) + '</span></div>').join('') || '<div class="muted">No records yet.</div>';
    renderEditor();
  }

  function renderDetail(record) {
    selectedRecord = record;
    const box = $('record-detail');
    show(box, true);
    box.innerHTML = '<div class="kicker">' + record.recordType + '</div><h3>' + record.recordNumber + '</h3>' +
      '<p>Case ' + (record.caseNumber || '') + '</p><p>' + (record.subject || '') + ' · ' + (record.vehicle || '') + '</p>' +
      '<p>' + (record.location || '') + '</p><p>' + (record.summary || '') + '</p><p>$' + (record.fine || 0) + '</p>' +
      '<pre>' + (record.narrative || '') + '</pre>' +
      (record.courtOutcome ? '<p>SIMULATED COURT: ' + record.courtOutcome + '</p>' : '') +
      '<div class="btn-row wrap"><button data-edit="' + record.id + '">EDIT</button>' +
      '<button data-void="' + record.id + '">' + (record.voided ? 'RESTORE' : 'VOID') + '</button>' +
      '<button data-print="' + record.id + '">PRINT</button>' +
      ((record.recordType === 'Citation' || record.recordType === 'Arrest report') ? '<button data-court="' + record.id + '">REVIEW / HOLD HEARING</button>' : '') +
      '</div>';
  }

  let viewingOffer = false;
  let dispatchSignature;
  function renderDispatch() {
    const active = state.activeCall;
    const offer = state.offeredCall;
    if (!offer) viewingOffer = false;
    const pending = offer && (viewingOffer || !active);
    const call = pending ? offer : active;
    $('position').textContent = hud.location.describe || hud.location.street || '';
    $('lpr-status').textContent = 'LPR ' + (hud.lpr.chip === 'OFF' ? 'OFF' : 'ON');
    $('terminal-note').textContent = active ? 'ON CALL' : 'STANDING BY';
    const signature = JSON.stringify([active, offer, viewingOffer, state.callLog, state.duty, state.dutyStatuses, state.backupTypes]);
    if (signature === dispatchSignature) return;
    dispatchSignature = signature;
    const add = (parent, tag, text, cls) => {
      const node = document.createElement(tag);
      node.textContent = text;
      if (cls) node.className = cls;
      parent.appendChild(node);
      return node;
    };
    const summary = (el, item, status) => {
      el.replaceChildren();
      add(el, 'small', status, 'pill');
      add(el, 'strong', item.type || item.title || 'Call');
      add(el, 'span', item.location || 'Location unknown');
    };
    const mine = $('my-call');
    mine.disabled = !active;
    mine.classList.toggle('selected', !!active && !pending);
    if (active) summary(mine, active, 'ACTIVE');
    else mine.textContent = 'No active call';
    const offered = $('offered-call');
    offered.replaceChildren();
    if (offer) {
      const row = add(offered, 'button', '', pending ? 'selected' : '');
      summary(row, offer, 'OFFERED');
      row.onclick = () => { viewingOffer = true; renderDispatch(); };
    } else add(offered, 'span', 'No calls available', 'muted');
    const log = $('call-log');
    log.replaceChildren();
    for (const item of Object.values(state.callLog || {}).reverse()) {
      add(log, 'strong', item.name);
      add(log, 'span', item.location || '');
    }
    if (!log.childNodes.length) add(log,'span','No completed calls','muted');
    const detail = $('dispatch-active');
    detail.replaceChildren();
    if (call) {
      add(detail, 'small', pending ? 'OFFERED' : 'ACTIVE', 'pill');
      add(detail, 'h2', call.type || call.title || 'Call');
      add(detail, 'p', call.location || 'Location unknown');
      if (!pending) add(detail,'time',$('call-timer').textContent).id = 'elapsed';
      for (const [title,value] of [['DETAILS',call.details || call.advisory || call.description],['SUSPECT',call.suspect],['CAUTION',call.caution],['UPDATES',call.updates]]) {
        if (!value) continue;
        const row = add(detail,'div','','brief-row');
        add(row,'small',title);
        add(row,'span',Array.isArray(value) ? value.map(v => v.text || v.message || v).join('\n') : value, title === 'CAUTION' ? 'caution' : '');
      }
    } else {
      add(detail,'h2','No active call');
      add(detail,'p','Standing by for dispatch.');
    }
    show($('accept'), !!pending);
    $('accept').disabled = !!active;
    $('end').disabled = !active;
    $('route').disabled = !call || !Number.isFinite(call.x) || !Number.isFinite(call.y);
    $('route').onclick = () => nui('waypoint', {x:call.x,y:call.y});
    $('report').disabled = !active || !!pending;
    $('duty-row').replaceChildren();
    for (const status of state.dutyStatuses) {
      const button = add($('duty-row'),'button',status.toUpperCase(), status === state.duty ? 'selected' : '');
      button.dataset.duty = status;
    }
    $('backup-list').replaceChildren();
    for (const kind of state.backupTypes) add($('backup-list'),'button',kind).dataset.backup = kind;
  }

  $('my-call').onclick = () => { viewingOffer = false; renderDispatch(); };
  $('accept').onclick = () => nui('acceptCall');
  $('report').onclick = () => $('btn-new-report').click();
  $('end').onclick = () => $('btn-end-call').click();
  $('new-record').onclick = () => openEditor('Incident report');
  $('backup').onclick = () => $('backup-list').classList.toggle('hidden');
  $('history').onclick = () => { setTab('lpr'); $('lpr-history').scrollIntoView(); };
  $('map-open').onclick = () => setTab('map');
  $('settings-open').onclick = () => { setTab('map'); $('tab-map').querySelector('aside').scrollIntoView(); };
  $('quick').onsubmit = ev => {
    ev.preventDefault();
    const q = $('quick-q').value.trim();
    if (!q) return;
    document.querySelector('[data-mode="all"]').click();
    $('lookup-q').value = q;
    setTab('lookup');
    $('btn-search').click();
  };

  function drawMap() {
    const canvas = $('patrol-map');
    const ctx = canvas.getContext('2d');
    const w = canvas.width, h = canvas.height;
    ctx.fillStyle = '#071422';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = 'rgba(77,163,255,0.18)';
    for (let x = 0; x < w; x += 40) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke(); }
    for (let y = 0; y < h; y += 40) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
    ctx.strokeStyle = 'rgba(77,163,255,0.45)';
    ctx.strokeRect(80, 60, w - 160, h - 120);
    function project(x, y) {
      const px = ((x + 4000) / 8500) * (w - 160) + 80;
      const py = h - (((y + 4000) / 12000) * (h - 120) + 60);
      return [px, py];
    }
    const player = project(hud.location.x || 0, hud.location.y || 0);
    ctx.fillStyle = '#4da3ff';
    ctx.beginPath(); ctx.arc(player[0], player[1], 7, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#e8f1ff';
    ctx.fillText('UNIT ' + state.officer.unit, player[0] + 10, player[1] - 8);
    if (state.activeCall && state.activeCall.x) {
      const pin = project(state.activeCall.x, state.activeCall.y);
      ctx.fillStyle = '#ff5d6c';
      ctx.beginPath(); ctx.arc(pin[0], pin[1], 7, 0, Math.PI * 2); ctx.fill();
      ctx.fillText('CALL', pin[0] + 10, pin[1] - 8);
    }
  }

  function renderMap() {
    $('set-name').value = state.officer.name || '';
    $('set-unit').value = state.officer.unit || '';
    $('set-dept').value = state.officer.department || '';
    $('set-badge').value = state.officer.badge || '';
    drawMap();
  }

  function renderCard() {
    const cardEl = $('id-card');
    const docs = hud.documents;
    const card = hud.card;
    if (!card && !docs) {
      show(cardEl, false);
      return;
    }
    show(cardEl, true);
    cardEl.classList.toggle('drag', !!hud.workspaceOpen);
    const body = $('card-body');
    if (docs) {
      show($('card-cycle'), docs.length > 1);
      const item = docs[(hud.docIndex || 1) - 1] || docs[0];
      $('doc-count').textContent = hud.docIndex + '/' + docs.length;
      if (!item.produced) {
        body.innerHTML = '<div class="id-title">' + item.label + '</div><div class="not-produced">' + (item.note || 'NOT PRODUCED') + '</div>';
      } else if (item.kind === 'registration') {
        body.innerHTML = '<div class="id-title">' + item.label + '</div>' +
          (item.stamp ? '<div class="stamp">' + item.stamp + '</div>' : '') +
          '<div><b>PLATE ' + (item.plate || '') + '</b></div>' +
          '<div>' + (item.model || '') + ' · ' + (item.color || '') + '</div>' +
          '<div>OWNER ' + (item.owner || '') + '</div>' +
          '<div>EXP ' + (item.expiry || '—') + '</div>' +
          '<div>STATUS ' + (item.status || '') + '</div>';
      } else if (item.kind === 'insurance') {
        body.innerHTML = '<div class="id-title">' + item.label + '</div>' +
          (item.stamp ? '<div class="stamp">' + item.stamp + '</div>' : '') +
          '<div><b>' + (item.insurer || '') + '</b></div>' +
          '<div>POLICY ' + (item.policy || '') + '</div>' +
          '<div>PLATE ' + (item.plate || '') + '</div>' +
          '<div>INSURED ' + (item.owner || '') + '</div>' +
          '<div>EXP ' + (item.expiry || '—') + '</div>' +
          '<div>STATUS ' + (item.status || '') + '</div>';
      } else {
        body.innerHTML = '<div class="id-title">' + item.label + '</div>' +
          (item.stamp ? '<div class="stamp">' + item.stamp + '</div>' : '') +
          '<div class="id-grid"><div class="photo">PHOTO</div><div>' +
          '<div><b>' + (item.name || '') + '</b></div>' +
          '<div>DOB ' + (item.dob || '—') + '</div>' +
          '<div>' + (item.licenseNumber || '') + '</div>' +
          '<div>STATUS ' + (item.status || '') + '</div></div></div>';
      }
    } else {
      show($('card-cycle'), false);
      body.innerHTML = '<div class="id-title">' + card.title + '</div>' +
        (card.stamp ? '<div class="stamp">' + card.stamp + '</div>' : '') +
        '<div class="id-grid"><div class="photo">PHOTO</div><div>' +
        '<div>LN ' + (card.last || '') + '</div><div>FN ' + (card.first || '') + '</div>' +
        '<div>' + (card.name || '') + '</div><div>DOB ' + (card.dob || '') + '</div>' +
        '<div>SEX ' + (card.gender || '') + '</div><div>LIC ' + (card.licenseNumber || '') + '</div>' +
        '<div>' + (card.address || '') + '</div><div>STATUS ' + (card.status || '') + '</div></div></div>';
    }
  }

  function render() {
    for (const key of ['records','people','vehicles','backupTypes','recentSearches','cases','towLog']) {
      if (!Array.isArray(state[key])) state[key] = Object.values(state[key] || {});
    }
    show($('workspace'), hud.workspaceOpen);
    renderMonitor();
    renderOverview();
    renderLpr();
    renderLookup();
    renderRecords();
    renderDispatch();
    if (state.tab === 'map') renderMap();
    renderCard();
    const elapsed = state.callStarted ? Math.max(0, Math.floor(Date.now() / 1000) - state.callStarted) : 0;
    const mm = String(Math.floor(elapsed / 60)).padStart(2, '0');
    const ss = String(elapsed % 60).padStart(2, '0');
    $('call-timer').textContent = state.activeCall ? (mm + ':' + ss) : '00:00';
    if ($('elapsed')) $('elapsed').textContent = 'ELAPSED  ' + $('call-timer').textContent;
    $('top-clock').textContent = new Date().toTimeString().slice(0,5);
  }

  function playPrint() {
    try {
      const ctx = new (window.AudioContext || window.webkitAudioContext)();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'square';
      osc.frequency.value = 180;
      gain.gain.value = 0.04;
      osc.connect(gain); gain.connect(ctx.destination);
      osc.start();
      setTimeout(() => { osc.stop(); ctx.close(); }, 180);
    } catch (e) {}
  }

  document.querySelectorAll('.tab').forEach((btn) => btn.addEventListener('click', () => setTab(btn.dataset.tab)));
  $('btn-close').addEventListener('click', () => nui('close'));
  $('btn-new-report').addEventListener('click', () => openEditor('Incident report', { location: state.activeCall && state.activeCall.location }));
  $('btn-waypoint').addEventListener('click', () => state.activeCall && nui('waypoint', { x: state.activeCall.x, y: state.activeCall.y }));
  $('btn-end-call').addEventListener('click', () => {
    $('confirm-text').textContent = 'End the active call and return to In Service?';
    show($('confirm'), true);
    confirmAction = () => nui('endCall');
  });
  $('confirm-yes').addEventListener('click', () => { show($('confirm'), false); if (confirmAction) confirmAction(); });
  $('confirm-no').addEventListener('click', () => show($('confirm'), false));
  document.body.addEventListener('click', (ev) => {
    const t = ev.target;
    if (t.dataset.create) openEditor(t.dataset.create);
    if (t.dataset.backup) nui('requestBackup', { kind: t.dataset.backup });
    if (t.dataset.duty) {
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
    if (t.dataset.flag) nui('toggleFlag', { name: t.dataset.person, flag: t.dataset.flag });
    if (t.dataset.vehicles) { $('lookup-q').value = t.dataset.vehicles; state.mode = 'plates'; $('btn-search').click(); }
    if (t.dataset.owner) { $('lookup-q').value = t.dataset.owner; state.mode = 'people'; setTab('lookup'); $('btn-search').click(); }
    if (t.dataset.prefill) openEditor(t.dataset.prefill, { subject: t.dataset.person });
    if (t.dataset.citePlate) openEditor('Citation', { vehicle: t.dataset.citePlate });
    if (t.dataset.open) renderDetail((state.records || []).find((r) => r.id === t.dataset.open) || {});
    if (t.dataset.void) nui('voidRecord', { id: t.dataset.void, voided: !(state.records.find((r) => r.id === t.dataset.void) || {}).voided });
    if (t.dataset.print) nui('printRecord', { id: t.dataset.print });
    if (t.dataset.court) nui('court', { id: t.dataset.court });
    if (t.dataset.edit) {
      const rec = state.records.find((r) => r.id === t.dataset.edit);
      if (rec) { editor = JSON.parse(JSON.stringify(rec)); renderEditor(true); }
    }

  });
  $('btn-search').addEventListener('click', () => {
    const query = $('lookup-q').value;
    nui('search', { query: query, mode: state.mode });
    if (!inGame) {
      lookup.people = state.people.filter((p) => p.name.toLowerCase().indexOf(query.toLowerCase()) >= 0);
      lookup.vehicles = state.vehicles.filter((v) => v.plate.toLowerCase().indexOf(query.toLowerCase()) >= 0 || (v.owner || '').toLowerCase().indexOf(query.toLowerCase()) >= 0);
      renderLookup();
    }
  });
  $('btn-front').addEventListener('click', () => { hud.lpr.frontOn = !hud.lpr.frontOn; nui('toggleFront'); render(); });
  $('btn-rear').addEventListener('click', () => { hud.lpr.rearOn = !hud.lpr.rearOn; nui('toggleRear'); render(); });
  $('btn-lock').addEventListener('click', () => { hud.lpr.locked = !hud.lpr.locked; nui('toggleLock'); render(); });
  $('btn-hotlist').addEventListener('click', () => nui('toggleHotlist', { plate: hud.lpr.front }));
  $('btn-cite-plate').addEventListener('click', () => openEditor('Citation', { vehicle: hud.lpr.front }));
  $('btn-report-plate').addEventListener('click', () => openEditor('Incident report', { vehicle: hud.lpr.front }));
  $('btn-owner').addEventListener('click', () => {
    const veh = (state.vehicles || []).find((v) => v.plate === hud.lpr.front);
    $('lookup-q').value = veh ? veh.owner : hud.lpr.front;
    setTab('lookup');
    $('btn-search').click();
  });
  $('btn-restore-draft').addEventListener('click', () => { if (state.draft) { editor = state.draft.record; renderEditor(true); } });
  $('btn-discard-draft').addEventListener('click', () => nui('discardDraft'));
  $('btn-cases').addEventListener('click', () => {
    show($('cases-view'), true);
    $('cases-view').innerHTML = '<div class="kicker">CASES</div>' + (state.cases || []).map((item) => '<div class="row"><div><b>' + item.caseNumber + '</b><div class="muted">' + (item.records || []).length + ' records · ' + (item.evidence || []).length + ' evidence</div></div></div>').join('');
  });
  $('btn-tow').addEventListener('click', () => {
    show($('tow-view'), true);
    $('tow-view').innerHTML = '<div class="kicker">TOW LOG</div>' + (state.towLog || []).map((item) => '<div class="row"><div>' + item.plate + ' · ' + item.model + '</div><span>' + item.time + '</span></div>').join('') || '<div class="muted">No tows logged.</div>';
  });
  $('record-editor').addEventListener('click', (ev) => {
    if (!editor) return;
    if (ev.target.id === 'btn-cancel-editor') { editor = null; $('record-editor').dataset.open = ''; renderEditor(true); }
    if (ev.target.id === 'btn-save-record') {
      syncEditorFields();
      editor.fine = chargeTotal(editor.charges);
      nui('saveRecord', { record: editor });
      if (!inGame) {
        editor.id = String(Date.now());
        editor.recordNumber = editor.recordType === 'Incident report' ? 'LSPD20260002' : 'CIT-20261228-0002';
        state.records.unshift(editor);
        editor = null;
        $('record-editor').dataset.open = '';
        render();
      }
    }
    if (ev.target.id === 'btn-phrases') {
      syncEditorFields();
      editor.narrative = (editor.narrative || '') + '\n' + (state.phrases[0] || '');
      renderEditor(true);
    }
    if (ev.target.id === 'btn-add-charge') {
      syncEditorFields();
      const name = prompt('Custom charge name');
      if (name) {
        const charge = { name: name, fine: 100, group: 'Other' };
        if (editor.recordType === 'Arrest report') state.arrests.push(charge);
        else state.violations.push(charge);
        nui('addCharge', { kind: editor.recordType === 'Arrest report' ? 'arrest' : 'violation', name: name, fine: 100, group: 'Other' });
        renderEditor(true);
      }
    }
    if (ev.target.id === 'btn-options') {
      syncEditorFields();
      const choice = prompt('OPTIONS: case / evidence / template name');
      if (!choice) return;
      const template = (state.templates || []).find((item) => item.name.toLowerCase() === choice.toLowerCase());
      if (template) editor.narrative = template.narrative;
      else if (choice.toLowerCase() === 'evidence') editor.narrative += '\nEvidence logged.';
      else editor.caseNumber = choice;
      renderEditor(true);
    }
  });
  $('record-editor').addEventListener('change', (ev) => {
    if (!editor || !ev.target.dataset.charge) return;
    const name = ev.target.dataset.charge;
    syncEditorFields();
    if (ev.target.checked) editor.charges.push({ name: name, fine: Number(ev.target.dataset.fine) || 0 });
    else editor.charges = editor.charges.filter((c) => c.name !== name);
    const totalEl = $('record-editor').querySelector('.muted');
    if (totalEl) totalEl.textContent = 'Total $' + chargeTotal(editor.charges);
    nui('saveDraft', { record: editor });
  });
  $('btn-postal').addEventListener('click', () => nui('gotoPostal', { code: $('postal-q').value }));
  $('btn-save-officer').addEventListener('click', () => nui('saveOfficer', { name: $('set-name').value, unit: $('set-unit').value, department: $('set-dept').value, badge: $('set-badge').value }));
  $('card-close').addEventListener('click', () => { hud.card = null; hud.documents = null; nui('dismissCard'); renderCard(); });
  $('doc-prev').addEventListener('click', () => { hud.docIndex = hud.docIndex <= 1 ? hud.documents.length : hud.docIndex - 1; renderCard(); });
  $('doc-next').addEventListener('click', () => { hud.docIndex = hud.docIndex >= hud.documents.length ? 1 : hud.docIndex + 1; renderCard(); });
  window.addEventListener('keydown', (ev) => {
    if (hud.workspaceOpen && !ev.repeat) {
      const tab = { F1:'overview', F2:'lpr', F5:'lookup', F6:'records', F7:'dispatch', F8:'map' }[ev.key];
      if (tab) { ev.preventDefault(); setTab(tab); return; }
      if (ev.key === 'F11') { ev.preventDefault(); nui('close'); return; }
    }
    if (ev.key === 'Escape') nui('close');
    if ((hud.card || hud.documents) && (ev.key === '\\' || ev.key === 'Escape')) { hud.card = null; hud.documents = null; nui('dismissCard'); renderCard(); }
    if (hud.documents && ev.key === 'ArrowLeft') $('doc-prev').click();
    if (hud.documents && ev.key === 'ArrowRight') $('doc-next').click();
  });
  $('id-card').addEventListener('mousedown', (ev) => {
    if (!hud.workspaceOpen) return;
    drag = { x: ev.clientX - $('id-card').offsetLeft, y: ev.clientY - $('id-card').offsetTop };
  });
  window.addEventListener('mousemove', (ev) => {
    if (!drag) return;
    $('id-card').style.left = (ev.clientX - drag.x) + 'px';
    $('id-card').style.top = (ev.clientY - drag.y) + 'px';
    $('id-card').style.right = 'auto';
  });
  window.addEventListener('mouseup', () => { drag = null; });

  window.addEventListener('message', (event) => {
    const data = event.data || {};
    if (data.action === 'open') {
      viewingOffer = false;
      hud.workspaceOpen = true;
      if (data.state) Object.assign(state, data.state);
      setTab(data.tab || 'dispatch');
    }
    if (data.action === 'close') { hud.workspaceOpen = false; render(); }
    if (data.action === 'tab') setTab(data.tab);
    if (data.action === 'state') {
      // A complete Lua snapshot omits nil keys when calls are cleared.
      Object.assign(state, { activeCall:null, offeredCall:null, callStarted:null, draft:null }, data.state || {});
      if (!state.offeredCall) viewingOffer = false;
      render();
    }
    if (data.action === 'hud') {
      Object.assign(hud, data);
      if (data.officer) state.officer = data.officer;
      if (data.duty) state.duty = data.duty;
      if (data.activeCall !== undefined) state.activeCall = data.activeCall;
      // The 200 ms location feed must not rebuild forms while an officer types.
      renderMonitor();
      if (hud.workspaceOpen) {
        renderDispatch();
        if (state.tab === 'map') drawMap();
        if (state.tab === 'lpr') renderLpr();
        if (state.tab === 'overview') renderOverview();
      }
    }
    if (data.action === 'searchResult') { lookup = data.result || lookup; for (const key of ["people","vehicles"]) lookup[key] = Object.values(lookup[key] || {}); renderLookup(); }
    if (data.action === 'recordSaved') { editor = null; render(); }
    if (data.action === 'printed') {
      playPrint();
      const receipt = data.receipt || {};
      $('receipt').innerHTML = '<b>RECEIPT ' + (receipt.number || '') + '</b><br>' + (receipt.recordType || '') + ' ' + (receipt.recordNumber || '') + '<br>' + (receipt.subject || '') + '<br>$' + (receipt.fine || 0);
      show($('receipt'), true);
      setTimeout(() => show($('receipt'), false), 3500);
    }
    if (data.action === 'card') { hud.card = data.card || null; hud.documents = data.documents || null; hud.docIndex = data.docIndex || 1; hud.workspaceOpen = data.draggable || hud.workspaceOpen; renderCard(); }
    if (data.action === 'dismissCard') { hud.card = null; hud.documents = null; renderCard(); }
  });

  function tickClock() {
    const elapsed = state.callStarted ? Math.max(0, Math.floor(Date.now() / 1000) - state.callStarted) : 0;
    const mm = String(Math.floor(elapsed / 60)).padStart(2, '0');
    const ss = String(elapsed % 60).padStart(2, '0');
    $('call-timer').textContent = state.activeCall ? (mm + ':' + ss) : '00:00';
    if ($('elapsed')) $('elapsed').textContent = 'ELAPSED  ' + $('call-timer').textContent;
    $('top-clock').textContent = new Date().toTimeString().slice(0,5);
  }

  if (!inGame) {
    document.body.classList.add('preview');
    demo();
    if (preview === 'lpr' || preview === 'lookup' || preview === 'records' || preview === 'dispatch' || preview === 'map') setTab(preview);
    else if (hud.workspaceOpen) setTab(preview === 'overview' ? 'overview' : 'dispatch');
    render();
    setInterval(tickClock, 1000);
  } else {
    render();
    setInterval(tickClock, 1000);
  }
})();
