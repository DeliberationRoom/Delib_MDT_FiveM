DelibMdt = DelibMdt or {}

local Nui = {}
DelibMdt.Nui = Nui

local focused = false

function Nui.Focus(enable)
    focused = enable and true or false
    SetNuiFocus(focused, focused)
    SetNuiFocusKeepInput(false)
end

function Nui.IsFocused()
    return focused
end

function Nui.Send(payload)
    SendNUIMessage(payload)
end

RegisterNUICallback('setTab', function(data, cb)
    if DelibMdt.SetLastTab then
        DelibMdt.SetLastTab(data and data.tab)
    end
    cb({ ok = true })
end)

RegisterNUICallback('close', function(_, cb)
    TriggerEvent('delib_mdt:client:closeWorkspace')
    cb({ ok = true })
end)

RegisterNUICallback('collapse', function(_, cb)
    TriggerEvent('delib_mdt:client:collapseWorkspace')
    cb({ ok = true })
end)

RegisterNUICallback('expand', function(_, cb)
    TriggerEvent('delib_mdt:client:expandWorkspace')
    cb({ ok = true })
end)

RegisterNUICallback('toggleLpr', function(_, cb)
    DelibMdt.LprClient.ToggleBoth()
    cb({ ok = true })
end)

RegisterNUICallback('search', function(data, cb)
    DelibMdt.World.ScanNearby()
    local nearby = DelibMdt.World.NearbyVehicles(Config.LookupNearbyRange or 25.0)
    local lprPlate = DelibMdt.LprClient.LivePlate()
    TriggerServerEvent('delib_mdt:server:search', data.query or '', data.mode or 'all', nearby, lprPlate)
    cb({ ok = true })
end)

RegisterNUICallback('lookupSuggest', function(_, cb)
    local nearby = DelibMdt.World.NearbyVehicles(Config.LookupNearbyRange or 25.0)
    local lprPlate = DelibMdt.LprClient.LivePlate()
    local plate, source = DelibMdt.Lookup.AutoSuggest(nearby, lprPlate)
    cb({
        ok = true,
        nearby = nearby,
        lprPlate = lprPlate or '',
        suggestPlate = plate or '',
        source = source,
    })
end)

RegisterNUICallback('saveRecord', function(data, cb)
    local record = data.record or data
    if data.printNow then
        record.printNow = true
    end
    TriggerServerEvent('delib_mdt:server:saveRecord', record)
    cb({ ok = true })
end)

RegisterNUICallback('voidRecord', function(data, cb)
    TriggerServerEvent('delib_mdt:server:voidRecord', data.id, data.voided)
    cb({ ok = true })
end)

RegisterNUICallback('deleteRecord', function(data, cb)
    TriggerServerEvent('delib_mdt:server:deleteRecord', data and data.id)
    cb({ ok = true })
end)

RegisterNUICallback('handPaperworkItem', function(data, cb)
    TriggerServerEvent('delib_mdt:server:handPaperwork', data or {})
    cb({ ok = true })
end)

RegisterNUICallback('closePaperwork', function(_, cb)
    TriggerEvent('delib_mdt:client:paperworkClosed')
    cb({ ok = true })
end)

RegisterNUICallback('callCoroner', function(_, cb)
    TriggerEvent('delib_mdt:client:callCoroner')
    cb({ ok = true })
end)

RegisterNUICallback('printRecord', function(data, cb)
    TriggerServerEvent('delib_mdt:server:printRecord', data.id)
    cb({ ok = true })
end)

RegisterNUICallback('saveDraft', function(data, cb)
    TriggerServerEvent('delib_mdt:server:saveDraft', data)
    cb({ ok = true })
end)

RegisterNUICallback('discardDraft', function(_, cb)
    TriggerServerEvent('delib_mdt:server:discardDraft')
    cb({ ok = true })
end)

RegisterNUICallback('toggleHotlist', function(data, cb)
    TriggerServerEvent('delib_mdt:server:toggleHotlist', data.plate)
    cb({ ok = true })
end)

RegisterNUICallback('toggleFlag', function(data, cb)
    TriggerServerEvent('delib_mdt:server:toggleFlag', data.name, data.flag)
    cb({ ok = true })
end)

RegisterNUICallback('addCharge', function(data, cb)
    TriggerServerEvent('delib_mdt:server:addCharge', data.kind, data.name, data.fine, data.group)
    cb({ ok = true })
end)

