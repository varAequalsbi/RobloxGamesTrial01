--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.PrototypeConfig).Expedition
local World = require(script.Parent.ExpeditionWorld)
local Progress = require(script.Parent.ExpeditionProgress)
local ArenaEncounter = require(script.Parent.ArenaEncounter)
local Presentation = require(script.Parent.PresentationSignals)
local scene = workspace:WaitForChild("PrototypeExpedition")
local shared = ReplicatedStorage:WaitForChild("Shared")
local Sites = require(shared:WaitForChild("ExpeditionSites") :: ModuleScript)
local ruins = scene:WaitForChild("UpperRuinsRoute")

type Patch = {
	arenaId: string,
	model: Model,
	gravel: BasePart,
	surface: { BasePart },
	prompt: ProximityPrompt,
	findId: string,
	findName: string,
	readyAt: number,
}

type Attempt = {
	player: Player,
	character: Model,
	patch: Patch,
	phase: "Brushing" | "Revealed" | "Fighting",
	startedAt: number,
	endsAt: number,
	confirmed: boolean,
	cancelAt: number?,
	progressStep: number,
	brush: Model?,
	reveal: Model?,
}

local patches: { Patch } = {}
local current: Attempt? = nil
local started = false
local Expedition = {}

local function equipBrush(character: Model): Model?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return nil
	end
	local brush = Instance.new("Model")
	brush.Name = "PracticeBrush"
	local grip = hand.CFrame * CFrame.new(0, -0.28, -0.08) * CFrame.Angles(math.rad(-72), 0, 0)
	local function attach(name: string, size: Vector3, offset: number, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Massless = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CFrame = grip * CFrame.new(0, offset, 0)
		part.Parent = brush
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
	end
	attach("Handle", Vector3.new(0.2, 1.15, 0.2), 0.24, Color3.fromRGB(146, 94, 59))
	attach("Bristles", Vector3.new(0.53, 0.32, 0.23), 0.91, Color3.fromRGB(232, 200, 136))
	brush.Parent = character
	return brush
end

local function phaseFor(attempt: Attempt, phase: string, message: string)
	local player = attempt.player
	if player.Parent == Players then
		player:SetAttribute("ExpeditionStage", phase)
		player:SetAttribute("ExpeditionMessage", message)
	end
end

local function release(attempt: Attempt, phase: string, message: string)
	current = nil
	local patch = attempt.patch
	patch.readyAt = workspace:GetServerTimeNow() + Config.PatchCooldown
	patch.prompt.Enabled = false
	if attempt.brush then
		attempt.brush:Destroy()
	end
	if attempt.reveal then
		attempt.reveal:Destroy()
	end
	for _, part in patch.surface do
		part.Transparency = 0
	end
	scene:SetAttribute("ExpeditionBusy", false)
	local player = attempt.player
	if player.Parent == Players then
		player:SetAttribute("DigStartedAt", nil)
		player:SetAttribute("DigEndsAt", nil)
		player:SetAttribute("RevealedFind", nil)
	end
	phaseFor(attempt, phase, message)
end

local function onHold(patch: Patch, player: Player)
	if not patch.prompt.Enabled then
		return
	end
	local character = World.nearby(player, patch.gravel, Config.DigDistance)
	if not character then
		return
	end
	if current then
		if current.player ~= player then
			player:SetAttribute("ExpeditionMessage", "Another expedition is in progress.")
		end
		return
	end
	local duration = Progress.brushDuration(player)
	if not duration then
		player:SetAttribute("ExpeditionMessage", "Wait for a workshop plot to become available.")
		return
	end
	if patch.arenaId == "Upper" and not Progress.canEnterUpper(player) then
		player:SetAttribute("ExpeditionMessage", "Upper Ruins requires Brush II and a secured Moss Terrace find.")
		return
	end
	local now = workspace:GetServerTimeNow()
	if now < patch.readyAt then
		return
	end
	local attempt: Attempt = {
		player = player, character = character, patch = patch, phase = "Brushing",
		startedAt = now, endsAt = now + duration, confirmed = false, cancelAt = nil,
		progressStep = 0, brush = equipBrush(character), reveal = nil,
	}
	current = attempt
	scene:SetAttribute("ExpeditionBusy", true)
	player:SetAttribute("CombatState", nil)
	player:SetAttribute("DigStartedAt", attempt.startedAt)
	player:SetAttribute("DigEndsAt", attempt.endsAt)
	phaseFor(attempt, "Brushing", "Hold to clear the gravel.")
end

local function reveal(attempt: Attempt, now: number)
	local patch = attempt.patch
	attempt.phase = "Revealed"
	attempt.endsAt = now + Config.RevealTime
	patch.prompt.Enabled = false
	if attempt.brush then
		attempt.brush:Destroy()
		attempt.brush = nil
	end
	for _, part in patch.surface do
		part.Transparency = 1
	end
	attempt.reveal = World.showFind(patch.findId, patch.gravel, patch.model, "Reveal")
	attempt.player:SetAttribute("RevealedFind", patch.findName)
	phaseFor(attempt, "Revealed", patch.findName .. " revealed. Get ready to fight.")
	Presentation.emit(attempt.player, "Discovery", patch.gravel.Position + Vector3.yAxis * 0.55, patch.arenaId)
end

local function updateBrush(attempt: Attempt, now: number)
	local patch = attempt.patch
	if World.nearby(attempt.player, patch.gravel, Config.DigDistance) ~= attempt.character then
		release(attempt, "Idle", "Brushing stopped. Return to a patch to retry.")
		return
	end
	local cancelAt = attempt.cancelAt
	if not attempt.confirmed and ((cancelAt and now >= cancelAt) or now > attempt.endsAt + 1.15) then
		release(attempt, "Idle", "Brushing stopped. Hold until the gravel is cleared.")
		return
	end
	local fraction = math.clamp((now - attempt.startedAt) / (attempt.endsAt - attempt.startedAt), 0, 1)
	local step = math.min(4, math.floor(fraction * 5))
	if step ~= attempt.progressStep then
		attempt.progressStep = step
		for _, part in patch.surface do
			part.Transparency = step * 0.16
		end
		Presentation.emit(attempt.player, "Gravel", patch.gravel.Position + Vector3.yAxis * 0.28, patch.arenaId)
	end
	if attempt.confirmed and now >= attempt.endsAt then
		reveal(attempt, now)
	end
end

local function addPatch(parent: Instance, arenaId: string, key: string, id: string, displayName: string, findName: string)
	local model = parent:WaitForChild(key) :: Model
	local gravel = model:WaitForChild("Gravel") :: BasePart
	local surface: { BasePart } = { gravel }
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name:match("^Stone") then
			table.insert(surface, child)
		end
	end
	local prompt = World.prompt(gravel, "BrushPatch", displayName, "Hold to brush", Config.DigDistance, Config.DigDuration)
	prompt:SetAttribute("StarterDuration", Config.DigDuration)
	prompt:SetAttribute("UpgradedDuration", Config.UpgradedDigDuration)
	local patch: Patch = {
		arenaId = arenaId,
		model = model, gravel = gravel, surface = surface, prompt = prompt,
		findId = id, findName = findName, readyAt = 0,
	}
	table.insert(patches, patch)
	prompt.PromptButtonHoldBegan:Connect(function(player)
		onHold(patch, player)
	end)
	prompt.Triggered:Connect(function(player)
		local attempt = current
		if not attempt or attempt.patch ~= patch or attempt.player ~= player or attempt.phase ~= "Brushing" then
			return
		end
		if workspace:GetServerTimeNow() >= attempt.endsAt - 0.25
			and World.nearby(player, gravel, Config.DigDistance) == attempt.character then
			-- The display hold time is per player. The server deadline controls the award path.
			attempt.confirmed = true
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		local attempt = current
		if not attempt or attempt.patch ~= patch or attempt.player ~= player
			or attempt.phase ~= "Brushing" or attempt.confirmed then
			return
		end
		local now = workspace:GetServerTimeNow()
		if now < attempt.endsAt - 0.18 then
			release(attempt, "Idle", "Brushing stopped. Hold until the gravel is cleared.")
		else
			attempt.cancelAt = now + 0.18
		end
	end)
end

function Expedition.fightFinished(player: Player, result: string)
	local attempt = current
	if not attempt or attempt.player ~= player or attempt.phase ~= "Fighting" then
		return
	end
	if result == "Won" then
		local granted = Progress.grant(player, attempt.patch.findId)
		if granted then
			Presentation.emit(player, "Claim", attempt.patch.gravel.Position + Vector3.yAxis * 2, attempt.patch.arenaId,
				attempt.patch.findName .. " secured")
		end
		local message = if granted then attempt.patch.findName .. " secured. Place it at your plot."
			elseif granted == false then attempt.patch.findName .. " is already in your collection."
			else "Expedition finished."
		release(attempt, "Secured", message)
	else
		release(attempt, "Failed", "Unsecured find lost. Brush a patch to try again.")
	end
end

function Expedition.start()
	if started then
		return
	end
	started = true
	scene:SetAttribute("ExpeditionBusy", false)
	for _, site in Sites do
		addPatch(if site.Arena == "Upper" then ruins else scene, site.Arena, site.Name, site.Find, site.Label, Config.Finds[site.Find].Name)
	end
	Players.PlayerRemoving:Connect(function(player)
		local attempt = current
		if attempt and attempt.player == player and attempt.phase ~= "Fighting" then
			release(attempt, "Idle", "")
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		for _, patch in patches do
			if not patch.prompt.Enabled and now >= patch.readyAt and (not current or current.patch ~= patch) then
				patch.prompt.Enabled = true
			end
		end
		local attempt = current
		if not attempt then
			return
		end
		if attempt.phase == "Brushing" then
			updateBrush(attempt, now)
		elseif attempt.phase == "Revealed" and now >= attempt.endsAt then
			if ArenaEncounter.tryBegin(attempt.player, attempt.character, attempt.patch.arenaId) then
				attempt.phase = "Fighting"
				phaseFor(attempt, "Fighting", "Defeat the guardian to secure " .. attempt.patch.findName .. ".")
			else
				release(attempt, "Failed", "The find was lost. Return to a patch to try again.")
			end
		end
	end)
end

return Expedition
