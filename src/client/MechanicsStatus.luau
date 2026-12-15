--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Status = {}
local player = Players.LocalPlayer
local label: TextLabel? = nil
local controlsReady = false
local overdue = false
local clientFailure: string? = nil
local pending: string? = nil
local version = 0
local actionText = ""
local actionTone = "Ready"

local colors: { [string]: Color3 } = {
	Ready = Color3.fromRGB(159, 251, 199),
	Waiting = Color3.fromRGB(255, 218, 153),
	Blocked = Color3.fromRGB(255, 161, 168),
}

local function refresh()
	local textLabel = label
	if not textLabel then
		return
	end
	local serverState = ReplicatedStorage:GetAttribute("PrototypeStatus")
	local serverDetail = ReplicatedStorage:GetAttribute("PrototypeDetail")
	local state = "Waiting"
	local detail = "Waiting for the server to start."
	if serverState == "Blocked" then
		state = "Blocked"
		detail = if type(serverDetail) == "string" then serverDetail else "Server startup failed."
	elseif clientFailure then
		state = "Blocked"
		detail = clientFailure
	elseif serverState == "Ready" then
		if controlsReady then
			state = actionTone
			detail = if actionText ~= "" then actionText else "Expedition and combat are online."
		else
			detail = "Server ready. Loading controls and dig prompts."
		end
	elseif overdue then
		state = "Blocked"
		detail = "Server readiness signal missing. Open the Phase 5 build."
	elseif type(serverDetail) == "string" then
		detail = serverDetail
	end
	textLabel.Text = string.format("PHASE 5  ·  %s  ·  %s", string.upper(state), detail)
	textLabel.TextColor3 = colors[state]
end

function Status.request(kind: string)
	if pending == kind then
		return
	end
	pending = kind
	version += 1
	local attempt = version
	actionTone = "Waiting"
	actionText = "Checking " .. kind .. " input."
	refresh()
	task.delay(1, function()
		if pending == kind and attempt == version then
			pending = nil
			actionTone = "Waiting"
			actionText = "No confirmation for " .. kind .. "."
			refresh()
		end
	end)
end

function Status.confirm(kind: string, detail: string)
	if pending and pending ~= kind then
		return
	end
	pending = nil
	actionTone = "Ready"
	actionText = detail
	refresh()
end

function Status.clientReady()
	controlsReady = true
	clientFailure = nil
	refresh()
end

function Status.clientBlocked(reason: string)
	clientFailure = reason
	refresh()
end

function Status.start()
	if label then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MechanicsStatus"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local indicator = Instance.new("TextLabel")
	indicator.AnchorPoint = Vector2.new(0.5, 0)
	indicator.Position = UDim2.new(0.5, 0, 0, 125)
	indicator.Size = UDim2.new(0.91, 0, 0, 38)
	indicator.BackgroundColor3 = Color3.fromRGB(26, 30, 44)
	indicator.BackgroundTransparency = 0.12
	indicator.Font = Enum.Font.GothamMedium
	indicator.TextSize = 12
	indicator.TextWrapped = true
	indicator.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(500, 38)
	limit.Parent = indicator
	local radius = Instance.new("UICorner")
	radius.CornerRadius = UDim.new(0, 7)
	radius.Parent = indicator
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 9)
	padding.PaddingRight = UDim.new(0, 9)
	padding.Parent = indicator
	label = indicator
	ReplicatedStorage:GetAttributeChangedSignal("PrototypeStatus"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("PrototypeDetail"):Connect(refresh)
	refresh()
	task.delay(8, function()
		overdue = true
		refresh()
	end)
end

return Status
