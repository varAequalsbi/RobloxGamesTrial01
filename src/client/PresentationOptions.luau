--!strict

local Players = game:GetService("Players")

local Settings = require(script.Parent.PresentationSettings)
local Effects = require(script.Parent.ExpeditionEffects)
local Skin = require(script.Parent.HudSkin)
local Options = {}
local started = false

function Options.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "ExpeditionOptions"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")

	local function button(parent: Instance, name: string, at: UDim2, size: UDim2): TextButton
		local row = Instance.new("TextButton")
		row.Name = name
		row.Position = at
		row.Size = size
		row.Font = Enum.Font.GothamMedium
		row.TextSize = 14
		row.TextColor3 = Color3.fromRGB(240, 247, 255)
		row.Parent = parent
		Skin.card(row, Color3.fromRGB(122, 197, 231), 9)
		return row
	end

	local toggle = button(gui, "SettingsToggle", UDim2.new(0, 12, 1, -143), UDim2.fromOffset(90, 34))
	toggle.Text = "FX settings"
	local panel = Instance.new("Frame")
	panel.Name = "Settings"
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.new(0, 12, 1, -150)
	panel.Size = UDim2.fromOffset(214, 124)
	panel.Visible = false
	panel.Parent = gui
	Skin.card(panel, Color3.fromRGB(125, 198, 233), 12)

	local function option(index: number, caption: string, get: () -> boolean, set: (boolean) -> ())
		local row = button(panel, caption, UDim2.fromOffset(8, 7 + (index - 1) * 37), UDim2.new(1, -16, 0, 33))
		local function refresh()
			local enabled = get()
			row.Text = string.format("%s   %s", caption, if enabled then "ON" else "OFF")
			row.TextColor3 = if enabled then Color3.fromRGB(163, 244, 216) else Color3.fromRGB(223, 232, 245)
		end
		row.Activated:Connect(function()
			set(not get())
			refresh()
		end)
		refresh()
	end
	option(1, "Sound", function() return Settings.Audio end, Effects.setAudio)
	option(2, "Camera shake", function() return Settings.CameraShake end, function(value) Settings.CameraShake = value end)
	option(3, "Reduced effects", function() return Settings.ReducedEffects end, Effects.setReduced)

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
		toggle.Text = if panel.Visible then "Close" else "FX settings"
	end)
	local function refresh()
		local hide = player:GetAttribute("CombatState") == "Active" or player:GetAttribute("TrainingMode") == "Active"
		toggle.Visible = not hide
		if hide then
			panel.Visible = false
			toggle.Text = "FX settings"
		end
	end
	player:GetAttributeChangedSignal("CombatState"):Connect(refresh)
	player:GetAttributeChangedSignal("TrainingMode"):Connect(refresh)
	refresh()
end

return Options
