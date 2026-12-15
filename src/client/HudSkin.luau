--!strict

local Skin = {}

function Skin.card(frame: GuiObject, accent: Color3, radius: number)
	frame.BackgroundColor3 = Color3.fromRGB(21, 31, 47)
	frame.BackgroundTransparency = 0.09
	local corners = Instance.new("UICorner")
	corners.CornerRadius = UDim.new(0, radius)
	corners.Parent = frame
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Color = accent
	outline.Transparency = 0.69
	outline.Thickness = 1
	outline.Parent = frame
end

function Skin.meter(frame: Frame, radius: number)
	local corners = Instance.new("UICorner")
	corners.CornerRadius = UDim.new(0, radius)
	corners.Parent = frame
end

return Skin