RegisterNUICallback('linkCase', function(data, cb)
    TriggerServerEvent('delib_mdt:server:linkCase', data.id, data.caseNumber)
    cb({ ok = true })
end)

RegisterNUICallback('attachArrest', function(data, cb)
    TriggerServerEvent('delib_mdt:server:attachArrest', data.incidentId, data.arrestId)
    cb({ ok = true })
end)

RegisterNUICallback('detachArrest', function(data, cb)
    TriggerServerEvent('delib_mdt:server:detachArrest', data.incidentId, data.arrestId)
    cb({ ok = true })
end)

RegisterNUICallback('linkArrestIncident', function(data, cb)
    TriggerServerEvent('delib_mdt:server:linkArrestIncident', data.arrestId, data.incidentId)
    cb({ ok = true })
end)

RegisterNUICallback('addEvidence', function(data, cb)
    TriggerServerEvent('delib_mdt:server:addEvidence', data.id, data.item)
    cb({ ok = true })
end)

RegisterNUICallback('appendCustody', function(data, cb)
    TriggerServerEvent('delib_mdt:server:appendCustody', data.id, data.evidenceId, data.action)
    cb({ ok = true })
end)

RegisterNUICallback('court', function(data, cb)
    TriggerServerEvent('delib_mdt:server:court', data.id)
    cb({ ok = true })
end)

RegisterNUICallback('saveOfficer', function(data, cb)
    TriggerServerEvent('delib_mdt:server:saveOfficer', data)
    cb({ ok = true })
end)

RegisterNUICallback('saveSettings', function(data, cb)
    TriggerServerEvent('delib_mdt:server:saveSettings', data)
    cb({ ok = true })
end)

RegisterNUICallback('setDuty', function(data, cb)
    local status = data and data.status
    TriggerServerEvent('delib_mdt:server:setDuty', DelibMdt.Duty.ToLabel(status))
    local core = DelibMdt.World.CoreResource()
    if core then
        pcall(function()
            local officer = exports[core]:GetLocalOfficer()
            local plan = DelibMdt.Duty.CorePlan(status, officer)
            if plan.action == 'setDuty' then
                exports[core]:RequestDuty(plan.onDuty, plan.availability and { availability = plan.availability } or nil)
            else
                exports[core]:RequestAvailability(plan.availability)
            end
        end)
    end
    cb({ ok = true })
end)

RegisterNUICallback('endCall', function(_, cb)
    TriggerServerEvent('delib_mdt:server:endCall')
    cb({ ok = true })
end)

RegisterNUICallback('acceptCall', function(_, cb)
    TriggerServerEvent('delib_mdt:server:acceptCall')
    cb({ ok = true })
end)

RegisterNUICallback('requestBackup', function(data, cb)
    TriggerServerEvent('delib_mdt:server:requestBackup', data.kind)
    cb({ ok = true })
end)

RegisterNUICallback('toggleFront', function(_, cb)
    DelibMdt.LprClient.ToggleFront()
    cb({ ok = true })
end)

RegisterNUICallback('toggleRear', function(_, cb)
    DelibMdt.LprClient.ToggleRear()
    cb({ ok = true })
end)

RegisterNUICallback('toggleLock', function(_, cb)
    DelibMdt.LprClient.ToggleLock()
    cb({ ok = true })
end)

RegisterNUICallback('waypoint', function(data, cb)
    if data.x and data.y then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
    end
    cb({ ok = true })
end)

RegisterNUICallback('gotoPostal', function(data, cb)
    TriggerServerEvent('delib_mdt:server:lookupPostal', data.code)
    cb({ ok = true })
end)

RegisterNUICallback('clearBadges', function(data, cb)
    TriggerServerEvent('delib_mdt:server:clearBadges', data.kind)
    cb({ ok = true })
end)

RegisterNUICallback('dismissCard', function(_, cb)
    TriggerEvent('delib_mdt:client:dismissCard')
    cb({ ok = true })
end)

RegisterNUICallback('cycleDocs', function(data, cb)
    TriggerEvent('delib_mdt:client:cycleDocs', data and data.direction or 1, data and data.index)
    cb({ ok = true })
end)

RegisterNUICallback('seed', function(_, cb)
    TriggerServerEvent('delib_mdt:server:seed')
    cb({ ok = true })
end)
