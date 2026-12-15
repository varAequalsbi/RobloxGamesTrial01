--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Timeline = require(shared:WaitForChild("CombatTimeline") :: ModuleScript)
local action = shared:WaitForChild("CombatAction") :: RemoteEvent
local feedback = shared:WaitForChild("CombatFeedback") :: RemoteEvent
local Config = require(script.Parent.PrototypeConfig)
local Weapons = require(script.Parent.CombatTools)
local Melee = require(script.Parent.BasicMelee)
local GuardianVisual = require(script.Parent.GuardianVisual)
local Presentation = require(script.Parent.PresentationSignals)

type Arena = {
	model: Instance,
	floor: BasePart,
	spawn: BasePart,
	groundY: number,
	inset: number,
	tuning: typeof(Config.Guardians.Moss),
	theme: string,
}

local function describeArena(model: Instance, floorName: string, markerName: string, tuning: typeof(Config.Guardians.Moss), theme: string): Arena
	local floor = model:WaitForChild(floorName) :: BasePart
	return {
		model = model, floor = floor, spawn = model:WaitForChild(markerName) :: BasePart,
		groundY = floor.Position.Y + floor.Size.Y / 2, inset = tuning.AreaStrike.Radius + 1,
		tuning = tuning, theme = theme,
	}
end

local arenas: { [string]: Arena } = {}
for key, tuning in Config.Guardians do
	local model: Instance = workspace
	for _, child in tuning.Path do
		model = model:WaitForChild(child)
	end
	arenas[key] = describeArena(model, tuning.Floor, tuning.Spawn, tuning, key)
end
local encounter: Encounter? = nil
local started = false
local reportOutcome: ((Player, string) -> ())? = nil

type Dodge = {
	started: number,
	traveled: number,
	direction: Vector3,
	cast: RaycastParams,
	walkSpeed: number,
	autoOwned: boolean,
	previousOwner: Player?,
}

type Encounter = {
	arena: Arena,
	confirmedHits: number,
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	guardian: Model,
	pose: (CFrame, string, number, number, boolean) -> (),
	facing: CFrame,
	phase: "Awake" | "Approach" | "Windup" | "Recovery",
	phaseStart: number,
	phaseEnd: number,
	strike: "Close" | "Area",
	strikeCount: number,
	spotNext: number,
	warning: Part?,
	footsteps: number,
	walkBlend: number,
	health: number,
	flashUntil: number,
	attackStart: number?,
	dodge: Dodge?,
	dodgeReady: number,
	invulnerableUntil: number,
	lastRequest: number,
}

