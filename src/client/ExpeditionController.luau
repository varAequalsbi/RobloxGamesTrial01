--!strict

local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Status = require(script.Parent.MechanicsStatus)
local Skin = require(script.Parent.HudSkin)
local TouchActions = require(script.Parent.TouchActions)

local player = Players.LocalPlayer
local scene = workspace:WaitForChild("PrototypeExpedition")
local ruins = scene:WaitForChild("UpperRuinsRoute")
local shared = ReplicatedStorage:WaitForChild("Shared")
local Sites = require(shared:WaitForChild("ExpeditionSites") :: ModuleScript)
local trainingAction = shared:WaitForChild("TrainingAction") :: RemoteEvent
local SPAR_ACTION = "SparringStrike"
local Controller = {}
local started = false

local function numberAttribute(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function stringAttribute(name: string): string
	local value = player:GetAttribute(name)
	return if type(value) == "string" then value else ""
end

local function makeCard()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ExpeditionHUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local card = Instance.new("Frame")
	card.Name = "ExpeditionStatus"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 12)
	card.Size = UDim2.new(0.92, 0, 0, 108)
	Skin.card(card, Color3.fromRGB(124, 212, 184), 12)
	card.Parent = gui
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(415, 108)
	constraint.Parent = card

	local function line(name: string, y: number, height: number, size: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Position = UDim2.fromOffset(10, y)
		label.Size = UDim2.new(1, -20, 0, height)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextSize = size
		label.TextWrapped = true
		label.TextColor3 = color
		label.Parent = card
		return label
	end

	local text = line("Status", 4, 24, 17, Color3.fromRGB(237, 247, 255))
	text.Font = Enum.Font.GothamBold
	local collection = line("Collection", 28, 19, 12, Color3.fromRGB(174, 215, 202))
	local goal = line("Goal", 47, 23, 14, Color3.fromRGB(248, 220, 161))
	local hint = line("Instructions", 70, 24, 12, Color3.fromRGB(206, 222, 241))
	local track = Instance.new("Frame")
	track.Name = "BrushProgress"
	track.Position = UDim2.new(0.12, 0, 0, 97)
	track.Size = UDim2.new(0.76, 0, 0, 4)
	track.BackgroundColor3 = Color3.fromRGB(75, 76, 101)
	track.BorderSizePixel = 0
	track.Parent = card
	Skin.meter(track, 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(152, 246, 191)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Skin.meter(fill, 2)
	return gui, card, text, goal, hint, collection, track, fill
end

local function makeGuide()
	local marker = Instance.new("BillboardGui")
	marker.Name = "ExpeditionWaypoint"
	marker.AlwaysOnTop = false
	marker.LightInfluence = 0
	marker.Size = UDim2.fromOffset(138, 43)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 3.8, 0)
	marker.MaxDistance = 108
	marker.Enabled = false
	marker.Parent = player:WaitForChild("PlayerGui")
	local caption = Instance.new("TextLabel")
	caption.Size = UDim2.new(1, 0, 0, 26)
	caption.Font = Enum.Font.GothamBold
	caption.TextSize = 13
	caption.TextColor3 = Color3.fromRGB(251, 230, 177)
	caption.Parent = marker
	Skin.card(caption, Color3.fromRGB(248, 199, 106), 9)
	local arrow = Instance.new("TextLabel")
	arrow.Position = UDim2.fromOffset(0, 23)
	arrow.Size = UDim2.new(1, 0, 0, 17)
	arrow.BackgroundTransparency = 1
	arrow.Text = "▼"
	arrow.TextSize = 16
	arrow.TextColor3 = caption.TextColor3
	arrow.Parent = marker
	return marker, caption
end

function Controller.start()
	if started then
		return
	end
	started = true
	local gui, card, text, goal, hint, collection, track, fill = makeCard()
	local marker, waypointText = makeGuide()
	local prompts: { ProximityPrompt } = {}
	local sparBound = false
	local shownMessage = ""
	local expires = 0
	local target: BasePart? = nil
	local shortTarget = ""
	local nextGuideUpdate = 0

	local function chooseGoal(plot: string, count: number, capacity: number, coins: number, cost: number, displayed: string): string
		target = nil
		shortTarget = ""
		if plot == "" then
			return "Waiting for an expedition plot"
		elseif count == 0 then
			local patch = scene:FindFirstChild("MossPatch")
			target = if patch then patch:FindFirstChild("Gravel") :: BasePart? else nil
			shortTarget = "Moss Terrace"
			return "1 · Brush a patch, then defeat its guardian"
		elseif displayed == "" and player:GetAttribute("UpperUnlocked") ~= true then
			local plotModel = scene:FindFirstChild("Plot" .. plot:sub(-1))
			target = if plotModel then plotModel:FindFirstChild("Display") :: BasePart? else nil
			shortTarget = plot
			return "2 · Place your first find on your plot"
		elseif player:GetAttribute("EarnedFirstIncome") ~= true and player:GetAttribute("UpperUnlocked") ~= true then
			return "3 · Your display will earn its first coins shortly"
		elseif player:GetAttribute("UpperUnlocked") ~= true then
			target = scene:FindFirstChild("UpgradeCounter") :: BasePart?
			shortTarget = "Brush upgrades"
			return string.format("4 · Buy Brush II (%d/%d coins)", math.min(coins, cost), cost)
		elseif capacity > 0 and count >= capacity then
			return "Collection complete · Display your favorite find"
		end
		shortTarget = "Upper Ruins"
		target = ruins:FindFirstChild("BypassSign") :: BasePart?
		if player:GetAttribute("Found_GlacierScribe") and player:GetAttribute("Found_MoonBellkeeper") then
			local patch = scene:FindFirstChild(if player:GetAttribute("Found_MossArchivist") then "EmberPatch" else "MossPatch")
			target = if patch then patch:FindFirstChild("Gravel") :: BasePart? else nil
			shortTarget = "Moss Terrace"
			return "Explore the other Moss Terrace dig site"
		end
		return "Follow the blue bypass to an Upper Ruins dig"
	end

	local function spar(_actionName: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin and stringAttribute("TrainingMode") == "Active" then
			trainingAction:FireServer()
		end
		return Enum.ContextActionResult.Sink
	end
	local sparTouch = TouchActions.create(gui, "Strike", 14, Color3.fromRGB(166, 248, 211), function()
		if stringAttribute("TrainingMode") == "Active" then trainingAction:FireServer() end
	end)

	local function updatePrompt(prompt: ProximityPrompt)
		local duration = prompt:GetAttribute(if numberAttribute("BrushLevel") >= 2 then "UpgradedDuration" else "StarterDuration")
		if type(duration) == "number" then
			prompt.HoldDuration = duration
		end
	end

	local function refresh()
		local stage = stringAttribute("ExpeditionStage")
		local plot = stringAttribute("PlotName")
		local brush = if numberAttribute("BrushLevel") >= 2 then "Brush II" else "Brush I"
		local coins = numberAttribute("Coins")
		local upgrade = numberAttribute("BrushUpgradeCost")
		local count = numberAttribute("OwnedFindCount")
		local capacity = numberAttribute("FindCapacity")
		local power = numberAttribute("TrainingPower")
		local swordDamage = numberAttribute("SwordDamage")
		local trainingMode = stringAttribute("TrainingMode")
		local active = trainingMode == "Active"
		local displayed = stringAttribute("DisplayedFind")
		local revealed = stringAttribute("RevealedFind")
		card.Visible = player:GetAttribute("CombatState") ~= "Active"
		track.Visible = stage == "Brushing" or trainingMode ~= ""
		if active ~= sparBound then
			sparBound = active
			sparTouch(active)
			if active then
				ContextActionService:BindAction(SPAR_ACTION, spar, false, Enum.KeyCode.X, Enum.KeyCode.ButtonR2)
			else
				ContextActionService:UnbindAction(SPAR_ACTION)
			end
		end
		text.Text = string.format("%d coins   ·   %s   ·   %s", coins, brush, if plot == "" then "No plot" else plot)
		goal.Text = chooseGoal(plot, count, capacity, coins, upgrade, displayed)
		marker.Adornee = target
		waypointText.Text = shortTarget
		marker.Enabled = target ~= nil and card.Visible and stage ~= "Brushing" and stage ~= "Revealed" and trainingMode == ""
		if stage == "Brushing" then
			hint.Text = "Keep holding to brush away the gravel."
		elseif stage == "Revealed" then
			hint.Text = revealed .. " revealed. Prepare for the guardian!"
		elseif trainingMode == "Passive" then
			hint.Text = "Meditating. Stay still to gain Power."
		elseif active then
			hint.Text = "Press X or tap Strike on green. One try per beat."
		elseif shownMessage ~= "" and os.clock() < expires then
			hint.Text = shownMessage
		elseif displayed == "" and plot ~= "" and stringAttribute("LatestFindName") ~= "" then
			hint.Text = string.format("Equip %s from the hotbar. Press E or tap Place at %s.", stringAttribute("LatestFindName"), plot)
		elseif scene:GetAttribute("ExpeditionBusy") then
			hint.Text = "Another expedition is in progress."
		elseif player:GetAttribute("UpperUnlocked") == true then
			hint.Text = "Walk the blue route around the guardian arena."
		else
			hint.Text = if count == 0 then "Hold E or touch and hold the Brush prompt." else ""
		end
		if displayed ~= "" then
			collection.Text = string.format("%d/%d finds · Power %d · Sword %d · +%d/%ds", count, capacity, power, swordDamage,
				numberAttribute("IncomePerTick"), numberAttribute("IncomeTickInterval"))
		else
			collection.Text = string.format("%d/%d finds · Power %d · Sword %d%s", count, capacity, power, swordDamage,
				if brush == "Brush I" then " · Brush II: " .. upgrade else "")
		end
	end

	for _, attribute in { "ExpeditionStage", "CombatState", "PlotName", "Coins", "BrushLevel",
		"LatestFindName", "OwnedFindCount", "FindCapacity", "DisplayedFind", "IncomePerTick", "IncomeTickInterval", "BrushUpgradeCost",
		"RevealedFind", "TrainingMode", "TrainingPower", "SwordDamage", "UpperUnlocked", "EarnedFirstIncome",
		"Found_MossArchivist", "Found_GlacierScribe", "Found_MoonBellkeeper" } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	player:GetAttributeChangedSignal("ExpeditionMessage"):Connect(function()
		shownMessage = stringAttribute("ExpeditionMessage")
		expires = os.clock() + 5
		local ticket = expires
		refresh()
		task.delay(5.05, function()
			if expires == ticket then refresh() end
		end)
	end)
	scene:GetAttributeChangedSignal("ExpeditionBusy"):Connect(refresh)
	player:GetAttributeChangedSignal("ExpeditionStage"):Connect(function()
		local stage = stringAttribute("ExpeditionStage")
		if stage == "Brushing" then
			Status.confirm("brush", "Brushing accepted.")
		elseif stage == "Revealed" then
			Status.confirm("brush", "Discovery revealed.")
		elseif stage == "Fighting" then
			Status.confirm("brush", "Guardian encounter started.")
		end
	end)
	player:GetAttributeChangedSignal("BrushLevel"):Connect(function()
		for _, prompt in prompts do
			updatePrompt(prompt)
		end
	end)
	refresh()

	for _, site in Sites do
		local name = site.Name
		local parent = if site.Arena == "Upper" then ruins else scene
		local patch = assert(parent:WaitForChild(name, 5), "Missing dig site: " .. name)
		local gravel = assert(patch:WaitForChild("Gravel", 5), "Missing gravel: " .. name)
		local prompt = gravel:WaitForChild("BrushPatch", 5)
		assert(prompt and prompt:IsA("ProximityPrompt"), "Dig prompt missing: " .. name)
		table.insert(prompts, prompt)
		for _, key in { "StarterDuration", "UpgradedDuration" } do
			prompt:GetAttributeChangedSignal(key):Connect(function()
				updatePrompt(prompt)
			end)
		end
		prompt.PromptShown:Connect(function()
			updatePrompt(prompt)
		end)
		prompt.PromptButtonHoldBegan:Connect(function(who)
			if who == player and stringAttribute("ExpeditionStage") ~= "Brushing" then
				Status.request("brush")
			end
		end)
		updatePrompt(prompt)
	end

	RunService.PreRender:Connect(function()
		local localTime = os.clock()
		if localTime >= nextGuideUpdate then
			nextGuideUpdate = localTime + 0.18
			if marker.Enabled and shortTarget == "Upper Ruins" then
				local character = player.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
				if root and root:IsA("BasePart") and root.Position.Z < -44 then
					local patch = ruins:FindFirstChild(if player:GetAttribute("Found_GlacierScribe") then "MoonPatch" else "GlacierPatch")
					local gravel = if patch then patch:FindFirstChild("Gravel") else nil
					marker.Adornee = if gravel and gravel:IsA("BasePart") then gravel else target
				else
					marker.Adornee = target
				end
			end
		end
		if track.Visible then
			local now = workspace:GetServerTimeNow()
			local trainingMode = stringAttribute("TrainingMode")
			if trainingMode ~= "" then
				local beatAt = numberAttribute("TrainingBeatAt")
				local interval = math.max(0.1, numberAttribute("TrainingBeatInterval"))
				local green = math.abs(now - beatAt) <= numberAttribute("TrainingBeatWindow")
				fill.Size = UDim2.fromScale(math.clamp(1 - (beatAt - now) / interval, 0, 1), 1)
				fill.BackgroundColor3 = if trainingMode == "Passive" or green
					then Color3.fromRGB(152, 246, 191) else Color3.fromRGB(244, 181, 94)
				if trainingMode == "Active" then
					local feedback = stringAttribute("TrainingFeedback")
					local instruction = if feedback ~= "" then feedback elseif green then "Strike now" else "Press X or tap Strike on green"
					hint.Text = string.format("Beat %d/%d · %s", numberAttribute("TrainingBeat"), numberAttribute("TrainingBeatCount"), instruction)
				end
				return
			end
			local began = numberAttribute("DigStartedAt")
			local deadline = numberAttribute("DigEndsAt")
			local fraction = if deadline > began
				then math.clamp((now - began) / (deadline - began), 0, 1) else 0
			fill.BackgroundColor3 = Color3.fromRGB(152, 246, 191)
			fill.Size = UDim2.fromScale(fraction, 1)
		end
	end)
end

return Controller
