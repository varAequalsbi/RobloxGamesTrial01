--!strict

local GuardianVisual = {}

local STONE = Color3.fromRGB(87, 81, 112)
local ARMOR = Color3.fromRGB(131, 115, 161)
local CORE = Color3.fromRGB(255, 190, 92)

local function piece(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = material ~= Enum.Material.Neon
	part.Parent = parent
	return part
end

function GuardianVisual.create(parent: Instance, facing: CFrame, frost: boolean)
	local model = Instance.new("Model")
	model.Name = if frost then "FrostGuardian" else "StoneGuardian"
	local stone = if frost then Color3.fromRGB(70, 122, 165) else STONE
	local armor = if frost then Color3.fromRGB(139, 195, 227) else ARMOR
	local coreColor = if frost then Color3.fromRGB(131, 253, 255) else CORE
	local chest = piece(model, "Chest", Vector3.new(4.2, 3.2, 2.5), armor, Enum.Material.Slate)
	local head = piece(model, "Head", Vector3.new(2.5, 1.8, 2.1), stone, Enum.Material.Slate)
	local core = piece(model, "Core", Vector3.new(1.35, 1.35, 0.25), coreColor, Enum.Material.Neon)
	local rightArm = piece(model, "RightArm", Vector3.new(1.35, 3.45, 1.7), stone, Enum.Material.Slate)
	local leftArm = piece(model, "LeftArm", rightArm.Size, stone, Enum.Material.Slate)
	local rightLeg = piece(model, "RightLeg", Vector3.new(1.55, 2.7, 1.8), stone, Enum.Material.Slate)
	local leftLeg = piece(model, "LeftLeg", rightLeg.Size, stone, Enum.Material.Slate)
	local brow = piece(model, "Brow", Vector3.new(2.65, 0.43, 2.23), armor, Enum.Material.Slate)
	local rightEye = piece(model, "RightEye", Vector3.new(0.53, 0.13, 0.13), coreColor, Enum.Material.Neon)
	local leftEye = piece(model, "LeftEye", rightEye.Size, coreColor, Enum.Material.Neon)
	local crest = piece(model, "Crest", if frost then Vector3.new(0.68, 1.64, 0.64) else Vector3.new(1.1, 1.07, 0.55),
		coreColor, Enum.Material.Neon)
	local coreFrame = piece(model, "CoreFrame", Vector3.new(1.85, 1.85, 0.25), stone, Enum.Material.Slate)
	local rightCuff = piece(model, "RightCuff", Vector3.new(1.62, 0.56, 1.93), armor, Enum.Material.Slate)
	local leftCuff = piece(model, "LeftCuff", rightCuff.Size, armor, Enum.Material.Slate)
	local rightShoulder = piece(model, "RightShoulder", Vector3.new(1.65, 1.1, 1.95), armor, Enum.Material.Slate)
	local leftShoulder = piece(model, "LeftShoulder", rightShoulder.Size, armor, Enum.Material.Slate)
	local rightFoot = piece(model, "RightFoot", Vector3.new(1.7, 0.48, 2.33), armor, Enum.Material.Slate)
	local leftFoot = piece(model, "LeftFoot", rightFoot.Size, armor, Enum.Material.Slate)
	local light = Instance.new("PointLight")
	light.Color = coreColor
	light.Range = 9
	light.Brightness = 0.4
	light.Parent = core

	local function pose(pivot: CFrame, mode: string, progress: number, stride: number, damaged: boolean)
		local armLift = 0
		local bodyPitch = 0
		local height = 0
		if mode == "Awakening" then
			local rise = 1 - (1 - progress) ^ 3
			height = -1.6 * (1 - rise)
			armLift = -0.6 * (1 - rise)
			bodyPitch = 0.26 * (1 - rise)
		elseif mode == "StrikeWindup" then
			armLift = -1.95 * math.sin(progress * math.pi / 2)
			bodyPitch = -0.22 * progress
		elseif mode == "AreaWindup" then
			armLift = -2.55 * math.sin(progress * math.pi / 2)
			bodyPitch = -0.13 * progress
		elseif mode == "StrikeRecovery" or mode == "AreaRecovery" then
			local strike = math.clamp(progress / 0.22, 0, 1)
			local swing = 1 - (1 - strike) ^ 3
			local release = math.clamp((progress - 0.22) / 0.78, 0, 1)
			local startAngle = if mode == "AreaRecovery" then -2.55 else -1.95
			armLift = (startAngle + (0.7 - startAngle) * swing) * (1 - release)
			bodyPitch = 0.30 * (swing - release)
			height = -0.29 * (swing - release)
		else
			height = math.abs(stride) * 0.10
			bodyPitch = -0.07 * math.abs(stride)
		end

		local body = pivot * CFrame.new(0, height, 0) * CFrame.Angles(bodyPitch, 0, 0)
		chest.CFrame = body * CFrame.new(0, 3.8, 0)
		head.CFrame = body * CFrame.new(0, 6.15, -0.1)
		core.CFrame = body * CFrame.new(0, 4.0, -1.3)
		core.Color = if damaged then Color3.fromRGB(255, 246, 211) else coreColor
		chest.Color = if damaged then Color3.fromRGB(237, 168, 180) else armor
		local exposed = mode == "StrikeRecovery" or mode == "AreaRecovery"
		coreFrame.CFrame = body * CFrame.new(0, 4, -1.23) * CFrame.Angles(0, 0, math.pi * 0.25)
		core.Size = Vector3.new(1.11, 1.11, 0.29) * (if exposed then 1.1 else 0.92)
		core.CFrame *= CFrame.Angles(0, 0, math.pi * 0.25)
		light.Brightness = if damaged then 1.25 elseif exposed then 0.72 else 0.34
		brow.CFrame = head.CFrame * CFrame.new(0, 0.46, -0.06)
		rightEye.CFrame = head.CFrame * CFrame.new(0.58, 0.07, -1.10) * CFrame.Angles(0, 0, if exposed then 0 else 0.14)
		leftEye.CFrame = head.CFrame * CFrame.new(-0.58, 0.07, -1.10) * CFrame.Angles(0, 0, if exposed then 0 else -0.14)
		crest.CFrame = head.CFrame * CFrame.new(0, if frost then 0.97 else 0.78, -0.16) * CFrame.Angles(0.17, 0, if frost then 0.26 else math.pi / 4)
		rightArm.CFrame = body * CFrame.new(2.74, 4.7, 0)
			* CFrame.Angles(armLift - stride * 0.28, 0, -0.08) * CFrame.new(0, -1.05, 0)
		local leftLift = if mode == "StrikeWindup" or mode == "StrikeRecovery" then armLift * 0.23 else armLift
		leftArm.CFrame = body * CFrame.new(-2.74, 4.7, 0)
			* CFrame.Angles(leftLift + stride * 0.28, 0, 0.08) * CFrame.new(0, -1.05, 0)
		rightCuff.CFrame = rightArm.CFrame * CFrame.new(0, -1.23, 0)
		leftCuff.CFrame = leftArm.CFrame * CFrame.new(0, -1.23, 0)
		rightShoulder.CFrame = rightArm.CFrame * CFrame.new(0.04, 1.09, 0)
		leftShoulder.CFrame = leftArm.CFrame * CFrame.new(-0.04, 1.09, 0)
		rightLeg.CFrame = pivot * CFrame.new(1.12, 1.35 + math.max(stride, 0) * 0.22, -stride * 0.48)
		leftLeg.CFrame = pivot * CFrame.new(-1.12, 1.35 + math.max(-stride, 0) * 0.22, stride * 0.48)
		rightFoot.CFrame = rightLeg.CFrame * CFrame.new(0, -1.1, -0.22)
		leftFoot.CFrame = leftLeg.CFrame * CFrame.new(0, -1.1, -0.22)
	end

	pose(facing, "Awakening", 0, 0, false)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then part.CanQuery = true end
	end
	model.Parent = parent
	return model, pose
end

function GuardianVisual.warning(parent: Instance, facing: CFrame, attack: string, reach: number, width: number, safeRadius: number): Part
	local area = attack == "Area"
	local color = if area then Color3.fromRGB(255, 96, 120) else Color3.fromRGB(255, 174, 75)
	local warning = piece(parent, "GuardianWarning", Vector3.one, color, Enum.Material.Neon)
	warning.Transparency = 0.68
	if area then
		warning.Shape = Enum.PartType.Cylinder
		warning.Size = Vector3.new(0.09, reach * 2, reach * 2)
		warning.CFrame = facing * CFrame.new(0, 0.13, 0) * CFrame.Angles(0, 0, math.pi / 2)
		if safeRadius > 0 then
			local safe = piece(warning, "SafeCenter", Vector3.new(0.08, safeRadius * 2, safeRadius * 2), Color3.fromRGB(110, 228, 254), Enum.Material.Neon)
			safe.Shape = Enum.PartType.Cylinder
			safe.CFrame = warning.CFrame + Vector3.yAxis * 0.1
		end
	else
		warning.Size = Vector3.new(width, 0.09, reach)
		warning.CFrame = facing * CFrame.new(0, 0.13, -reach / 2)
	end
	return warning
end

return GuardianVisual
