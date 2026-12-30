DelibMdt = DelibMdt or {}

local Wheel = {}
DelibMdt.Wheel = Wheel

-- MDT-owned wheel actions only. Run Plate, Check ID, and Hand Paperwork
-- already exist as DELIB_Interactions built-ins and must not be registered twice.
Wheel.MdtActions = {
    { id = 'DELIB_MDT.open', label = 'Open Police Computer' },
    { id = 'DELIB_MDT.monitor', label = 'Toggle Patrol Monitor' },
}

Wheel.BuiltinDuplicates = {
    ['Run Plate'] = true,
    ['Check ID'] = true,
    ['Hand Paperwork'] = true,
}

function Wheel.Labels(actions)
    actions = actions or Wheel.MdtActions
    local labels = {}
    for i = 1, #actions do
        labels[#labels + 1] = actions[i].label
    end
    return labels
end

function Wheel.HasBuiltinDuplicate(actions)
    actions = actions or Wheel.MdtActions
    for i = 1, #actions do
        if Wheel.BuiltinDuplicates[actions[i].label] then
            return true, actions[i].label
        end
    end
    return false
end
