--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Status = require(script.MechanicsStatus)

Status.start()
local starting = false
local function tryStart()
	if starting or ReplicatedStorage:GetAttribute("PrototypeStatus") ~= "Ready" then
		return
	end
	starting = true
	local finished = false
	task.delay(9, function()
		if not finished then
			Status.clientBlocked("Client controls did not finish loading. Open the clean build.")
		end
	end)
	local ok, reason = pcall(function()
		for _, name in { "CombatController", "CombatPresentation", "ExpeditionController", "MechanicsStatus",
			"ExpeditionEffects", "PresentationOptions", "PresentationSettings", "DisplayAnimation", "TouchActions", "HudSkin" } do
			local count = 0
			for _, child in script:GetChildren() do
				if child.Name == name and child:IsA("ModuleScript") then
					count += 1
				end
			end
			assert(count == 1, string.format("Expected one client module named %s, found %d.", name, count))
		end
		require(script.CombatController).start()
		require(script.ExpeditionController).start()
		require(script.DisplayAnimation).start()
		require(script.PresentationOptions).start()
	end)
	finished = true
	if ok then
		Status.clientReady()
	else
		warn("[Prototype client] " .. tostring(reason))
		Status.clientBlocked(tostring(reason))
	end
end

ReplicatedStorage:GetAttributeChangedSignal("PrototypeStatus"):Connect(tryStart)
task.spawn(tryStart)
