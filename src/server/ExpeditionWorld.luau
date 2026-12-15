--!strict

local Players = game:GetService("Players")

local ExpeditionWorld = {}
local findings = assert(script.Parent:FindFirstChild("ExpeditionFinds"), "Missing server collectible templates")

function ExpeditionWorld.nearby(player: Player, part: BasePart, maxDistance: number): Model?
	local character = player.Character
	if player.Parent ~= Players or not character or not character:IsDescendantOf(workspace)
		or not part:IsDescendantOf(workspace) then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0
		or not ((root.Position - part.Position).Magnitude <= maxDistance) then
		return nil
	end
	return character
end

function ExpeditionWorld.prompt(part: BasePart, name: string, objectText: string, actionText: string, distance: number, hold: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = distance
	prompt.HoldDuration = hold
	prompt.ClickablePrompt = true
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

function ExpeditionWorld.label(part: BasePart, text: string, height: number): TextLabel
	local sign = Instance.new("BillboardGui")
	sign.Name = "PrototypeLabel"
	sign.Size = UDim2.fromOffset(196, 36)
	sign.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	sign.MaxDistance = 48
	sign.AlwaysOnTop = true
	sign.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(27, 26, 40)
	label.BackgroundTransparency = 0.18
	label.TextColor3 = Color3.fromRGB(236, 251, 247)
	label.TextSize = 16
	label.Font = Enum.Font.GothamMedium
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = text
	label.Parent = sign
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 8)
	round.Parent = label
	return label
end

function ExpeditionWorld.showFind(id: string, base: BasePart, parent: Instance, pose: "Reveal" | "Display"): Model
	local source = findings:FindFirstChild(id)
	assert(source and source:IsA("Model"), "Missing find asset: " .. id)
	local model = source:Clone()
	local bounds, size = model:GetBoundingBox()
	local relativePivot = bounds:ToObjectSpace(model:GetPivot())
	model:PivotTo(base.CFrame * CFrame.new(0, base.Size.Y / 2 + size.Y / 2, 0)
		* CFrame.Angles(0, if pose == "Reveal" then math.pi else 0, 0) * relativePivot)
	model:SetAttribute("FigurePose", pose)
	model:AddTag("ExpeditionFigure")
	model.Parent = parent
	return model
end

function ExpeditionWorld.createFindTool(id: string, title: string): Tool
	local source = findings:FindFirstChild(id)
	assert(source and source:IsA("Model"), "Missing find asset: " .. id)
	local tool = Instance.new("Tool")
	tool.Name = title
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ManualActivationOnly = true
	tool:SetAttribute("FindId", id)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.25, 0.25, 0.25)
	handle.Transparency = 1
	handle.Massless = true
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Parent = tool

	local model = source:Clone()
	model:ScaleTo(model:GetScale() * 1.55 / model:GetExtentsSize().Y)
	local bounds, size = model:GetBoundingBox()
	model:PivotTo(handle.CFrame * CFrame.new(0, size.Y / 2, -0.3) * bounds:ToObjectSpace(model:GetPivot()))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
		end
	end
	model.Parent = tool
	return tool
end

return ExpeditionWorld
