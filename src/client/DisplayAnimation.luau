--!strict

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Settings = require(script.Parent.PresentationSettings)

local Display = {}
local started = false

type Detail = { part: BasePart, offset: CFrame, transparent: number }
type Figure = { base: CFrame, startedAt: number, seed: number, reveal: boolean, moving: boolean, details: { [string]: Detail } }
local figures: { [Model]: Figure } = {}
local names = {
	LeftSleeve = true, RightSleeve = true, LeftHand = true, RightHand = true,
	Book = true, BookClasp = true, Handbell = true, BellRim = true, Braid = true, RibbonLeft = true, RibbonRight = true,
	LeftEye = true, RightEye = true, LeftEyeShine = true, RightEyeShine = true,
}

local function track(item: Instance)
	if not item:IsA("Model") or figures[item] or not item:IsDescendantOf(workspace) then
		return
	end
	local base = item:GetPivot()
	local details: { [string]: Detail } = {}
	for _, child in item:GetChildren() do
		if child:IsA("BasePart") and (names :: { [string]: boolean })[child.Name] then
			details[child.Name] = { part = child, offset = base:ToObjectSpace(child.CFrame), transparent = child.LocalTransparencyModifier }
		end
	end
	local seed = 0
	for i = 1, #item.Name do
		seed += string.byte(item.Name, i) * i * 0.009
	end
	figures[item] = {
		base = base, startedAt = os.clock(), seed = seed,
		reveal = item:GetAttribute("FigurePose") == "Reveal", moving = false, details = details,
	}
end

local function reset(model: Model, figure: Figure)
	model:PivotTo(figure.base)
	for _, detail in figure.details do
		if detail.part.Parent then
			detail.part.CFrame = figure.base * detail.offset
			detail.part.LocalTransparencyModifier = detail.transparent
		end
	end
	figure.moving = false
end

local function adjust(figure: Figure, key: string, pivot: CFrame, angle: CFrame, height: number)
	local detail = figure.details[key]
	if detail and detail.part.Parent then
		local joint = detail.offset * CFrame.new(0, height, 0)
		detail.part.CFrame = pivot * joint * angle * CFrame.new(0, -height, 0)
	end
end

function Display.start()
	if started then
		return
	end
	started = true
	for _, result in CollectionService:GetTagged("ExpeditionFigure") do
		track(result)
	end
	CollectionService:GetInstanceAddedSignal("ExpeditionFigure"):Connect(function(item)
		-- Model children can arrive just after the tagged root.
		task.defer(track, item)
	end)
	CollectionService:GetInstanceRemovedSignal("ExpeditionFigure"):Connect(function(item)
		if item:IsA("Model") then
			figures[item] = nil
		end
	end)
	RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local now = os.clock()
		for model, figure in figures do
			if not model:IsDescendantOf(workspace) then
				figures[model] = nil
			elseif (figure.base.Position - camera.CFrame.Position).Magnitude <= 58 and not Settings.ReducedEffects then
				local age = now - figure.startedAt
				local t = age + figure.seed
				local sway, breath = math.sin(t * 2.1), math.sin(t * 3.0)
				local appear = if figure.reveal then (1 - math.clamp(age / 0.74, 0, 1)) ^ 3 else 0
				local pivot = figure.base * CFrame.new(0, 0.065 + 0.06 * breath - 1.12 * appear, 0)
					* CFrame.Angles(0.045 * sway, -math.pi * 0.65 * appear + 0.09 * sway, 0.036 * breath)
				model:PivotTo(pivot)
				local flourish = (0.5 + 0.5 * math.sin(t * 1.36)) ^ 7
				local left = CFrame.Angles(-0.2 * flourish, 0, -0.30 * flourish)
				local right = CFrame.Angles(0.17 * sway - 0.54 * flourish, 0, 0.17 * flourish)
				adjust(figure, "LeftSleeve", pivot, left, 0.31)
				adjust(figure, "LeftHand", pivot, left, 0.53)
				adjust(figure, "Book", pivot, left, 0.55)
				adjust(figure, "BookClasp", pivot, left, 0.54)
				adjust(figure, "RightSleeve", pivot, right, 0.30)
				adjust(figure, "RightHand", pivot, right, 0.52)
				adjust(figure, "Handbell", pivot, right, 0.59)
				adjust(figure, "BellRim", pivot, right, 0.75)
				adjust(figure, "Braid", pivot, CFrame.Angles(0.11 * sway, 0, 0.13 * breath), 0.38)
				adjust(figure, "RibbonLeft", pivot, CFrame.Angles(0, 0, 0.17 * breath), 0)
				adjust(figure, "RibbonRight", pivot, CFrame.Angles(0, 0, -0.17 * breath), 0)
				local blink = t % 4.7 < 0.12
				for _, key in { "LeftEye", "RightEye", "LeftEyeShine", "RightEyeShine" } do
					local detail = figure.details[key]
					if detail and detail.part.Parent then
						detail.part.LocalTransparencyModifier = if blink then 1 else detail.transparent
					end
				end
				figure.moving = true
			elseif figure.moving then
				reset(model, figure)
			end
		end
	end)
end

return Display