local function planar(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inArena(arena: Arena, position: Vector3): boolean
	local floor = arena.floor
	local relative = floor.CFrame:PointToObjectSpace(position)
	local half = floor.Size / 2
	return math.abs(relative.X) < half.X and math.abs(relative.Z) < half.Z
		and relative.Y >= half.Y - 1 and relative.Y < half.Y + 12
end

local function castParams(character: Model, guardian: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, guardian }
	params.RespectCanCollide = true
	return params
end

local function finishDodge(current: Encounter)
	local dodge = current.dodge
	if not dodge then
		return
	end
	current.dodge = nil
	if current.humanoid.Parent and current.humanoid.WalkSpeed == 0 then
		current.humanoid.WalkSpeed = dodge.walkSpeed
	end
	if current.root:IsDescendantOf(workspace) and current.root:CanSetNetworkOwnership() then
		if dodge.autoOwned then
			current.root:SetNetworkOwnershipAuto()
		elseif dodge.previousOwner and dodge.previousOwner.Parent ~= Players then
			current.root:SetNetworkOwnershipAuto()
		else
			current.root:SetNetworkOwner(dodge.previousOwner)
		end
	end
end

local function finish(current: Encounter, result: string)
	encounter = nil
	finishDodge(current)
	if current.warning then
		current.warning:Destroy()
	end
	Weapons.cancelDraw(current.player)
	Weapons.clear(current.guardian)
	current.guardian:Destroy()
	current.arena.model:SetAttribute("Engaged", false)
	if current.player.Parent == Players then
		current.player:SetAttribute("CombatState", result)
		current.player:SetAttribute("GuardianHealth", nil)
		current.player:SetAttribute("GuardianMaxHealth", nil)
		current.player:SetAttribute("GuardianIntent", nil)
		current.player:SetAttribute("GuardianName", nil)
		current.player:SetAttribute("GuardianTheme", nil)
		current.player:SetAttribute("GuardianWindowStart", nil)
		current.player:SetAttribute("GuardianWindowEnd", nil)
	end
	local callback = reportOutcome
	if callback then
		callback(current.player, result)
	end
end

local function enter(arena: Arena, player: Player, character: Model, humanoid: Humanoid, root: BasePart, now: number)
	local tuning = arena.tuning
	local initial = Vector3.new(arena.spawn.Position.X, arena.groundY, arena.spawn.Position.Z)
	local facing = CFrame.lookAt(initial, initial + Vector3.zAxis)
	local guardian, pose = GuardianVisual.create(arena.model, facing, tuning.FrostStyle)
	local maximum = tuning.MaxHealth
	if RunService:IsStudio() then
		local overrides: {[string]: number} = Config.StudioHealthMultipliers
		maximum = math.max(1, math.round(maximum * (overrides[arena.theme] or 1)))
	end
	encounter = {
		arena = arena, confirmedHits = 0,
		player = player, character = character, humanoid = humanoid, root = root,
		guardian = guardian, pose = pose, facing = facing,
		phase = "Awake", phaseStart = now, phaseEnd = now + tuning.AwakenTime,
		strike = "Close", strikeCount = 0, spotNext = 0, warning = nil, footsteps = 0, walkBlend = 0,
		health = maximum, flashUntil = 0, attackStart = nil, dodge = nil, dodgeReady = 0, invulnerableUntil = 0, lastRequest = 0,
	}
	humanoid.MaxHealth = Config.Player.MaxHealth
	humanoid.Health = humanoid.MaxHealth
	arena.model:SetAttribute("Engaged", true)
	player:SetAttribute("GuardianName", tuning.Name)
	player:SetAttribute("GuardianMaxHealth", maximum)
	player:SetAttribute("GuardianHealth", maximum)
	player:SetAttribute("GuardianIntent", "Awakening")
	player:SetAttribute("GuardianTheme", arena.theme)
	player:SetAttribute("CombatState", "Active")
	Presentation.emit(player, "Awaken", initial + Vector3.yAxis * 0.15, arena.theme)
end

-- All three tools end here. Only the encounter heartbeat resolves victory.
local function applyGuardianDamage(current: Encounter, position: Vector3, damage: number, effect: string, now: number)
	if encounter ~= current or current.health <= 0 or not current.guardian:IsDescendantOf(current.arena.model) then return end
	current.health = math.max(0, current.health - damage)
	current.flashUntil = now + 0.16
	current.player:SetAttribute("GuardianHealth", current.health)
	local text = "-" .. damage
	if effect == "Weak" then
		text = string.format("SPOT -%.2f", damage):gsub("%.?0+$", "")
	elseif effect == "Crit" then
		text = "CRIT " .. text
	end
	Presentation.emit(current.player, effect, position, current.arena.theme, text)
end

-- One request resolves once against this encounter's guardian. A miss spends the swing.
local function swingSword(current: Encounter, now: number)
	if current.health <= 0 or not current.guardian:IsDescendantOf(current.arena.model)
		or not Melee.ready(current.attackStart, now) then
		return
	end
	current.attackStart = now
	feedback:FireClient(current.player, "Attack", now)
	local origin = current.root.Position
	local target = current.facing.Position + Vector3.new(0, 2.7, 0)
	if not Melee.inArc(current.root.CFrame, target)
		or workspace:Raycast(origin, target - origin, castParams(current.character, current.guardian)) then
		return
	end
	local count, damage, critical = Melee.hit(current.confirmedHits)
	current.confirmedHits = count
	applyGuardianDamage(current, target, damage, if critical then "Crit" else "Hit", now)
end

local function startDodge(current: Encounter, requested: any, now: number)
	if current.dodge or now < current.dodgeReady or typeof(requested) ~= "Vector3" then
		return
	end
	local direction = planar(requested)
	local magnitude = direction.Magnitude
	if not (magnitude >= 0 and magnitude <= 1.05) or math.abs(requested.Y) > 0.01 or requested.Y ~= requested.Y then
		return
	end
	if magnitude < 0.05 then
		direction = planar(current.root.CFrame.LookVector)
		if direction.Magnitude < 0.05 then
			return
		end
	end
	local attackStart = current.attackStart
	if attackStart and now - attackStart < 0.30 then -- Preserve the original dodge lockout.
		return
	end
	if current.humanoid.FloorMaterial == Enum.Material.Air or not current.root:CanSetNetworkOwnership() then
		return
	end

	current.dodgeReady = now + Config.Player.DodgeCooldown
	current.invulnerableUntil = now + Config.Player.DodgeInvulnerabilityTime
	local previousOwner = current.root:GetNetworkOwner()
	current.dodge = {
		started = now, traveled = 0, direction = direction.Unit,
		cast = castParams(current.character, current.guardian), walkSpeed = current.humanoid.WalkSpeed,
		autoOwned = current.root:GetNetworkOwnershipAuto(),
		previousOwner = if previousOwner and previousOwner:IsA("Player") then previousOwner else nil,
	}
	current.root:SetNetworkOwner(nil)
	current.humanoid.WalkSpeed = 0
	feedback:FireClient(current.player, "Dodge", now)
end

local function stepDodge(current: Encounter, now: number)
	local dodge = current.dodge
	if not dodge then
		return
	end
	local alpha = math.clamp((now - dodge.started) / Timeline.DodgeDuration, 0, 1)
	local targetDistance = Config.Player.DodgeDistance * (1 - (1 - alpha) ^ 2)
	local advance = targetDistance - dodge.traveled
	if advance > 0 then
		local castOrigin = CFrame.new(current.root.Position)
		local result = workspace:Blockcast(castOrigin, Vector3.new(2.4, 2.6, 2.4), dodge.direction * advance, dodge.cast)
		local step = if result then math.max(0, result.Distance - 0.18) else advance
		local shift = dodge.direction * step
		if not inArena(current.arena, current.root.Position + shift) then
			current.invulnerableUntil = 0
			finishDodge(current)
			return
		end
		current.character:PivotTo(current.character:GetPivot() + shift)
		local velocity = current.root.AssemblyLinearVelocity
		current.root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
		dodge.traveled = targetDistance
		if result then
			finishDodge(current)
			return
		end
	end
	if alpha >= 1 then
		finishDodge(current)
	end
end

local function setPhase(current: Encounter, phase: "Awake" | "Approach" | "Windup" | "Recovery", now: number, duration: number)
	current.phase = phase
	current.phaseStart = now
	current.phaseEnd = now + duration
	local visibleWindow = phase == "Windup" or phase == "Recovery"
	current.player:SetAttribute("GuardianWindowStart", if visibleWindow then now else nil)
	current.player:SetAttribute("GuardianWindowEnd", if visibleWindow then now + duration else nil)
end

local random = Random.new()
local function updateWeakSpot(current: Encounter, now: number)
	local spots = current.arena.tuning.Spots
	if #spots == 0 or now < current.spotNext then return end
	local chest = current.guardian:FindFirstChild(current.arena.tuning.SpotPart)
	if not chest then return end
	local old = chest:GetAttribute("BowSpot")
	if old and Weapons.aiming(current.player,current.guardian) then return end
	local index = random:NextInteger(1,#spots)
	if spots[index] == old then index = index % #spots + 1 end
	chest:SetAttribute("BowFullBonus",Config.Bow.FullBonus)
	chest:SetAttribute("BowRange",Config.Bow.Range)
	chest:SetAttribute("BowRadius",Config.Bow.SpotRadius)
	chest:SetAttribute("BowSpot",spots[index])
	chest:AddTag("DigBowAnchor")
	current.spotNext = now + Config.Bow.SpotSeconds
end

local function hitsWeakSpot(current: Encounter, position: Vector3): boolean
	if #current.arena.tuning.Spots == 0 then return false end
	local chest = current.guardian:FindFirstChild(current.arena.tuning.SpotPart)
	if not chest or not chest:IsA("BasePart") then return false end
	local center = chest:GetAttribute("BowSpot")
	return typeof(center) == "Vector3"
		and (chest.CFrame:PointToObjectSpace(position) - center).Magnitude <= Config.Bow.SpotRadius
end

local function stepGuardian(current: Encounter, now: number, delta: number)
	local arena = current.arena
	local floor = arena.floor
	local tuning = arena.tuning
	local position = current.facing.Position
	local target = current.root.Position
	local offset = planar(target - position)
	local distance = offset.Magnitude
	local pose = "Idle"
	local progress = math.clamp((now - current.phaseStart) / math.max(current.phaseEnd - current.phaseStart, 0.01), 0, 1)

	if current.phase == "Awake" then
		pose = "Awakening"
		if now >= current.phaseEnd then
			setPhase(current, "Approach", now, tuning.AttackInterval)
			current.player:SetAttribute("GuardianIntent", "Approaching")
		end
	elseif current.phase == "Approach" then
		if distance > 0.05 then
			local step = math.clamp(distance - 5.8, 0, tuning.WalkSpeed * math.min(delta, 0.1))
			local moved = position + offset.Unit * step
			local x = math.clamp(moved.X, floor.Position.X - floor.Size.X / 2 + arena.inset, floor.Position.X + floor.Size.X / 2 - arena.inset)
			local z = math.clamp(moved.Z, floor.Position.Z - floor.Size.Z / 2 + arena.inset, floor.Position.Z + floor.Size.Z / 2 - arena.inset)
			local ground = Vector3.new(x, arena.groundY, z)
			local facing = CFrame.lookAt(ground, ground + offset.Unit)
			local turn = current.facing.Rotation:Lerp(facing.Rotation, math.min(delta * 12, 1))
			current.facing = CFrame.new(ground) * turn
			current.footsteps += (ground - position).Magnitude * 1.6
		end
		local move = tuning.Moves[current.strikeCount % #tuning.Moves + 1]
		local isArea = move == "Area"
		local reach = if isArea then tuning.AreaStrike.Radius else tuning.CloseStrike.Reach
		if now >= current.phaseEnd and distance <= (if isArea then reach - 2 else reach - 0.8) then
			current.strike = if isArea then "Area" else "Close"
			current.strikeCount += 1
			if distance > 0.05 then
				local center = current.facing.Position
				current.facing = CFrame.lookAt(center, center + planar(target - center).Unit)
			end
			local windup = if isArea then tuning.AreaStrike.Windup else tuning.CloseStrike.Windup
			local safeRadius = if isArea then tuning.AreaStrike.SafeRadius else 0
			current.warning = GuardianVisual.warning(arena.model, current.facing, current.strike, reach, tuning.CloseStrike.Width, safeRadius)
			setPhase(current, "Windup", now, windup)
			if tuning.ImmediateClosePose and not isArea then
				pose = "StrikeWindup"
				progress = 0
			end
			current.player:SetAttribute("GuardianIntent", if safeRadius > 0 then "Frost ring" elseif isArea then "Area slam" else "Sweeping strike")
			Presentation.emit(current.player, "Warning", current.facing.Position, arena.theme)
		end
	elseif current.phase == "Windup" then
		local isArea = current.strike == "Area"
		pose = if isArea then "AreaWindup" else "StrikeWindup"
		local warning = current.warning
		if warning then
			warning.Transparency = 0.7 - progress * 0.37
		end
		if now >= current.phaseEnd then
			local localTarget = current.facing:PointToObjectSpace(target)
			local hit = if isArea then distance <= tuning.AreaStrike.Radius and distance >= tuning.AreaStrike.SafeRadius
				else localTarget.Z <= 0 and localTarget.Z >= -tuning.CloseStrike.Reach
					and math.abs(localTarget.X) <= tuning.CloseStrike.Width / 2
			if hit and math.abs(localTarget.Y) <= 8 and now >= current.invulnerableUntil then
				current.humanoid:TakeDamage(if isArea then tuning.AreaStrike.Damage else tuning.CloseStrike.Damage)
				Presentation.emit(current.player, "Hurt", target, arena.theme, nil, true)
			end
			local impact = if warning then warning.Position else position
			Presentation.emit(current.player, if isArea then "AreaImpact" else "CloseImpact", impact, arena.theme)
			if warning then
				warning:Destroy()
				current.warning = nil
			end
			local recovery = if isArea then tuning.AreaStrike.Recovery else tuning.CloseStrike.Recovery
			setPhase(current, "Recovery", now, recovery)
			if tuning.ImmediateClosePose and not isArea then
				pose = "StrikeRecovery"
				progress = 0
			end
			current.player:SetAttribute("GuardianIntent", "Core exposed")
			Presentation.emit(current.player, "Core", position + Vector3.yAxis * 3.7, arena.theme)
		end
	else
		pose = if current.strike == "Area" then "AreaRecovery" else "StrikeRecovery"
		if now >= current.phaseEnd then
			setPhase(current, "Approach", now, tuning.AttackInterval)
			current.player:SetAttribute("GuardianIntent", "Approaching")
		end
	end

	local walkTarget = if current.phase == "Approach" and distance > 6 then 1 else 0
	current.walkBlend += (walkTarget - current.walkBlend) * math.min(delta * 10, 1)
	local stride = math.sin(current.footsteps) * current.walkBlend
	if #tuning.Spots > 0 then
		current.guardian:SetAttribute("BowRoot", current.facing.Position)
	end
	current.pose(current.facing, pose, progress, stride, now < current.flashUntil)
end

local ArenaEncounter = {}

local function resolveArrowImpact(current: Encounter, position: Vector3, damage: number, releaseDistance: number)
	local bow = Config.Bow
	local weak = hitsWeakSpot(current, position)
	local fraction = math.clamp((releaseDistance - bow.BonusStart) / (bow.FullBonus - bow.BonusStart), 0, 1)
	local multiplier = if weak then 1 + fraction * (bow.SpotMultiplier - 1) else 1
	applyGuardianDamage(current, position, damage * multiplier, if weak then "Weak" else "Hit", workspace:GetServerTimeNow())
end

function ArenaEncounter.start(onOutcome: (Player, string) -> ())
	if started then
		return
	end
	started = true
	Weapons.start()
	reportOutcome = onOutcome
	for _, arena in arenas do
		arena.model:SetAttribute("Engaged", false)
	end

	action.OnServerEvent:Connect(function(player, request, payload, aim)
		if request == "Reload" then
			Weapons.reload(player, payload)
			return
		end
		local current = encounter
		if not current or current.player ~= player or current.character ~= player.Character
			or current.humanoid.Health <= 0 or not inArena(current.arena, current.root.Position) then
			return
		end
		local now = workspace:GetServerTimeNow()
		-- A press and release may arrive in one frame. Only releases spend cooldown.
		if request == "Draw" or request == "Release" then
			if Weapons.equipped(player, payload) ~= "Bow" then return end
			if current.dodge or current.health <= 0 or not current.guardian:IsDescendantOf(current.arena.model) then
				Weapons.cancelDraw(player)
			elseif request == "Draw" then
				Weapons.draw(player, now)
			else
				Weapons.fire(player, "Bow", current.guardian, current.root.Position + Vector3.yAxis, aim, now, current.facing.Position)
			end
			return
		end
		if now - current.lastRequest < 0.045 then
			return
		end
		current.lastRequest = now
		if request == "Attack" and not current.dodge and current.health > 0
			and current.guardian:IsDescendantOf(current.arena.model) then
			local kind = Weapons.equipped(player, payload)
			if kind == "Sword" then
				swingSword(current, now)
			elseif kind == "Gun" then
				local position = Weapons.fire(player, kind, current.guardian, current.root.Position + Vector3.yAxis, aim, now)
				if position then applyGuardianDamage(current, position, Config.Gun.Damage, "Hit", now) end
			end
		elseif request == "Dodge" then
			startDodge(current, payload, now)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local current = encounter
		if current and current.player == player then
			finish(current, "Left")
		end
	end)

	RunService.Heartbeat:Connect(function(delta)
		local now = workspace:GetServerTimeNow()
		local current = encounter
		if current then
			if current.character ~= current.player.Character or current.humanoid.Health <= 0 then
				finish(current, "Lost")
			elseif not current.root:IsDescendantOf(workspace) or not inArena(current.arena, current.root.Position) then
				finish(current, "Left")
			else
				stepDodge(current, now)
				Weapons.step(current.guardian, now, function(position, damage, releaseDistance)
					resolveArrowImpact(current, position, damage, releaseDistance)
				end)
				updateWeakSpot(current, now)
				if current.health <= 0 then
					Presentation.emit(current.player, "Victory", current.facing.Position + Vector3.yAxis * 2, current.arena.theme)
					finish(current, "Won")
				else
					stepGuardian(current, now, delta)
				end
			end
		end

	end)
end

function ArenaEncounter.tryBegin(player: Player, character: Model, arenaId: string): boolean
	local arena = arenas[arenaId]
	if not arena or not started or encounter or player.Parent ~= Players or character ~= player.Character then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart")
		or not root:IsDescendantOf(workspace) or not inArena(arena, root.Position) then
		return false
	end
	enter(arena, player, character, humanoid, root, workspace:GetServerTimeNow())
	return true
end

return ArenaEncounter
