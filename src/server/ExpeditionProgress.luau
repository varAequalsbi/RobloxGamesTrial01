--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Tuning = require(script.Parent.PrototypeConfig)
local Config = Tuning.Expedition
local World = require(script.Parent.ExpeditionWorld)
local Presentation = require(script.Parent.PresentationSignals)
local scene = workspace:WaitForChild("PrototypeExpedition")

type FindInfo = { Name: string, IncomePerTick: number, Biome: string }
local finds: { [string]: FindInfo } = Config.Finds
local order = { "MossArchivist", "EmberDancer", "GlacierScribe", "MoonBellkeeper" }
local USE_DISTANCE = 8

type Plot = {
	name: string,
	model: Model,
	pedestal: BasePart,
	label: TextLabel,
	owner: Player?,
}

type Session = {
	plot: Plot?,
	owned: { [string]: boolean },
	count: number,
	latest: string?,
	tools: { [string]: Tool },
	displayed: string?,
	figure: Model?,
	coins: number,
	brushLevel: number,
	swordLevel: number,
	earnedIncome: boolean,
	power: number,
	mossFound: boolean,
	nextIncomeAt: number,
	nextInteractionAt: number,
}

local plots: { Plot } = {}
local sessions: { [Player]: Session } = {}
local Progress = {}
local started = false

local function swordStat(session: Session): number
	return Tuning.Player.BaseSwordStat + (session.swordLevel - 1) * Config.SwordUpgradeDamage
		+ math.floor(session.power / Tuning.Training.PowerPerDamage)
end

local function publish(player: Player, session: Session)
	local find = if session.displayed then finds[session.displayed] else nil
	player:SetAttribute("LatestFindName", if session.latest then finds[session.latest].Name else "")
	player:SetAttribute("OwnedFindCount", session.count)
	player:SetAttribute("DisplayedFind", if find then find.Name else "")
	player:SetAttribute("IncomePerTick", if find then find.IncomePerTick else 0)
	player:SetAttribute("Coins", session.coins)
	player:SetAttribute("BrushLevel", session.brushLevel)
	player:SetAttribute("SwordLevel", session.swordLevel)
	player:SetAttribute("SwordDamage", swordStat(session))
	player:SetAttribute("EarnedFirstIncome", session.earnedIncome)
	player:SetAttribute("TrainingPower", session.power)
	player:SetAttribute("UpperUnlocked", session.mossFound and session.brushLevel >= 2)
	player:SetAttribute("PlotName", if session.plot then session.plot.name else "")
end

local function assign(player: Player, session: Session)
	if session.plot then
		return
	end
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			session.plot = plot
			plot.label.Text = string.format("%s · %s", plot.name, player.DisplayName)
			publish(player, session)
			return
		end
	end
end

-- Only the server-issued instance for an owned, undisplayed find is usable.
local function issueCollectibleTool(player: Player, session: Session, id: string, equip: boolean)
	if not session.owned[id] or session.displayed == id then return end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	local character = player.Character
	local tool = session.tools[id]
	if tool and (tool.Parent == backpack or (character and tool.Parent == character)) then return end
	if tool then tool:Destroy() end
	local issued = World.createFindTool(id, finds[id].Name)
	session.tools[id] = issued
	issued.Parent = backpack
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if equip and humanoid and humanoid.Health > 0 then
		humanoid:EquipTool(issued)
	end
end

