DelibMdt = DelibMdt or {}

local VehicleColors = {}
DelibMdt.VehicleColors = VehicleColors

-- GTA V paint index ranges (inclusive) mapped to the plain colour words officers read off a plate check.
local RANGES = {
    { 0, 2, 'BLACK' }, { 3, 5, 'SILVER' }, { 6, 6, 'GRAY' }, { 7, 9, 'SILVER' }, { 10, 11, 'GRAY' },
    { 12, 12, 'BLACK' }, { 13, 14, 'GRAY' }, { 15, 16, 'BLACK' }, { 17, 18, 'SILVER' }, { 19, 19, 'GRAY' },
    { 20, 20, 'SILVER' }, { 21, 22, 'BLACK' }, { 23, 26, 'SILVER' }, { 27, 35, 'RED' }, { 36, 36, 'ORANGE' },
    { 37, 37, 'GOLD' }, { 38, 38, 'ORANGE' }, { 39, 40, 'RED' }, { 41, 41, 'ORANGE' }, { 42, 42, 'YELLOW' },
    { 43, 48, 'RED' }, { 49, 60, 'GREEN' }, { 61, 87, 'BLUE' }, { 88, 89, 'YELLOW' }, { 90, 90, 'BROWN' },
    { 91, 91, 'YELLOW' }, { 92, 92, 'GREEN' }, { 93, 95, 'BEIGE' }, { 96, 104, 'BROWN' }, { 105, 107, 'BEIGE' },
    { 108, 110, 'BROWN' }, { 111, 112, 'WHITE' }, { 113, 113, 'BEIGE' }, { 114, 115, 'BROWN' },
    { 116, 116, 'BEIGE' }, { 117, 120, 'SILVER' }, { 121, 122, 'WHITE' }, { 123, 124, 'ORANGE' },
    { 125, 125, 'GREEN' }, { 126, 126, 'YELLOW' }, { 127, 127, 'BLUE' }, { 128, 128, 'GREEN' },
    { 129, 129, 'BROWN' }, { 130, 130, 'ORANGE' }, { 131, 132, 'WHITE' }, { 133, 133, 'GREEN' },
    { 134, 134, 'WHITE' }, { 135, 137, 'PINK' }, { 138, 138, 'ORANGE' }, { 139, 139, 'GREEN' },
    { 140, 141, 'BLUE' }, { 142, 142, 'PURPLE' }, { 143, 143, 'RED' }, { 144, 144, 'GREEN' },
    { 145, 145, 'PURPLE' }, { 146, 146, 'BLUE' }, { 147, 147, 'BLACK' }, { 148, 149, 'PURPLE' },
    { 150, 150, 'RED' }, { 151, 152, 'GREEN' }, { 153, 154, 'BROWN' }, { 155, 155, 'GREEN' },
    { 156, 156, 'SILVER' }, { 157, 157, 'BLUE' }, { 158, 159, 'GOLD' },
}

local PALETTE = {
    { 'BLACK', 20, 20, 20 }, { 'WHITE', 240, 240, 240 }, { 'SILVER', 190, 190, 195 }, { 'GRAY', 110, 110, 115 },
    { 'RED', 190, 30, 30 }, { 'BLUE', 30, 70, 180 }, { 'GREEN', 40, 130, 60 }, { 'YELLOW', 235, 210, 40 },
    { 'ORANGE', 235, 130, 30 }, { 'BROWN', 100, 65, 35 }, { 'BEIGE', 205, 185, 145 }, { 'PURPLE', 110, 50, 150 },
    { 'PINK', 235, 120, 170 }, { 'GOLD', 200, 165, 60 },
}

function VehicleColors.FromIndex(index)
    index = tonumber(index)
    if not index then
        return 'UNKNOWN'
    end
    for i = 1, #RANGES do
        local range = RANGES[i]
        if index >= range[1] and index <= range[2] then
            return range[3]
        end
    end
    return 'UNKNOWN'
end

-- Custom paint jobs only give raw RGB, so pick the closest named colour.
function VehicleColors.FromRgb(r, g, b)
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if not (r and g and b) then
        return 'UNKNOWN'
    end
    local best, bestDist = 'UNKNOWN', math.huge
    for i = 1, #PALETTE do
        local c = PALETTE[i]
        local dist = (r - c[2]) ^ 2 + (g - c[3]) ^ 2 + (b - c[4]) ^ 2
        if dist < bestDist then
            best, bestDist = c[1], dist
        end
    end
    return best
end
