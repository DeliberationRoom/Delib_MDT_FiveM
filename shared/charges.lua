DelibMdt = DelibMdt or {}

local Charges = {}
DelibMdt.Charges = Charges

Charges.Violations = {
    { name = 'Speeding (1-10 mph over)', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Speeding (11-20 mph over)', fine = 200, category = 'Traffic', group = 'Driving' },
    { name = 'Speeding (21+ mph over)', fine = 350, category = 'Traffic', group = 'Driving' },
    { name = 'Failure to stop at a stop sign', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Red light violation', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'Reckless driving', fine = 500, category = 'Traffic', group = 'Driving' },
    { name = 'Failure to yield', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'Failure to signal', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Following too closely', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'Improper lane change', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'Unsafe passing', fine = 200, category = 'Traffic', group = 'Driving' },
    { name = 'Driving against traffic', fine = 300, category = 'Traffic', group = 'Driving' },
    { name = 'Illegal U-turn', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'Failure to obey a traffic-control device', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'Blocking an intersection', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Driving without headlights', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Distracted driving', fine = 200, category = 'Traffic', group = 'Driving' },
    { name = 'Seat belt violation', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Illegal parking', fine = 75, category = 'Traffic', group = 'Driving' },
    { name = 'Parking in a fire lane', fine = 250, category = 'Traffic', group = 'Driving' },
    { name = 'Excessive window tint', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Defective vehicle equipment', fine = 100, category = 'Traffic', group = 'Driving' },
    { name = 'Unregistered vehicle', fine = 250, category = 'Traffic', group = 'Driving' },
    { name = 'Expired registration', fine = 150, category = 'Traffic', group = 'Driving' },
    { name = 'No proof of insurance', fine = 250, category = 'Traffic', group = 'Driving' },
    { name = 'Driving without a valid licence', fine = 300, category = 'Traffic', group = 'Driving' },
    { name = 'Driving with an open alcohol container', fine = 250, category = 'Traffic', group = 'Driving' },
}

Charges.Arrests = {
    { name = 'Driving under the influence', fine = 1000, category = 'Misdemeanor', group = 'Driving' },
    { name = 'Driving with a suspended licence', fine = 500, category = 'Misdemeanor', group = 'Driving' },
    { name = 'Reckless driving', fine = 500, category = 'Misdemeanor', group = 'Driving' },
    { name = 'Exhibition of speed / street racing', fine = 1000, category = 'Misdemeanor', group = 'Driving' },
    { name = 'Driving with a revoked licence', fine = 1000, category = 'Misdemeanor', group = 'Driving' },
    { name = 'Leaving the scene of a collision', fine = 1500, category = 'Misdemeanor', group = 'Driving' },
    { name = 'Hit-and-run involving injury', fine = 5000, category = 'Felony', group = 'Driving' },
    { name = 'Evading a peace officer', fine = 5000, category = 'Felony', group = 'Driving' },
    { name = 'Aggravated fleeing / felony evasion', fine = 10000, category = 'Felony', group = 'Driving' },
    { name = 'Vehicular assault', fine = 10000, category = 'Felony', group = 'Driving' },
    { name = 'Vehicular manslaughter', fine = 25000, category = 'Felony', group = 'Driving' },
    { name = 'Resisting arrest', fine = 1000, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Disorderly conduct', fine = 500, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Public intoxication', fine = 500, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Trespassing', fine = 500, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Obstructing a peace officer', fine = 1000, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Providing false identification', fine = 1000, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Filing a false police report', fine = 1000, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Misuse of emergency services', fine = 500, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Impersonating a peace officer', fine = 5000, category = 'Felony', group = 'Public Order' },
    { name = 'Tampering with evidence', fine = 5000, category = 'Felony', group = 'Public Order' },
    { name = 'Witness intimidation', fine = 10000, category = 'Felony', group = 'Public Order' },
    { name = 'Violating a protective order', fine = 2500, category = 'Misdemeanor', group = 'Public Order' },
    { name = 'Criminal mischief / vandalism', fine = 1000, category = 'Misdemeanor', group = 'Property' },
    { name = 'Shoplifting', fine = 500, category = 'Misdemeanor', group = 'Property' },
    { name = 'Petty theft', fine = 500, category = 'Misdemeanor', group = 'Property' },
    { name = 'Grand theft', fine = 5000, category = 'Felony', group = 'Property' },
    { name = 'Grand theft auto', fine = 5000, category = 'Felony', group = 'Property' },
    { name = 'Possession of a stolen vehicle', fine = 5000, category = 'Felony', group = 'Property' },
    { name = 'Possession of stolen property', fine = 2500, category = 'Misdemeanor', group = 'Property' },
    { name = 'Vehicle burglary', fine = 5000, category = 'Felony', group = 'Property' },
    { name = 'Residential burglary', fine = 10000, category = 'Felony', group = 'Property' },
    { name = 'Commercial burglary', fine = 7500, category = 'Felony', group = 'Property' },
    { name = 'Robbery', fine = 10000, category = 'Felony', group = 'Property' },
    { name = 'Armed robbery', fine = 20000, category = 'Felony', group = 'Property' },
    { name = 'Carjacking', fine = 20000, category = 'Felony', group = 'Property' },
    { name = 'Arson', fine = 15000, category = 'Felony', group = 'Property' },
    { name = 'Fraud', fine = 5000, category = 'Felony', group = 'Property' },
    { name = 'Identity theft', fine = 5000, category = 'Felony', group = 'Property' },
    { name = 'Assault', fine = 1000, category = 'Misdemeanor', group = 'Person' },
    { name = 'Battery', fine = 1500, category = 'Misdemeanor', group = 'Person' },
    { name = 'Aggravated assault', fine = 10000, category = 'Felony', group = 'Person' },
    { name = 'Aggravated battery', fine = 10000, category = 'Felony', group = 'Person' },
    { name = 'Assault on a peace officer', fine = 15000, category = 'Felony', group = 'Person' },
    { name = 'Assault with a deadly weapon', fine = 10000, category = 'Felony', group = 'Person' },
    { name = 'Criminal threats', fine = 2500, category = 'Misdemeanor', group = 'Person' },
    { name = 'Harassment', fine = 1000, category = 'Misdemeanor', group = 'Person' },
    { name = 'Stalking', fine = 5000, category = 'Felony', group = 'Person' },
    { name = 'False imprisonment', fine = 5000, category = 'Felony', group = 'Person' },
    { name = 'Kidnapping', fine = 25000, category = 'Felony', group = 'Person' },
    { name = 'Attempted murder', fine = 50000, category = 'Felony', group = 'Person' },
    { name = 'Manslaughter', fine = 25000, category = 'Felony', group = 'Person' },
    { name = 'Murder', fine = 100000, category = 'Felony', group = 'Person' },
    { name = 'Unlawful concealed carry', fine = 2500, category = 'Misdemeanor', group = 'Weapons' },
    { name = 'Possession of a prohibited weapon', fine = 5000, category = 'Felony', group = 'Weapons' },
    { name = 'Possession of a firearm by a prohibited person', fine = 10000, category = 'Felony', group = 'Weapons' },
    { name = 'Brandishing a firearm', fine = 5000, category = 'Felony', group = 'Weapons' },
    { name = 'Negligent discharge of a firearm', fine = 5000, category = 'Felony', group = 'Weapons' },
    { name = 'Shooting at an occupied vehicle', fine = 20000, category = 'Felony', group = 'Weapons' },
    { name = 'Shooting at an occupied building', fine = 20000, category = 'Felony', group = 'Weapons' },
    { name = 'Possession of a stolen firearm', fine = 5000, category = 'Felony', group = 'Weapons' },
    { name = 'Firearms trafficking', fine = 25000, category = 'Felony', group = 'Weapons' },
    { name = 'Possession of a controlled substance', fine = 2500, category = 'Felony', group = 'Drugs' },
    { name = 'Possession with intent to distribute', fine = 10000, category = 'Felony', group = 'Drugs' },
    { name = 'Sale or distribution of a controlled substance', fine = 10000, category = 'Felony', group = 'Drugs' },
    { name = 'Drug manufacturing', fine = 20000, category = 'Felony', group = 'Drugs' },
    { name = 'Drug trafficking', fine = 25000, category = 'Felony', group = 'Drugs' },
    { name = 'Outstanding warrant', fine = 0, category = 'Warrant', group = 'Warrants' },
}

Charges.ArrestGroups = { 'Driving', 'Public Order', 'Property', 'Person', 'Weapons', 'Drugs', 'Warrants', 'Other' }

local function copyList(list)
    local out = {}
    for i = 1, #list do
        local item = list[i]
        out[i] = {
            name = item.name,
            fine = item.fine,
            category = item.category,
            group = item.group,
        }
    end
    return out
end

function Charges.Catalog(kind, custom)
    local base = kind == 'arrest' and copyList(Charges.Arrests) or copyList(Charges.Violations)
    if type(custom) == 'table' then
        for i = 1, #custom do
            local item = custom[i]
            if item and item.name and item.name ~= '' then
                base[#base + 1] = {
                    name = item.name,
                    fine = tonumber(item.fine) or 0,
                    category = item.category or (kind == 'arrest' and 'Misdemeanor' or 'Traffic'),
                    group = item.group or 'Other',
                }
            end
        end
    end
    return base
end

function Charges.Find(catalog, name)
    if type(name) ~= 'string' then
        return nil
    end
    local wanted = name:lower()
    for i = 1, #catalog do
        if catalog[i].name:lower() == wanted then
            return catalog[i]
        end
    end
    return nil
end

function Charges.Total(items)
    local total = 0
    if type(items) ~= 'table' then
        return 0
    end
    for i = 1, #items do
        local item = items[i]
        local fine = tonumber(item and (item.fine or item.Fine)) or 0
        local count = tonumber(item and (item.count or item.Count)) or 1
        if count < 1 then
            count = 1
        end
        total = total + (fine * count)
    end
    return total
end

function Charges.Summary(items)
    local parts = {}
    if type(items) ~= 'table' then
        return ''
    end
    for i = 1, #items do
        local item = items[i]
        if item and item.name then
            local count = tonumber(item.count) or 1
            if count > 1 then
                parts[#parts + 1] = item.name .. ' x' .. count
            else
                parts[#parts + 1] = item.name
            end
        end
    end
    return table.concat(parts, '; ')
end

function Charges.AddCustom(list, name, fine, category, group)
    list = list or {}
    name = tostring(name or ''):match('^%s*(.-)%s*$')
    if name == '' then
        return list, false, 'empty_name'
    end
    for i = 1, #list do
        if list[i].name:lower() == name:lower() then
            return list, false, 'duplicate'
        end
    end
    list[#list + 1] = {
        name = name,
        fine = math.max(0, tonumber(fine) or 0),
        category = category or 'Custom',
        group = group or 'Other',
    }
    return list, true
end
