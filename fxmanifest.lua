fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'DELIB_MDT'
author 'DeliberationRoom'
description 'DELIB MDT — Standalone patrol monitor and police computer for FiveM'
version '1.0.0'

ui_page 'html/index.html'

shared_scripts {
    'shared/time.lua',
    'config.lua',
    'shared/resources.lua',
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

client_scripts {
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

server_scripts {
    'server/store.lua',
    'server/main.lua',
    'server/exports.lua',
    'server/commands.lua',
}

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/map/gtav-sat.jpg',
    'html/map/MAP-LICENSE.txt',
    'html/sounds/printer.ogg',
    'data/postals.json',
    'data/POSTALS-LICENSE.txt',
}
