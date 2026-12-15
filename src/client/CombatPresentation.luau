--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(script.Parent.ExpeditionEffects)
local Settings = require(script.Parent.PresentationSettings)
local Timeline = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatTimeline") :: ModuleScript)

local Presentation = {}
local neutral = CFrame.identity
local windupArm = CFrame.Angles(-0.85, 0.18, 0.92)
local contactArm = CFrame.Angles(-1.52, -0.65, -0.53)
local followArm = CFrame.Angles(-0.47, -0.55, -0.77)

local function smooth(value: number): number
	local a = math.clamp(value, 0, 1)
	return a * a * (3 - 2 * a)
end

local function swing(elapsed: number): (CFrame, CFrame, CFrame, boolean)
	local windup, active = Timeline.AttackWindup, Timeline.AttackActiveTime
	if elapsed < windup then
		local a = smooth(elapsed / windup)
		return neutral:Lerp(windupArm, a), CFrame.Angles(-0.62 * a, 0, 0), CFrame.Angles(0.06 * a, 0.42 * a, -0.08 * a), false
	elseif elapsed < windup + active then
		local t = math.clamp((elapsed - windup) / active, 0, 1)
		local a = 1 - (1 - t) ^ 2
		return windupArm:Lerp(contactArm, a), CFrame.Angles(-0.62 + 0.53 * a, 0, 0),
			CFrame.Angles(0.06 + 0.16 * a, 0.42 - 0.86 * a, -0.08 + 0.12 * a), true
	else
		local a = smooth((elapsed - windup - active) / Timeline.AttackRecovery)
		local arm = if a < 0.33 then contactArm:Lerp(followArm, a / 0.33) else followArm:Lerp(neutral, (a - 0.33) / 0.67)
		return arm, CFrame.Angles(-0.09 * (1 - a), 0, 0), CFrame.Angles(0.22 * (1 - a), -0.44 * (1 - a), 0.04 * (1 - a)), false
	end
end

