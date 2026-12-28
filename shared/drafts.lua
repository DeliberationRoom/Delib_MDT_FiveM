DelibMdt = DelibMdt or {}

local Drafts = {}
DelibMdt.Drafts = Drafts

local Constants = DelibMdt.Constants
local Records = DelibMdt.Records

function Drafts.Key(owner)
    return tostring(owner or 'default')
end

function Drafts.Save(store, owner, snapshot, now)
    store.drafts = store.drafts or {}
    if type(snapshot) ~= 'table' or type(snapshot.record) ~= 'table' then
        return nil, 'invalid_draft'
    end
    if not Constants.IsRecordType(snapshot.record.recordType) then
        return nil, 'invalid_type'
    end
    snapshot.savedAt = Records.Stamp(now)
    store.drafts[Drafts.Key(owner)] = snapshot
    return snapshot
end

function Drafts.Load(store, owner)
    store.drafts = store.drafts or {}
    return store.drafts[Drafts.Key(owner)]
end

function Drafts.Clear(store, owner)
    store.drafts = store.drafts or {}
    store.drafts[Drafts.Key(owner)] = nil
    return true
end
