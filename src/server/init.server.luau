--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function publish(status: string, detail: string)
	ReplicatedStorage:SetAttribute("PrototypeDetail", detail)
	ReplicatedStorage:SetAttribute("PrototypeStatus", status)
end

local function mapped(parent: Instance, name: string, className: string): Instance
	local match: Instance? = nil
	for _, child in parent:GetChildren() do
		if child.Name == name then
			if match then
				error(string.format("Duplicate %s in %s. Open the clean build.", name, parent:GetFullName()), 0)
			end
			match = child
		end
	end
	if not match or not match:IsA(className) then
		error(string.format("Missing %s.%s (%s). Open the clean build.", parent:GetFullName(), name, className), 0)
	end
	return match
end

local function startMechanics()
	local config = require(mapped(script, "PrototypeConfig", "ModuleScript") :: ModuleScript)
	for _, guardian in config.Guardians do
		local model: Instance = workspace
		for _, name in guardian.Path do
			model = mapped(model, name, "Model")
		end
		mapped(model, guardian.Floor, "BasePart")
		mapped(model, guardian.Spawn, "BasePart")
	end
	local scene = mapped(workspace, "PrototypeExpedition", "Model")
	local ruins = mapped(scene, "UpperRuinsRoute", "Model")
	local shared = mapped(ReplicatedStorage, "Shared", "Folder")
	local sites = require(mapped(shared, "ExpeditionSites", "ModuleScript") :: ModuleScript)
	local finds = mapped(script, "ExpeditionFinds", "Folder")
	for _, site in sites do
		mapped(mapped(if site.Arena == "Upper" then ruins else scene, site.Name, "Model"), "Gravel", "BasePart")
		mapped(finds, site.Find, "Model")
	end
	for _, suffix in { "A", "B", "C", "D" } do
		local plot = mapped(scene, "Plot" .. suffix, "Model")
		mapped(plot, "Display", "BasePart")
		mapped(plot, "Sign", "BasePart")
		mapped(scene, "TrainingPad" .. suffix, "BasePart")
	end
	mapped(scene, "UpgradeCounter", "BasePart")
	mapped(scene, "CombatCounter", "BasePart")
	mapped(shared, "CombatAction", "RemoteEvent")
	mapped(shared, "CombatFeedback", "RemoteEvent")
	mapped(shared, "CombatTimeline", "ModuleScript")
	mapped(shared, "TrainingAction", "RemoteEvent")
	mapped(shared, "PresentationCue", "RemoteEvent")
	for _, name in { "ArenaEncounter", "ExpeditionProgress", "Expedition", "ExpeditionWorld", "GuardianVisual", "BasicMelee", "CombatTools", "CombatModels", "Training", "PresentationSignals" } do
		mapped(script, name, "ModuleScript")
	end

	local ArenaEncounter = require(script.ArenaEncounter)
	local ExpeditionProgress = require(script.ExpeditionProgress)
	local Expedition = require(script.Expedition)
	ExpeditionProgress.start()
	ArenaEncounter.start(Expedition.fightFinished)
	Expedition.start()
	require(script.Training).start()
end

publish("Starting", "Checking the dig site, hub plots, and collectible models.")
local ok, reason = pcall(startMechanics)
if ok then
	publish("Ready", "Expeditions, training, and upgrades are online.")
else
	local message = tostring(reason)
	warn("[Prototype startup] " .. message)
	publish("Blocked", message)
end