local function makeTrail(blade: BasePart): Trail
	local heel = Instance.new("Attachment")
	heel.Position = Vector3.new(0, -blade.Size.Y * 0.47, 0)
	heel.Parent = blade
	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(0, blade.Size.Y * 0.54, 0)
	tip.Parent = blade
	local trail = Instance.new("Trail")
	trail.Attachment0 = heel
	trail.Attachment1 = tip
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(239, 255, 239)),
		ColorSequenceKeypoint.new(0.42, Color3.fromRGB(119, 246, 209)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(111, 154, 255)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10),
		NumberSequenceKeypoint.new(0.55, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new(1, 0.36)
	trail.LightEmission = 0.85
	trail.LightInfluence = 0
	trail.Lifetime = 0.16
	trail.MinLength = 0.04
	trail.Enabled = false
	trail.Parent = blade
	return trail
end

local aliases = {
	RightShoulder = "Arm", ["Right Shoulder"] = "Arm", RightElbow = "Elbow",
	LeftShoulder = "CounterArm", ["Left Shoulder"] = "CounterArm", Waist = "Waist", RootJoint = "Root", Root = "Root",
}

function Presentation.start(player: Player)
	local attackTime: number? = nil
	local dodgeTime: number? = nil
	local hurtTime: number? = nil
	local cheerTime: number? = nil
	local dodgeSide = 1
	local swingPlayed = false
	local posed: { [Motor6D]: CFrame } = {}
	local cachedTrail: Trail? = nil
	local seenCharacter: Model? = nil
	local joints: { [string]: Motor6D } = {}
	local nextJointSearch = 0
	local stance = 0
	local brushBlend = 0
	local trainBlend = 0
	local lastTraining = ""
	local trainingHitAt = 0
	player:GetAttributeChangedSignal("TrainingFeedback"):Connect(function()
		if player:GetAttribute("TrainingFeedback") == "+1 Power" then
			trainingHitAt = workspace:GetServerTimeNow()
		end
	end)

	local function restorePose()
		for motor, original in posed do
			if motor.Parent then
				motor.Transform = original
			end
		end
		table.clear(posed)
	end

	local function apply(key: string, overlay: CFrame)
		local motor = joints[key]
		if motor and motor.Parent then
			posed[motor] = motor.Transform
			motor.Transform *= overlay
		end
	end

	local function setTrail(character: Model?, enabled: boolean)
		enabled = enabled and not Settings.ReducedEffects
		if cachedTrail and cachedTrail.Parent then
			cachedTrail.Enabled = enabled
		elseif enabled and character then
			local sword = character:FindFirstChild("Sword")
			local blade = if sword then sword:FindFirstChild("Blade") else nil
			if blade and blade:IsA("BasePart") then
				local trail = makeTrail(blade)
				trail.Enabled = true
				cachedTrail = trail
			end
		end
	end

	local function clear(keepCelebration: boolean?)
		attackTime, dodgeTime, hurtTime = nil, nil, nil
		if not keepCelebration then cheerTime = nil end
		swingPlayed = false
		stance, brushBlend, trainBlend = 0, 0, 0
		lastTraining = ""
		restorePose()
		setTrail(seenCharacter, false)
	end

	RunService.PreAnimation:Connect(restorePose)
	RunService.PreSimulation:Connect(function(dt)
		local character = player.Character
		if seenCharacter ~= character then
			clear()
			seenCharacter = character
			cachedTrail = nil
			table.clear(joints)
			nextJointSearch = 0
		end
		if not character then
			return
		end

		local now = workspace:GetServerTimeNow()
		if not joints.Arm and now >= nextJointSearch then
			nextJointSearch = now + 0.4
			for _, joint in character:GetDescendants() do
				if joint:IsA("Motor6D") then
					local name = (aliases :: { [string]: string })[joint.Name]
					if name then
						joints[name] = joint
					end
				end
			end
		end
		local inCombat = player:GetAttribute("CombatState") == "Active"
		local brushing = player:GetAttribute("ExpeditionStage") == "Brushing"
		local training = player:GetAttribute("TrainingMode")
		if type(training) == "string" then
			lastTraining = training
		end
		local a = 1 - math.exp(-math.min(dt, 0.07) * 17)
		stance += ((if inCombat then 1 else 0) - stance) * a
		brushBlend += ((if brushing then 1 else 0) - brushBlend) * a
		local digEnd = player:GetAttribute("DigEndsAt")
		if brushing and player:GetAttribute("BrushLevel") == 1 and type(digEnd) == "number" then
			brushBlend = math.min(brushBlend, math.clamp((digEnd - now) / 0.12, 0, 1))
		end
		trainBlend += ((if type(training) == "string" then 1 else 0) - trainBlend) * a

		local arm = CFrame.Angles(-0.25 * stance, 0.08 * stance, 0.23 * stance)
		local elbow = CFrame.Angles(-0.28 * stance, 0, 0)
		local waist = neutral
		local left = CFrame.Angles(-0.12 * stance, 0, -0.17 * stance)
		local root = neutral
		local trailOn = false
		local attacked, dodged, hurt = attackTime, dodgeTime, hurtTime
		local cheering = cheerTime
		if dodged then
			local p = math.clamp((now - dodged) / Timeline.DodgeDuration, 0, 1)
			local roll = math.sin(p * math.pi)
			root = CFrame.new(0, -0.48 * roll, 0) * CFrame.Angles(-0.38 * roll, 0, dodgeSide * 0.42 * roll)
			arm *= CFrame.Angles(-0.78 * roll, 0, -0.33 * roll)
			elbow *= CFrame.Angles(-0.62 * roll, 0, 0)
			left *= CFrame.Angles(-0.85 * roll, 0, 0.22 * roll)
			if p == 1 then
				dodgeTime = nil
			end
		elseif attacked then
			local p = now - attacked
			if p < Timeline.AttackTotal then
				local actionArm, actionElbow, actionWaist, active = swing(p)
				arm *= actionArm
				elbow *= actionElbow
				waist *= actionWaist
				left *= CFrame.Angles(-0.19 * math.sin(math.pi * math.max(0, p) / Timeline.AttackTotal), 0, -0.17)
				trailOn = active
				if active and not swingPlayed then
					swingPlayed = true
					local anchor = character:FindFirstChild("HumanoidRootPart")
					if anchor and anchor:IsA("BasePart") then
						Effects.play("Slash", anchor.Position, if player:GetAttribute("GuardianTheme") == "Upper" then "Upper" else "Moss", true)
					end
				end
			else
				attackTime = nil
			end
		elseif brushBlend > 0.005 then
			local sweep = math.sin(now * 16)
			local brush = math.cos(now * 16)
			arm *= CFrame.Angles((-0.72 + brush * 0.24) * brushBlend, sweep * 0.31 * brushBlend, 0.29 * brushBlend)
			elbow *= CFrame.Angles((-0.62 + sweep * 0.21) * brushBlend, 0, 0)
			waist *= CFrame.Angles(0.32 * brushBlend, sweep * 0.15 * brushBlend, 0.08 * brushBlend)
			left *= CFrame.Angles(-0.22 * brushBlend, 0, -0.32 * brushBlend)
			root *= CFrame.new(0, -0.14 * brushBlend, 0)
		elseif cheering then
			local p = math.clamp((now - cheering) / 0.56, 0, 1)
			local rise = math.sin(p * math.pi)
			arm *= CFrame.Angles(-1.2 * rise, 0.12 * rise, 0.28 * rise)
			elbow *= CFrame.Angles(-0.85 * rise, 0, 0)
			left *= CFrame.Angles(-0.62 * rise, 0, -0.28 * rise)
			waist *= CFrame.Angles(-0.14 * rise, 0.15 * rise, 0)
			if p == 1 then cheerTime = nil end
		elseif trainBlend > 0.005 then
			local pulse = math.sin(now * 5)
			local hit = math.sin(math.pi * math.clamp((now - trainingHitAt) / 0.36, 0, 1))
			if lastTraining == "Active" then
				arm *= CFrame.Angles((-0.8 - 0.20 * pulse - 0.6 * hit) * trainBlend, 0, 0.26 * trainBlend)
				elbow *= CFrame.Angles((-0.9 + 0.71 * hit) * trainBlend, 0, 0)
				left *= CFrame.Angles(-0.69 * trainBlend, 0, -0.25 * trainBlend)
				waist *= CFrame.Angles(0.12 * pulse * trainBlend, 0.31 * hit * trainBlend, 0)
			else
				arm *= CFrame.Angles(-0.28 * trainBlend, 0, -0.29 * trainBlend)
				left *= CFrame.Angles(-0.28 * trainBlend, 0, 0.29 * trainBlend)
				waist *= CFrame.Angles((0.07 + pulse * 0.03) * trainBlend, 0, 0)
			end
		end
		if hurt then
			local elapsed = now - hurt
			local recoil = math.sin(math.pi * math.clamp(elapsed / 0.28, 0, 1))
			waist *= CFrame.Angles(0.24 * recoil, -0.13 * recoil, 0.13 * recoil)
			if elapsed >= 0.28 then
				hurtTime = nil
			end
		end
		if stance > 0.005 or brushBlend > 0.005 or trainBlend > 0.005 or attacked or dodged or hurt or cheering then
			apply("Arm", arm)
			apply("CounterArm", left)
			apply("Elbow", elbow)
			apply("Waist", waist)
			apply("Root", root)
		end
		setTrail(character, trailOn)
	end)

	return {
		clear = clear,
		predictAttack = function(): boolean
			if dodgeTime then return false end
			attackTime = workspace:GetServerTimeNow()
			swingPlayed = false
			return true
		end,
		confirmDodge = function(serverTime: number, side: number)
			attackTime = nil
			dodgeTime = serverTime
			dodgeSide = side
		end,
		hurt = function()
			hurtTime = workspace:GetServerTimeNow()
		end,
		cheer = function()
			cheerTime = workspace:GetServerTimeNow()
		end,
	}
end

return Presentation
