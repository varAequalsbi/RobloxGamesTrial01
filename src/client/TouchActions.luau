--!strict

local UserInputService = game:GetService("UserInputService")
local TouchActions = {}

function TouchActions.create(gui: ScreenGui, text: string, offsetX: number, color: Color3, onPress: () -> ())
	local button = Instance.new("TextButton")
	button.Name = text
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -offsetX, 1, -112)
	button.Size = UDim2.fromOffset(70, 55)
	button.BackgroundColor3 = Color3.fromRGB(21, 32, 46)
	button.BackgroundTransparency = 0.08
	button.TextColor3 = color
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.Text = text
	button.Visible = false
	button.Parent = gui
	local radius = Instance.new("UICorner")
	radius.CornerRadius = UDim.new(0, 15)
	radius.Parent = button
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = color
	edge.Thickness = 1.35
	edge.Transparency = 0.22
	edge.Parent = button
	button.Activated:Connect(onPress)

	local wanted = false
	local function refresh()
		button.Visible = wanted and UserInputService.TouchEnabled
			and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	return function(enabled: boolean)
		wanted = enabled
		refresh()
	end
end

return TouchActions
