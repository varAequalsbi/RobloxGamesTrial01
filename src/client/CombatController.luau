--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Presentation = require(script.Parent.CombatPresentation)
local Status = require(script.Parent.MechanicsStatus)
local Effects = require(script.Parent.ExpeditionEffects)
local Skin = require(script.Parent.HudSkin)
local TouchActions = require(script.Parent.TouchActions)

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local Timeline = require(shared:WaitForChild("CombatTimeline") :: ModuleScript)
local action = shared:WaitForChild("CombatAction") :: RemoteEvent
local feedback = shared:WaitForChild("CombatFeedback") :: RemoteEvent
local cues = shared:WaitForChild("PresentationCue") :: RemoteEvent

local DODGE_ACTION = "PrototypeDirectionalDodge"
local Controller = {}
local started = false

local function makeHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ArenaHUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local card = Instance.new("Frame")
	card.Name = "EncounterStatus"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 12)
	card.Size = UDim2.new(0.90, 0, 0, 109)
	Skin.card(card, Color3.fromRGB(170, 195, 246), 12)
	card.Parent = gui
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(410, 109)
	constraint.Parent = card

	local function label(name: string, y: number, size: number): TextLabel
		local text = Instance.new("TextLabel")
		text.Name = name
		text.Position = UDim2.fromOffset(10, y)
		text.Size = UDim2.new(1, -20, 0, 22)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamMedium
		text.TextSize = size
		text.TextColor3 = Color3.fromRGB(242, 245, 255)
		text.TextTruncate = Enum.TextTruncate.AtEnd
		text.Parent = card
		return text
	end

	local title = label("Status", 7, 19)
	title.Font = Enum.Font.GothamBold
	local hint = label("Hint", 32, 13)
	local meter = Instance.new("Frame")
	meter.Name = "GuardianHealth"
	meter.AnchorPoint = Vector2.new(0.5, 0)
	meter.Position = UDim2.new(0.5, 0, 0, 59)
	meter.Size = UDim2.new(1, -30, 0, 8)
	meter.BackgroundColor3 = Color3.fromRGB(64, 63, 85)
	meter.BorderSizePixel = 0
	meter.Parent = card
	Skin.meter(meter, 4)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(130, 232, 201)
	fill.BorderSizePixel = 0
	fill.Parent = meter
	Skin.meter(fill, 4)
	local timer = Instance.new("Frame")
	timer.Name = "GuardianTiming"
	timer.Position = UDim2.fromOffset(15, 73)
	timer.Size = UDim2.new(1, -30, 0, 3)
	timer.BackgroundColor3 = Color3.fromRGB(54, 65, 84)
	timer.BorderSizePixel = 0
	timer.Parent = card
	local timingBar = Instance.new("Frame")
	timingBar.Size = UDim2.fromScale(0, 1)
	timingBar.BorderSizePixel = 0
	timingBar.Parent = timer
	local detail = label("Controls", 78, 12)
	detail.TextColor3 = Color3.fromRGB(170, 179, 205)
	return gui, card, title, hint, fill, detail, timer, timingBar
end

