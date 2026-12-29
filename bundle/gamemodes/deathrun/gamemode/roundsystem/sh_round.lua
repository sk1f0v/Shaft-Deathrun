
ROUND = ROUND or {}

-- Create round state constants

ROUND_CURRENT = ROUND_CURRENT or -1 -- preserve active round during Lua refresh

ROUND_TABLE = ROUND_TABLE or {}

function ROUND:AddState( r, fOnEnter, fOnThink, fOnExit ) -- constant int, and 3 functions
	ROUND_TABLE[r] = {
		OnEnter = fOnEnter,
		OnThink = fOnThink,
		OnExit = fOnExit
	}
end

function ROUND:RoundThink( r )
	if not ROUND_TABLE[r] then return end

	ROUND_TABLE[r].OnThink()
end

function ROUND:GetCurrent()
	return ROUND_CURRENT
end

hook.Add("Think", "ROUND_THINK", function() -- keep thinking for the current round, i.e. to check for living players
	ROUND:RoundThink( ROUND_CURRENT )
end)

