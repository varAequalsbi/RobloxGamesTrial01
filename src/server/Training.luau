--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.PrototypeConfig).Training
local Progress = require(script.Parent.ExpeditionProgress)
local World = require(script.Parent.ExpeditionWorld)
local Presentation = require(script.Parent.PresentationSignals)
local remote = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrainingAction") :: RemoteEvent
local scene = workspace:WaitForChild("PrototypeExpedition")

type Session = {
	character: Model,
	pad: BasePart,
	plot: string,
	mode: "Active" | "Passive",
	origin: Vector3,
	nextAt: number,
	beat: number,
	tapped: boolean,
	hits: number,
}

local sessions: { [Player]: Session } = {}
local Training = {}
local started = false

local function position(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function moveAllowed(player: Player, session: Session): boolean
	if not Progress.ownsPlot(player, session.plot) or World.nearby(player, session.pad, Config.StationRange) ~= session.character then
		return false
	end
	local point = position(session.character)
	if not point then
		return false
	end
	local shift = point - session.origin
	return Vector3.new(shift.X, 0, shift.Z).Magnitude <= Config.PassiveMovementLimit
end

local function stop(player: Player, message: string?)
	sessions[player] = nil
	if player.Parent == Players then
		player:SetAttribute("TrainingMode", nil)
		player:SetAttribute("TrainingBeatAt", nil)
		player:SetAttribute("TrainingFeedback", nil)
		if message then
			player:SetAttribute("ExpeditionMessage", message)
		end
	end
end

local function begin(player: Player, pad: BasePart, plot: string, mode: "Active" | "Passive", prompt: ProximityPrompt)
	local character = World.nearby(player, pad, Config.StationRange)
	local point = if character then position(character) else nil
	if not character or not point or not Progress.ownsPlot(player, plot) or not prompt.Enabled then
		return
	end
	local current = sessions[player]
	if current then
		if current.pad == pad and current.mode == mode then
			stop(player, "Training stopped.")
		end
		return
	end
	if Progress.power(player) >= Config.MaxPower then
		player:SetAttribute("ExpeditionMessage", "Power is fully trained.")
		return
	end
	local now = workspace:GetServerTimeNow()
	local nextAt = now + (if mode == "Active" then Config.BeatInterval else Config.PassiveInterval)
	sessions[player] = {
		character = character, pad = pad, plot = plot, mode = mode, origin = point,
		nextAt = nextAt, beat = 1, tapped = false, hits = 0,
	}
	player:SetAttribute("TrainingBeatWindow", Config.BeatWindow)
	player:SetAttribute("TrainingBeatInterval", if mode == "Active" then Config.BeatInterval else Config.PassiveInterval)
	player:SetAttribute("TrainingBeatCount", Config.BeatCount)
	player:SetAttribute("TrainingBeatAt", nextAt)
	player:SetAttribute("TrainingBeat", 1)
	player:SetAttribute("TrainingFeedback", "")
	player:SetAttribute("TrainingMode", mode)
end

function Training.start()
	if started then
		return
	end
	started = true
	for _, suffix in { "A", "B", "C", "D" } do
		local pad = scene:WaitForChild("TrainingPad" .. suffix) :: BasePart
		local plot = "Plot " .. suffix
		local practice = World.prompt(pad, "ActiveTraining", "Power", "Spar", Config.StationRange, 0)
		practice.UIOffset = Vector2.new(-65, 15)
		practice.Triggered:Connect(function(player)
			begin(player, pad, plot, "Active", practice)
		end)
		local meditate = World.prompt(pad, "PassiveTraining", "Power", "Meditate", Config.StationRange, 0)
		meditate.KeyboardKeyCode = Enum.KeyCode.F
		meditate.GamepadKeyCode = Enum.KeyCode.ButtonY
		meditate.UIOffset = Vector2.new(65, 15)
		meditate.Triggered:Connect(function(player)
			begin(player, pad, plot, "Passive", meditate)
		end)
	end

	remote.OnServerEvent:Connect(function(player, payload)
		local session = sessions[player]
		if payload ~= nil or not session or session.mode ~= "Active" or session.tapped or not moveAllowed(player, session) then
			return
		end
		local distanceToBeat = math.abs(workspace:GetServerTimeNow() - session.nextAt)
		session.tapped = true
		if distanceToBeat <= Config.BeatWindow and Progress.train(player) then
			session.hits += 1
			player:SetAttribute("TrainingFeedback", "+1 Power")
			Presentation.emit(player, "Power", session.pad.Position + Vector3.yAxis * 1.8, "Hub", "+1 Power")
		else
			player:SetAttribute("TrainingFeedback", "Missed beat")
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		if now < nextCheck then
			return
		end
		nextCheck = now + 0.075
		for player, session in sessions do
			if not moveAllowed(player, session) then
				stop(player, "Training ended when you moved or left the pad.")
			elseif Progress.power(player) >= Config.MaxPower then
				stop(player, "Power is fully trained.")
			elseif session.mode == "Passive" and now >= session.nextAt then
				Progress.train(player)
				Presentation.emit(player, "Power", session.pad.Position + Vector3.yAxis * 1.8, "Hub", "+1 Power")
				session.nextAt = now + Config.PassiveInterval
				player:SetAttribute("TrainingBeatAt", session.nextAt)
			elseif session.mode == "Active" and now > session.nextAt + Config.BeatWindow then
				if session.beat >= Config.BeatCount then
					stop(player, string.format("Sparring finished. +%d Power.", session.hits))
				else
					session.beat += 1
					session.tapped = false
					session.nextAt = now + Config.BeatInterval
					player:SetAttribute("TrainingBeat", session.beat)
					player:SetAttribute("TrainingBeatAt", session.nextAt)
					player:SetAttribute("TrainingFeedback", "")
				end
			end
		end
	end)
end

return Training
