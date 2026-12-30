Config = Config or {}

-- Preferred sibling resource names. Runtime detection also tries common casing variants.
Config.CoreResourceName = 'DELIB_Core'
Config.InteractionsResourceName = 'DELIB_Interactions'
Config.NotificationsResourceName = 'DELIB_Notifications'

-- Letter / number / F-keys only. Backslash is the approved ID-card dismiss key.
Config.OpenKey = 'F11'
Config.MonitorKey = 'F10'
Config.LockKey = 'L'
Config.OverviewKey = 'F1'
Config.LprKey = 'F2'
Config.LookupKey = 'F5'
Config.RecordsKey = 'F6'
Config.DispatchKey = 'F7'
Config.MapKey = 'F8'
Config.LprToggleKey = 'F16'
Config.RadarToggleKey = 'F19'
Config.RadarLockKey = 'F21'
Config.RadarResetKey = 'F23'
Config.IdCardDismissKey = 'BACKSLASH'

Config.DevCommands = true
Config.SaveToDisk = true
Config.SaveDebounceMs = 1500
Config.StoreFile = 'data/mdt_store.json'
Config.PostalFile = 'data/postals.json'

Config.DefaultOfficer = {
    name = 'Jack Villa',
    badge = '923',
    department = 'LSPD',
    unit = '923',
}

Config.LprRange = 20.0
Config.LprLaneHalfWidth = 2.0
Config.LookupNearbyRange = 25.0
Config.WorldScanRange = 80.0
Config.LprScanMs = 200
Config.LprHoldMs = 1500
Config.LprPopup = false
Config.LprPopupRows = 3
Config.RadarRange = 80.0
Config.RadarLateral = 8.0
Config.RadarMinMph = 5
Config.RadarScanMs = 200
Config.PrintSounds = true
Config.RequireEmergencyVehicle = true
Config.DraftAutosaveMs = 5000
Config.HandoverLifetimeSec = 600
Config.RememberBatchMax = 48
Config.RegistryPeopleMax = 400
Config.RegistryVehiclesMax = 400

Config.LprAlerts = {
    Stolen = true,
    Bolo = true,
    OwnerWanted = true,
    Registration = true,
    Insurance = true,
    Licence = true,
    LocalHotlist = true,
}
