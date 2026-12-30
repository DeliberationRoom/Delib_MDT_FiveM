DelibMdt = DelibMdt or {}

local Constants = {}
DelibMdt.Constants = Constants

Constants.ResourceVersion = '1.0.0'
Constants.NarrativeLimit = 10000
Constants.TowLogMax = 500
Constants.LprHistoryCap = 20
Constants.RecentSearchCap = 8
Constants.RememberBatchMax = 48
Constants.RegistryPeopleMax = 400
Constants.RegistryVehiclesMax = 400
Constants.NameMaxLen = 64
Constants.PlateMaxLen = 8

Constants.RecordTypes = {
    Incident = 'Incident report',
    Citation = 'Citation',
    Warning = 'Warning',
    Arrest = 'Arrest report',
}

Constants.SafetyFlags = { 'Armed', 'Violent', 'Flight Risk', 'Mental Health', 'Gang' }

Constants.DutyStatuses = { 'In Service', 'En Route', 'On Scene', 'Busy', 'Off Duty' }

Constants.BackupTypes = { 'Code 2', 'Code 3', 'EMS', 'Tow', 'Fire', 'Prisoner Transport' }

Constants.NonCleanFlags = {
    STOLEN = true,
    BOLO = true,
    WANTED = true,
    HOTLIST = true,
    ['REG EXPIRED'] = true,
    UNINSURED = true,
    ['LIC SUSPENDED'] = true,
}

Constants.Templates = {
    {
        name = 'Traffic Collision',
        narrative = 'RESPONSE / LOCATION:\n\nINVOLVED PARTIES / VEHICLES:\n\nSTATEMENTS:\n\nDAMAGE / INJURIES:\n\nINVESTIGATION / ACTION TAKEN:\n',
    },
    {
        name = 'DUI',
        narrative = 'REASON FOR STOP:\n\nDRIVING / PHYSICAL OBSERVATIONS:\n\nSTATEMENTS:\n\nTESTS OFFERED / RESULTS:\n\nEVIDENCE / DISPOSITION:\n',
    },
    {
        name = 'Pursuit',
        narrative = 'REASON FOR PURSUIT:\n\nROUTE / CONDITIONS:\n\nUNITS INVOLVED:\n\nSIGNIFICANT EVENTS:\n\nTERMINATION / DISPOSITION:\n',
    },
    {
        name = 'Use of Force',
        narrative = 'INITIAL CONTACT:\n\nSUBJECT ACTIONS:\n\nDE-ESCALATION / WARNINGS:\n\nFORCE USED / REASON:\n\nMEDICAL AID / NOTIFICATIONS:\n',
    },
    {
        name = 'Supplemental',
        narrative = 'RELATED CASE:\n\nNEW INFORMATION:\n\nFOLLOW-UP ACTIONS:\n\nEVIDENCE / ATTACHMENTS:\n\nDISPOSITION:\n',
    },
}

Constants.Phrases = {
    'Driver was cooperative.',
    'Driver was uncooperative.',
    'Vehicle and occupants searched; nothing found.',
    'Suspect read Miranda rights.',
    'Odor of alcohol detected.',
    'Field sobriety test administered.',
    'Suspect transported to Mission Row PD.',
    'Vehicle released to registered owner.',
}

function Constants.IsRecordType(value)
    return value == Constants.RecordTypes.Incident
        or value == Constants.RecordTypes.Citation
        or value == Constants.RecordTypes.Warning
        or value == Constants.RecordTypes.Arrest
end
