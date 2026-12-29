DelibMdt = DelibMdt or {}

local WorldCache = {}
WorldCache.__index = WorldCache
DelibMdt.WorldCache = WorldCache

-- Small keyed cache that forgets its oldest entry once it holds more than `max`.
function WorldCache.New(max)
    return setmetatable({ max = max or 200, items = {}, order = {} }, WorldCache)
end

function WorldCache:Get(key)
    return self.items[key]
end

function WorldCache:Remove(key)
    if self.items[key] == nil then
        return
    end
    self.items[key] = nil
    for i = 1, #self.order do
        if self.order[i] == key then
            table.remove(self.order, i)
            break
        end
    end
end

function WorldCache:Set(key, value)
    if self.items[key] == nil then
        self.order[#self.order + 1] = key
    end
    self.items[key] = value
    while #self.order > self.max do
        self.items[table.remove(self.order, 1)] = nil
    end
end

function WorldCache:Count()
    return #self.order
end

-- Drop every entry for which keep(key, value) is false.
function WorldCache:Prune(keep)
    for i = #self.order, 1, -1 do
        local key = self.order[i]
        if not keep(key, self.items[key]) then
            self.items[key] = nil
            table.remove(self.order, i)
        end
    end
end
