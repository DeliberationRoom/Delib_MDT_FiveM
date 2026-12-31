DelibMdt = DelibMdt or {}

local Map = {}
DelibMdt.Map = Map

-- CreepPork satellite zoom 5 is 11×11 tiles of 256 px (2816×2816).
-- World +X is east, +Y is north; image Y grows downward.
Map.ImageSize = 2816
Map.Ax = 0.20947801
Map.Bx = 1250.7030
Map.Ay = -0.23777012
Map.By = 1930.2578

function Map.Project(x, y)
    x = tonumber(x) or 0.0
    y = tonumber(y) or 0.0
    return Map.Ax * x + Map.Bx, Map.Ay * y + Map.By
end

function Map.InImage(px, py, margin)
    margin = margin or 0
    return px >= -margin and py >= -margin and px <= Map.ImageSize + margin and py <= Map.ImageSize + margin
end
