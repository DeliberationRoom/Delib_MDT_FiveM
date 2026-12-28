DelibMdt = DelibMdt or {}

local Court = {}
DelibMdt.Court = Court

local Constants = DelibMdt.Constants
local Records = DelibMdt.Records

function Court.Review(record, roll, now)
    if type(record) ~= 'table' or record.voided then
        return false, 'voided'
    end
    if record.courtOutcome and record.courtOutcome ~= '' then
        return false, 'already_reviewed'
    end
    if record.recordType ~= Constants.RecordTypes.Citation and record.recordType ~= Constants.RecordTypes.Arrest then
        return false, 'unsupported_type'
    end
    roll = tonumber(roll)
    if not roll or roll < 0 or roll >= 100 then
        return false, 'invalid_roll'
    end
    if record.recordType == Constants.RecordTypes.Citation then
        if roll < 55 then
            record.courtOutcome = 'Paid'
        elseif roll < 75 then
            record.courtOutcome = 'Dismissed'
        elseif roll < 90 then
            record.courtOutcome = 'Contested - upheld'
        else
            record.courtOutcome = 'Contested - dismissed'
        end
    else
        if roll < 60 then
            record.courtOutcome = 'Convicted - 30 days custody'
        elseif roll < 85 then
            record.courtOutcome = 'Plea agreement - probation'
        else
            record.courtOutcome = 'Charges dismissed'
        end
    end
    record.courtReviewedAt = Records.Stamp(now)
    return true, record.courtOutcome
end
