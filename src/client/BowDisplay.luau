--!strict
local tags = game:GetService("CollectionService")
local BowDisplay = {}

function BowDisplay.create(gui: ScreenGui)
	local meter = Instance.new("Frame")
	meter.Name = "BowCharge"
	meter.AnchorPoint = Vector2.new(0.5,1)
	meter.Position = UDim2.new(0.5,0,1,-126)
	meter.Size = UDim2.fromOffset(206,25)
	meter.BackgroundColor3 = Color3.fromRGB(26,30,46)
	meter.Visible = false
	meter.Parent = gui
	Instance.new("UICorner",meter)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Parent = meter
	Instance.new("UICorner",fill)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1,1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextColor3 = Color3.new(1,1,1)
	label.TextStrokeTransparency = 0.2
	label.Parent = meter

	local spot = Instance.new("BillboardGui")
	spot.Name = "BowSpot"
	spot.AlwaysOnTop = true
	spot.ClipsDescendants = false
	spot.Enabled = false
	spot.Parent = gui.Parent
	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromScale(1,1)
	ring.BackgroundColor3 = Color3.fromRGB(255,56,118)
	ring.BackgroundTransparency = 0.74
	ring.Parent = spot
	Instance.new("UICorner",ring).CornerRadius = UDim.new(1,0)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(255,241,137)
	stroke.Parent = ring
	local halo = Instance.new("Frame")
	halo.Name = "FullBonus"
	halo.BackgroundTransparency = 1
	halo.Size = UDim2.new(1,10,1,10)
	halo.Position = UDim2.fromOffset(-5,-5)
	halo.Parent = ring
	Instance.new("UICorner",halo).CornerRadius = UDim.new(1,0)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 2
	edge.Color = Color3.fromRGB(76,255,219)
	edge.Parent = halo
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromScale(0.16,0.16)
	dot.Position = UDim2.fromScale(0.42,0.42)
	dot.BackgroundColor3 = Color3.new(1,1,1)
	dot.Parent = ring
	Instance.new("UICorner",dot).CornerRadius = UDim.new(1,0)
	gui.Destroying:Connect(function() spot:Destroy() end)

	return function(tool: Tool?, draw: number?)
		meter.Visible = tool ~= nil
		if not tool then spot.Enabled = false return end
		local charge = if draw then math.clamp((os.clock()-draw)/(tool:GetAttribute("ChargeTime") or 1),0,1) else 0
		local left = (tool:GetAttribute("ReadyAt") or 0) - workspace:GetServerTimeNow()
		fill.Size = UDim2.fromScale(charge,1)
		fill.BackgroundColor3 = if charge >= 1 then Color3.fromRGB(19,165,127) else Color3.fromRGB(205,126,35)
		local text = if charge >= 1 then "FULL" elseif draw then string.format("%d%%",math.floor(charge*100)) else "Hold to charge"
		label.Text = if left > 0 then string.format("%s  /  %.1fs",text,left) else text
		-- The server allows one encounter and tags only its active weak-spot part.
		local anchor = tags:GetTagged("DigBowAnchor")[1]
		local guardian = if anchor then anchor.Parent else nil
		local center = if anchor then anchor:GetAttribute("BowSpot") else nil
		if not anchor or not anchor:IsA("BasePart") or typeof(center) ~= "Vector3" then
			spot.Enabled = false
			return
		end
		local diameter = 2 * (anchor:GetAttribute("BowRadius") or 0)
		local character = game:GetService("Players").LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local pivot = guardian and guardian:GetAttribute("BowRoot")
		halo.Visible = false
		if root and root:IsA("BasePart") and typeof(pivot) == "Vector3" then
			local distance = (root.Position + Vector3.yAxis - pivot).Magnitude
			halo.Visible = distance >= (anchor:GetAttribute("BowFullBonus") or math.huge)
				and distance <= (anchor:GetAttribute("BowRange") or 0)
		end
		spot.Adornee = anchor
		spot.Size = UDim2.fromScale(diameter,diameter)
		spot.StudsOffsetWorldSpace = anchor.CFrame:VectorToWorldSpace(center)
		spot.Enabled = true
	end
end

return BowDisplay