local function beginSession(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		plot = nil, owned = {}, count = 0, latest = nil, tools = {}, displayed = nil, figure = nil,
		coins = 0, brushLevel = 1, swordLevel = 1, earnedIncome = false, power = 0, mossFound = false,
		nextIncomeAt = 0, nextInteractionAt = 0,
	}
	sessions[player] = session
	-- Roblox replaces the Backpack on respawn. Restore tools from ownership only.
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") and sessions[player] == session then
			for id in session.owned do
				issueCollectibleTool(player, session, id, false)
			end
		end
	end)
	player:SetAttribute("BrushUpgradeCost", Config.FirstBrushUpgradeCost)
	player:SetAttribute("IncomeTickInterval", Config.IncomeTickInterval)
	player:SetAttribute("FindCapacity", #order)
	player:SetAttribute("MaxTrainingPower", Tuning.Training.MaxPower)
	publish(player, session)
	assign(player, session)
end

local function permit(player: Player, part: BasePart, prompt: ProximityPrompt): Session?
	local session = sessions[player]
	if not session or not session.plot or not prompt.Enabled or not World.nearby(player, part, USE_DISTANCE) then
		return nil
	end
	local now = workspace:GetServerTimeNow()
	if now < session.nextInteractionAt then
		return nil
	end
	session.nextInteractionAt = now + 0.25
	return session
end

local function replaceDisplay(player: Player, session: Session, plot: Plot, id: string?)
	-- Resolve the replacement before removing the current display.
	local previous = session.displayed
	local replacement = if id then World.showFind(id, plot.pedestal, plot.model, "Display") else nil
	if session.figure then
		session.figure:Destroy()
	end
	session.figure = replacement
	session.displayed = id
	if id then
		local consumed = session.tools[id]
		session.tools[id] = nil
		consumed:Destroy()
	end
	if previous and previous ~= id then
		session.latest = previous
		issueCollectibleTool(player, session, previous, false)
	end
	session.nextIncomeAt = workspace:GetServerTimeNow() + Config.IncomeTickInterval
	publish(player, session)
	if id then
		Presentation.emit(player, "Display", plot.pedestal.Position + Vector3.yAxis * 1.5, finds[id].Biome)
	end
end

local function addPlot(key: string, title: string)
	local model = scene:WaitForChild(key) :: Model
	local pedestal = model:WaitForChild("Display") :: BasePart
	local sign = model:WaitForChild("Sign") :: BasePart
	local plot: Plot = {
		name = title, model = model, pedestal = pedestal, owner = nil,
		label = World.label(sign, title .. " · Available", 1.35),
	}
	table.insert(plots, plot)

	local place = World.prompt(pedestal, "PlaceFind", title, "Place / Swap", USE_DISTANCE, 0)
	place.UIOffset = Vector2.new(-65, 16)
	place.Triggered:Connect(function(player)
		if plot.owner ~= player then
			return
		end
		local session = permit(player, pedestal, place)
		if not session or session.plot ~= plot then
			return
		end
		local character = player.Character
		local equipped = character and character:FindFirstChildOfClass("Tool")
		local id = equipped and equipped:GetAttribute("FindId")
		if not equipped or type(id) ~= "string" or session.tools[id] ~= equipped
			or not session.owned[id] or session.displayed == id then
			player:SetAttribute("ExpeditionMessage", "Equip an owned collectible from your hotbar first.")
			return
		end
		replaceDisplay(player, session, plot, id)
		player:SetAttribute("ExpeditionMessage", finds[id].Name .. " is earning coins.")
	end)

	local remove = World.prompt(pedestal, "RemoveFind", title, "Store", USE_DISTANCE, 0)
	remove.KeyboardKeyCode = Enum.KeyCode.R
	remove.GamepadKeyCode = Enum.KeyCode.ButtonY
	remove.UIOffset = Vector2.new(65, 16)
	remove.Triggered:Connect(function(player)
		if plot.owner ~= player then
			return
		end
		local session = permit(player, pedestal, remove)
		if session and session.plot == plot and session.displayed then
			replaceDisplay(player, session, plot, nil)
			player:SetAttribute("ExpeditionMessage", "Find stored. Plot income paused.")
		end
	end)
end

function Progress.brushDuration(player: Player): number?
	local session = sessions[player]
	if not session or not session.plot then
		return nil
	end
	return if session.brushLevel == 1 then Config.DigDuration else Config.UpgradedDigDuration
end

function Progress.ownsPlot(player: Player, name: string): boolean
	local session = sessions[player]
	return session ~= nil and session.plot ~= nil and session.plot.name == name
end

function Progress.power(player: Player): number
	local session = sessions[player]
	return if session then session.power else 0
end

function Progress.train(player: Player): boolean
	local session = sessions[player]
	if not session or not session.plot or session.power >= Tuning.Training.MaxPower then
		return false
	end
	session.power += 1
	publish(player, session)
	return true
end

function Progress.canEnterUpper(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.mossFound and session.brushLevel >= 2
end

function Progress.grant(player: Player, id: string): boolean?
	local session = sessions[player]
	if not session or not session.plot or not finds[id] then
		return nil
	end
	if session.owned[id] then
		return false
	end
	session.owned[id] = true
	player:SetAttribute("Found_" .. id, true)
	session.count += 1
	session.latest = id
	if finds[id].Biome == "Moss" then
		session.mossFound = true
	end
	publish(player, session)
	issueCollectibleTool(player, session, id, true)
	return true
end

local function payDueIncome(now: number)
	for player, session in sessions do
		local id = session.displayed
		if id and session.plot and now >= session.nextIncomeAt then
			local ticks = math.floor((now - session.nextIncomeAt) / Config.IncomeTickInterval) + 1
			session.nextIncomeAt += ticks * Config.IncomeTickInterval
			local earned = ticks * finds[id].IncomePerTick
			session.coins += earned
			player:SetAttribute("Coins", session.coins)
			if not session.earnedIncome then
				session.earnedIncome = true
				player:SetAttribute("EarnedFirstIncome", true)
			end
			Presentation.emit(player, "Income", session.plot.pedestal.Position + Vector3.yAxis * 2.6,
				"Hub", "+" .. earned, true)
		end
	end
end

function Progress.start()
	if started then
		return
	end
	started = true
	for _, suffix in { "A", "B", "C", "D" } do
		addPlot("Plot" .. suffix, "Plot " .. suffix)
	end

	local counter = scene:WaitForChild("UpgradeCounter") :: BasePart
	local cost = Config.FirstBrushUpgradeCost
	local buy = World.prompt(counter, "BuyBrush", string.format("Brush II · %d coins", cost), "Upgrade", USE_DISTANCE, 0)
	buy.Triggered:Connect(function(player)
		local session = permit(player, counter, buy)
		if not session then
			return
		end
		if session.brushLevel >= 2 then
			player:SetAttribute("ExpeditionMessage", "Brush II is already equipped.")
		elseif session.coins < cost then
			player:SetAttribute("ExpeditionMessage", string.format("Brush II needs %d more coins.", cost - session.coins))
		else
			session.coins -= cost
			session.brushLevel = 2
			publish(player, session)
			Presentation.emit(player, "Upgrade", counter.Position + Vector3.yAxis * 1.5, "Hub", "Brush II")
			player:SetAttribute("ExpeditionMessage", if session.mossFound
				then "Brush II equipped. Upper Ruins digging unlocked."
				else "Brush II equipped. Secure a Moss Terrace find to unlock Upper Ruins.")
		end
	end)

	local forge = scene:WaitForChild("CombatCounter") :: BasePart
	local swordCost = Config.SwordUpgradeCost
	local forgePrompt = World.prompt(forge, "BuySword", string.format("Sword II · %d coins", swordCost), "Upgrade", USE_DISTANCE, 0)
	forgePrompt.KeyboardKeyCode = Enum.KeyCode.R
	forgePrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	forgePrompt.Triggered:Connect(function(player)
		local session = permit(player, forge, forgePrompt)
		if not session then
			return
		end
		if session.swordLevel >= 2 then
			player:SetAttribute("ExpeditionMessage", "Sword II is already equipped.")
		elseif session.coins < swordCost then
			player:SetAttribute("ExpeditionMessage", string.format("Sword II needs %d more coins.", swordCost - session.coins))
		else
			session.coins -= swordCost
			session.swordLevel = 2
			publish(player, session)
			Presentation.emit(player, "Upgrade", forge.Position + Vector3.yAxis * 1.5, "Hub", "Sword II")
			player:SetAttribute("ExpeditionMessage", string.format("Sword II equipped. Sword stat: %d.", swordStat(session)))
		end
	end)

	Players.PlayerAdded:Connect(beginSession)
	for _, player in Players:GetPlayers() do
		beginSession(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if not session then
			return
		end
		sessions[player] = nil
		for _, tool in session.tools do tool:Destroy() end
		if session.figure then
			session.figure:Destroy()
		end
		local plot = session.plot
		if plot then
			plot.owner = nil
			plot.label.Text = plot.name .. " · Available"
			for _, candidate in Players:GetPlayers() do
				local waiting = sessions[candidate]
				if waiting and not waiting.plot then
					assign(candidate, waiting)
					break
				end
			end
		end
	end)

	local nextSweep = 0
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		if now < nextSweep then
			return
		end
		nextSweep = now + 0.2
		payDueIncome(now)
	end)
end

return Progress
