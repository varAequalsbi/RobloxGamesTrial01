--!strict
local tuning = require(script.Parent.PrototypeConfig).Player
local timeline = require(game:GetService("ReplicatedStorage").Shared.CombatTimeline)
local minDot = math.cos(math.rad(tuning.AttackArc / 2))
local Melee = {}

function Melee.ready(last: number?, now: number): boolean
	return last == nil or now - last >= timeline.AttackCooldown
end

function Melee.inArc(root: CFrame, target: Vector3): boolean
	local delta = target - root.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if math.abs(delta.Y) > 4 or flat.Magnitude > tuning.AttackReach then return false end
	local look = root.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	return flat.Magnitude < 0.05 or (forward.Magnitude > 0.01 and forward.Unit:Dot(flat.Unit) >= minDot)
end

function Melee.hit(count: number): (number, number, boolean)
	if count + 1 >= tuning.CritEvery then
		return 0, tuning.CritDamage, true
	end
	return count + 1, tuning.BasicDamage, false
end

return Melee