function Controller.start()
	if started then
		return
	end
	started = true
	Effects.start()
	local visual = Presentation.start(player)
	local gui, card, title, hint, fill, detail, timer, timingBar = makeHud()
	local bound = false
	local meterTween: Tween? = nil
	local healthChanged: RBXScriptConnection? = nil
	local maxHealthChanged: RBXScriptConnection? = nil
	local currentHumanoid: Humanoid? = nil
	local lastRatio = -1
	local dodgeSide = 1

	local function active(): boolean
		return player:GetAttribute("CombatState") == "Active"
	end

	local nextSwing = 0
	local equipped: Tool? = nil
	local activation: RBXScriptConnection? = nil
	local mouse = player:GetMouse()
	local bowDisplay = require(script.Parent.BowDisplay).create(gui)
	local release: RBXScriptConnection? = nil
	local draw: number? = nil
	local function activate(tool: Tool)
		if not active() or tool.Parent ~= player.Character or equipped ~= tool then return end
		local kind = tool:GetAttribute("CombatTool")
		if kind == "Sword" then
			local now = os.clock()
			if now < nextSwing or not visual.predictAttack() then return end
			nextSwing = now + Timeline.AttackCooldown
			Status.request("attack")
			action:FireServer("Attack", tool)
		elseif kind == "Bow" and not draw then
			draw = os.clock()
			action:FireServer("Draw", tool)
		elseif kind == "Gun" then
			action:FireServer("Attack", tool, mouse.Hit.Position)
		end
	end

	local function reload()
		local tool = equipped
		if tool and tool.Parent == player.Character and tool:GetAttribute("CombatTool") == "Gun" then
			action:FireServer("Reload", tool)
		end
	end
	local reloadTouch = TouchActions.create(gui, "Reload", 14, Color3.fromRGB(255,204,147), reload)
	local ammo = Instance.new("TextLabel")
	ammo.Name = "Magazine"
	ammo.AnchorPoint = Vector2.new(1,1)
	ammo.Position = UDim2.new(1,-16,1,-180)
	ammo.Size = UDim2.fromOffset(166,32)
	ammo.BackgroundColor3 = Color3.fromRGB(21,32,46)
	ammo.BackgroundTransparency = 0.12
	ammo.Font = Enum.Font.GothamBold
	ammo.TextColor3 = Color3.fromRGB(255,215,147)
	ammo.TextSize = 14
	ammo.Visible = false
	ammo.Parent = gui
	Instance.new("UICorner",ammo)
	local prompts = game:GetService("ProximityPromptService")
	local visibleR: {[ProximityPrompt]: boolean} = {}
	prompts.PromptShown:Connect(function(prompt)
		if prompt.KeyboardKeyCode == Enum.KeyCode.R then visibleR[prompt] = true end
	end)
	prompts.PromptHidden:Connect(function(prompt) visibleR[prompt] = nil end)
	local function selectTool(tool: Tool?)
		if activation then activation:Disconnect() activation = nil end
		if release then release:Disconnect() release = nil end
		draw = nil
		equipped = tool
		local gun = tool ~= nil and tool:GetAttribute("CombatTool") == "Gun"
		reloadTouch(gun)
		ammo.Visible = gun
		ContextActionService:UnbindAction("DigReload")
		if gun then
			ContextActionService:BindAction("DigReload", function(_, state)
				if state == Enum.UserInputState.Begin and not next(visibleR) then reload() end
				return Enum.ContextActionResult.Pass
			end, false, Enum.KeyCode.R)
		end
		if tool and tool:GetAttribute("CombatTool") then
			local selected = tool
			activation = selected.Activated:Connect(function() activate(selected) end)
			if selected:GetAttribute("CombatTool") == "Bow" then
				release = selected.Deactivated:Connect(function()
					if draw and active() and selected.Parent == player.Character and equipped == selected then
						action:FireServer("Release", selected, mouse.Hit.Position)
					end
					draw = nil
				end)
			end
		end
	end
	local function watchGear(character: Model)
		character.ChildAdded:Connect(function(child)
			if player.Character == character and child:IsA("Tool") then selectTool(child) end
		end)
		character.ChildRemoved:Connect(function(child)
			if child == equipped then selectTool(nil) end
		end)
		selectTool(character:FindFirstChildOfClass("Tool"))
	end
	player.CharacterAdded:Connect(watchGear)
	player.CharacterRemoving:Connect(function() selectTool(nil) end)
	if player.Character then watchGear(player.Character) end
	local function requestDodge()
		if active() then
			Status.request("dodge")
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			local direction = if humanoid then humanoid.MoveDirection else Vector3.zero
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			dodgeSide = if root and root:IsA("BasePart") and direction:Dot(root.CFrame.RightVector) < -0.12 then -1 else 1
			action:FireServer("Dodge", direction)
		end
	end

	local function onDodge(_actionName: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then requestDodge() end
		return Enum.ContextActionResult.Sink
	end
	local dodgeTouch = TouchActions.create(gui, "Dodge", 92, Color3.fromRGB(150, 224, 254), requestDodge)

	local function refresh()
		local state = player:GetAttribute("CombatState")
		local intent = player:GetAttribute("GuardianIntent")
		local engaged = state == "Active"
		card.Visible = engaged
		if engaged then
			local humanoid = currentHumanoid
			local input = UserInputService.PreferredInput
			local controls = if input == Enum.PreferredInput.Touch then "Tap target  /  Dodge"
				elseif input == Enum.PreferredInput.Gamepad then "RT attack  ·  B dodge"
				else "Click target  ·  Q dodge"
			detail.Text = if humanoid then string.format("HP %d/%d  ·  %s", math.ceil(humanoid.Health), humanoid.MaxHealth, controls)
				else controls
			local health = player:GetAttribute("GuardianHealth")
			local maximum = player:GetAttribute("GuardianMaxHealth")
			local name = player:GetAttribute("GuardianName")
			title.Text = if type(name) == "string" then name else "Guardian"
			hint.Text = if intent == "Core exposed" then "Core exposed • Strike now"
				elseif intent == "Area slam" then "Area slam • Dodge out of the circle"
				elseif intent == "Frost ring" then "Frost ring • Move into the blue center"
				elseif intent == "Sweeping strike" then "Sweeping strike • Dodge sideways"
				elseif intent == "Awakening" then "The guardian is awakening"
				else "Face the guardian and watch its stance"
			hint.TextColor3 = if intent == "Core exposed" then Color3.fromRGB(145, 255, 208)
				elseif intent == "Frost ring" then Color3.fromRGB(155, 225, 255)
				elseif intent == "Area slam" or intent == "Sweeping strike" then Color3.fromRGB(255, 207, 132)
				else Color3.fromRGB(242, 245, 255)
			if type(health) == "number" and type(maximum) == "number" and maximum > 0 then
				local ratio = math.clamp(health / maximum, 0, 1)
				if ratio ~= lastRatio then
					if meterTween then meterTween:Cancel() end
					local tween = TweenService:Create(fill, TweenInfo.new(0.20, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(ratio, 1) })
					tween:Play()
					meterTween, lastRatio = tween, ratio
				end
			end
		end
		if engaged == bound then
			return
		end
		nextSwing = 0
		draw = nil
		bound = engaged
		dodgeTouch(engaged)
		if engaged then
			ContextActionService:BindAction(DODGE_ACTION, onDodge, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction(DODGE_ACTION)
			visual.clear(state == "Won")
			lastRatio = -1
		end
	end

	feedback.OnClientEvent:Connect(function(kind, value)
		if active() then
			if kind == "Attack" and type(value) == "number" then
				Status.confirm("attack", "Sword swing accepted.")
			elseif kind == "Dodge" and type(value) == "number" then
				Status.confirm("dodge", "Dodge accepted.")
				visual.confirmDodge(value, dodgeSide)
				local character = player.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
				if root and root:IsA("BasePart") then
					Effects.play("Dodge", root.Position - Vector3.yAxis * 1.8,
						if player:GetAttribute("GuardianTheme") == "Upper" then "Upper" else "Moss", true)
				end
			end
		end
	end)
	cues.OnClientEvent:Connect(function(kind, position, theme, primary, text)
		if type(kind) ~= "string" or typeof(position) ~= "Vector3" then
			return
		end
		local own = primary == true
		if kind == "Hurt" and own then visual.hurt() end
		if own and (kind == "Claim" or kind == "Upgrade") then visual.cheer() end
		Effects.play(kind, position, if type(theme) == "string" then theme else "Hub", own, if type(text) == "string" then text else nil)
	end)
	RunService.PreRender:Connect(function()
		local gun = equipped
		local bow = if card.Visible and gun and gun:GetAttribute("CombatTool") == "Bow" then gun else nil
		bowDisplay(bow, draw)
		if gun and ammo.Visible then
			local left = (gun:GetAttribute("ReloadEnd") or 0) - workspace:GetServerTimeNow()
			ammo.Text = if left > 0 then string.format("Reloading  %.1fs", left)
				else string.format("Gun  %d/%d   •   Reload%s", gun:GetAttribute("Ammo") or 0,
					gun:GetAttribute("Capacity") or 0, if UserInputService.TouchEnabled then "" else " R")
		end
		local opened = player:GetAttribute("GuardianWindowStart")
		local closes = player:GetAttribute("GuardianWindowEnd")
		if card.Visible and type(opened) == "number" and type(closes) == "number" and closes > opened then
			timer.Visible = true
			timingBar.Size = UDim2.fromScale(math.clamp((closes - workspace:GetServerTimeNow()) / (closes - opened), 0, 1), 1)
			timingBar.BackgroundColor3 = if player:GetAttribute("GuardianIntent") == "Core exposed" then Color3.fromRGB(139, 245, 198)
				else hint.TextColor3
		else
			timer.Visible = false
		end
	end)

	for _, attribute in { "CombatState", "GuardianHealth", "GuardianMaxHealth", "GuardianIntent", "GuardianName" } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	local function detachHealth()
		if healthChanged then
			healthChanged:Disconnect()
			healthChanged = nil
		end
		if maxHealthChanged then
			maxHealthChanged:Disconnect()
			maxHealthChanged = nil
		end
		currentHumanoid = nil
	end
	local function bindHealth(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 8)
		if player.Character == character and humanoid and humanoid:IsA("Humanoid") then
			detachHealth()
			currentHumanoid = humanoid
			healthChanged = humanoid.HealthChanged:Connect(refresh)
			maxHealthChanged = humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh)
			refresh()
		end
	end
	player.CharacterAdded:Connect(bindHealth)
	player.CharacterRemoving:Connect(function()
		detachHealth()
		visual.clear()
	end)
	if player.Character then
		task.spawn(bindHealth, player.Character)
	end
	refresh()
end

return Controller
