--!strict

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Settings = require(script.Parent.PresentationSettings)
local Effects = {}

type Palette = { bright: Color3, dark: Color3, accent: Color3 }
local palettes: { [string]: Palette } = {
	Moss = { bright = Color3.fromRGB(186, 251, 153), dark = Color3.fromRGB(112, 87, 48), accent = Color3.fromRGB(255, 189, 101) },
	Upper = { bright = Color3.fromRGB(119, 227, 255), dark = Color3.fromRGB(97, 117, 197), accent = Color3.fromRGB(227, 166, 255) },
	Hub = { bright = Color3.fromRGB(255, 221, 141), dark = Color3.fromRGB(94, 132, 124), accent = Color3.fromRGB(127, 244, 201) },
}

type Recipe = { count: number, spread: number, lift: number, duration: number, ring: number, kick: number }
local recipes: { [string]: Recipe } = {
	Gravel = { count = 7, spread = 5, lift = 5, duration = 0.42, ring = 0, kick = 0 },
	Discovery = { count = 24, spread = 7, lift = 11, duration = 0.85, ring = 6, kick = 0.08 },
	Awaken = { count = 15, spread = 7, lift = 8, duration = 0.72, ring = 6, kick = 0.09 },
	Weak = { count = 19, spread = 7, lift = 8, duration = 0.46, ring = 4, kick = 0.13 },
	Crit = { count = 24, spread = 13, lift = 9, duration = 0.48, ring = 5, kick = 0.21 },
	Hit = { count = 13, spread = 10, lift = 6, duration = 0.37, ring = 0, kick = 0.14 },
	Hurt = { count = 8, spread = 6, lift = 5, duration = 0.38, ring = 0, kick = 0.18 },
	Dodge = { count = 9, spread = 6, lift = 2, duration = 0.29, ring = 0, kick = 0 },
	CloseImpact = { count = 13, spread = 9, lift = 7, duration = 0.54, ring = 4, kick = 0.14 },
	AreaImpact = { count = 19, spread = 12, lift = 9, duration = 0.67, ring = 12, kick = 0.24 },
	Core = { count = 4, spread = 3, lift = 3, duration = 0.45, ring = 0, kick = 0 },
	Victory = { count = 23, spread = 10, lift = 10, duration = 0.74, ring = 6, kick = 0.16 },
	Claim = { count = 21, spread = 7, lift = 10, duration = 0.89, ring = 5, kick = 0 },
	Display = { count = 12, spread = 4, lift = 7, duration = 0.61, ring = 3, kick = 0 },
	Income = { count = 3, spread = 2, lift = 3, duration = 0.47, ring = 0, kick = 0 },
	Upgrade = { count = 18, spread = 6, lift = 8, duration = 0.69, ring = 4, kick = 0 },
	Power = { count = 6, spread = 4, lift = 4, duration = 0.45, ring = 0, kick = 0 },
}

type Cue = { asset: string, speed: number, volume: number, delay: number? }
local cues: { [string]: { Cue } } = {
	Gravel = { { asset = "action_footsteps_plastic.mp3", speed = 1.23, volume = 0.20 } },
	Slash = { { asset = "rbxassetid://96667910", speed = 1.12, volume = 0.32 },
		{ asset = "action_jump.mp3", speed = 1.55, volume = 0.09 } },
	Warning = { { asset = "bass.wav", speed = 0.74, volume = 0.19 } },
	Awaken = { { asset = "bass.wav", speed = 0.63, volume = 0.25 },
		{ asset = "switch.wav", speed = 0.68, volume = 0.14, delay = 0.13 } },
	Weak = { { asset = "snap.wav", speed = 1.55, volume = 0.4 },
		{ asset = "snap.wav", speed = 0.74, volume = 0.3, delay = 0.09 } },
	Crit = { { asset = "snap.wav", speed = 1.25, volume = 0.4 } },
	Hit = { { asset = "snap.wav", speed = 0.91, volume = 0.31 },
		{ asset = "action_land.mp3", speed = 1.17, volume = 0.23 } },
	Hurt = { { asset = "action_land.mp3", speed = 0.86, volume = 0.31 } },
	CloseImpact = { { asset = "action_land.mp3", speed = 0.75, volume = 0.30 } },
	AreaImpact = { { asset = "bass.wav", speed = 0.58, volume = 0.3 },
		{ asset = "impact_water.mp3", speed = 0.88, volume = 0.19 } },
	Core = { { asset = "electronicpingshort.wav", speed = 0.78, volume = 0.14 } },
	Dodge = { { asset = "action_jump.mp3", speed = 1.3, volume = 0.21 } },
	Discovery = { { asset = "electronicpingshort.wav", speed = 0.91, volume = 0.29 },
		{ asset = "ping.wav", speed = 1.2, volume = 0.25, delay = 0.13 } },
	Victory = { { asset = "bass.wav", speed = 1.07, volume = 0.2 } },
	Claim = { { asset = "ping.wav", speed = 1.01, volume = 0.3 },
		{ asset = "ping.wav", speed = 1.5, volume = 0.3, delay = 0.12 } },
	Display = { { asset = "button.wav", speed = 1.09, volume = 0.18 },
		{ asset = "ping.wav", speed = 1.3, volume = 0.16, delay = 0.07 } },
	Income = { { asset = "ping.wav", speed = 1.38, volume = 0.06 } },
	Upgrade = { { asset = "switch.wav", speed = 1.28, volume = 0.18 },
		{ asset = "electronicpingshort.wav", speed = 1.16, volume = 0.26, delay = 0.10 },
		{ asset = "ping.wav", speed = 1.4, volume = 0.25, delay = 0.2 } },
	Power = { { asset = "snap.wav", speed = 1.3, volume = 0.17 },
		{ asset = "ping.wav", speed = 1.13, volume = 0.15 } },
}

local function part(parent: Instance, position: Vector3, color: Color3): Part
	local piece = Instance.new("Part")
	piece.Name = "Effect"
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanTouch = false
	piece.CanQuery = false
	piece.CastShadow = false
	piece.Material = Enum.Material.Neon
	piece.Color = color
	piece.CFrame = CFrame.new(position)
	piece.Parent = parent
	return piece
end

type Particle = { part: Part, origin: Vector3, velocity: Vector3, size: Vector3, age: number, duration: number, gravity: number }
type Ring = { holder: Folder, pieces: { Part }, origin: Vector3, size: number, age: number, duration: number }
local particles: { Particle } = {}
local rings: { Ring } = {}
local audioCount = 0
local textCount = 0
local lightCount = 0
local random = Random.new()
local root: Folder? = nil
local kick = 0
local adjusted: Camera? = nil
local lastBase: CFrame? = nil
local lastApplied: CFrame? = nil
local ambience: { { anchor: BasePart, emitter: ParticleEmitter } } = {}

local function addMotes(keys: { string }, theme: string)
	local node: Instance? = workspace
	for _, key in keys do
		local parent = node
		node = if parent then parent:WaitForChild(key, 3) else nil
	end
	if not node or not node:IsA("BasePart") then
		return
	end
	local palette = palettes[theme]
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BiomeMotes"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(palette.accent, palette.bright)
	emitter.LightInfluence = 0.2
	emitter.LightEmission = 0.45
	emitter.Lifetime = NumberRange.new(1.8, 2.8)
	emitter.Speed = NumberRange.new(0.2, 0.75)
	emitter.Acceleration = Vector3.new(0.4, 0.12, -0.15)
	emitter.SpreadAngle = Vector2.new(55, 55)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.35, 0.22), NumberSequenceKeypoint.new(1, 0.1),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.34), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rate = 0
	emitter.Parent = node
	table.insert(ambience, { anchor = node, emitter = emitter })
end

local function playSound(parent: Folder, event: string, position: Vector3, theme: string, primary: boolean)
	local sequence = cues[event]
	if not Settings.Audio or not sequence then
		return
	end
	for _, cue in sequence do
		local function playNote()
			if not Settings.Audio or audioCount >= 12 or not parent.Parent then
				return
			end
			audioCount += 1
			local carrier = part(parent, position, Color3.new())
			carrier.Transparency = 1
			local sound = Instance.new("Sound")
			sound.SoundId = if cue.asset:find("rbxasset", 1, true) then cue.asset else "rbxasset://sounds/" .. cue.asset
			sound.Volume = cue.volume * (if primary then 1 else 0.36)
			sound.PlaybackSpeed = cue.speed * (if theme == "Upper" then 1.16 else 1)
			sound.RollOffMaxDistance = 62
			sound.RollOffMinDistance = 9
			sound.Parent = carrier
			carrier.Destroying:Once(function()
				audioCount -= 1
			end)
			sound.Ended:Once(function()
				carrier:Destroy()
			end)
			sound:Play()
			Debris:AddItem(carrier, 2.5)
		end
		if cue.delay then
			task.delay(cue.delay, playNote)
		else
			playNote()
		end
	end
end

local function floatingText(parent: Folder, event: string, position: Vector3, text: string, color: Color3)
	if textCount >= 8 then
		return
	end
	textCount += 1
	local carrier = part(parent, position + Vector3.yAxis * 0.8, color)
	carrier.Transparency = 1
	carrier.Destroying:Once(function()
		textCount -= 1
	end)
	local gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = if event == "Claim" then 100 else 54
	gui.Size = UDim2.fromOffset(if event == "Claim" then 230 else 125, 35)
	gui.Parent = carrier
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextSize = if event == "Crit" or event == "Weak" then 26 elseif event == "Claim" then 18 else 20
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(22, 25, 36)
	label.TextStrokeTransparency = 0.28
	label.Parent = gui
	local duration = if event == "Claim" then 1.15 else 0.65
	TweenService:Create(carrier, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = carrier.Position + Vector3.yAxis * 2.1,
	}):Play()
	task.delay(duration * 0.48, function()
		if label.Parent then
			TweenService:Create(label, TweenInfo.new(duration * 0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	Debris:AddItem(carrier, duration + 0.1)
end

function Effects.start()
	if root then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ExpeditionEffects"
	folder.Parent = workspace
	root = folder
	task.spawn(addMotes, { "PrototypeExpedition", "HubFinishes", "HubAmbience" }, "Hub")
	task.spawn(addMotes, { "PrototypeArena", "TerraceFinishes", "MossAmbience" }, "Moss")
	task.spawn(addMotes, { "PrototypeExpedition", "UpperRuinsRoute", "FrostFinishes", "UpperAmbience" }, "Upper")

	RunService:BindToRenderStep("ExpeditionShakeRestore", Enum.RenderPriority.Camera.Value - 1, function()
		local base = lastBase
		if adjusted and base and adjusted.CFrame == lastApplied then
			adjusted.CFrame = base
		end
		adjusted = nil
		lastApplied = nil
	end)
	RunService:BindToRenderStep("ExpeditionShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		kick *= math.exp(-math.min(dt, 0.1) * 14)
		if not camera or camera.CameraType ~= Enum.CameraType.Custom or not Settings.CameraShake or Settings.ReducedEffects or kick < 0.006 then
			return
		end
		local time = os.clock() * 54
		local base = camera.CFrame
		local shaken = base * CFrame.new(math.sin(time) * kick * 0.55, math.cos(time * 1.2) * kick, 0)
			* CFrame.Angles(0, 0, math.sin(time * 0.51) * kick * 0.025)
		adjusted, lastBase = camera, base
		camera.CFrame = shaken
		lastApplied = shaken
	end)

	local nextAmbienceCheck = 0
	RunService.PreRender:Connect(function(dt)
		local now = os.clock()
		if now >= nextAmbienceCheck then
			nextAmbienceCheck = now + 0.2
			local camera = workspace.CurrentCamera
			for _, node in ambience do
				local nearby = camera and (camera.CFrame.Position - node.anchor.Position).Magnitude < 57
				local rate = if nearby and not Settings.ReducedEffects then 4 else 0
				if node.emitter.Rate ~= rate then
					node.emitter.Rate = rate
					if rate == 0 and Settings.ReducedEffects then node.emitter:Clear() end
				end
			end
		end
		for index = #particles, 1, -1 do
			local p = particles[index]
			p.age += dt
			local alpha = p.age / p.duration
			if alpha >= 1 then
				p.part:Destroy()
				table.remove(particles, index)
			else
				local velocity = p.velocity - Vector3.yAxis * (p.gravity * p.age)
				local at = p.origin + p.velocity * p.age - Vector3.yAxis * (0.5 * p.gravity * p.age ^ 2)
				p.part.CFrame = if velocity.Magnitude > 0.01 then CFrame.lookAt(at, at + velocity) else CFrame.new(at)
				p.part.Transparency = math.clamp((alpha - 0.2) / 0.8, 0.08, 1)
				p.part.Size = p.size * (1 - 0.62 * alpha)
			end
		end
		for index = #rings, 1, -1 do
			local wave = rings[index]
			wave.age += dt
			local alpha = wave.age / wave.duration
			if alpha >= 1 then
				wave.holder:Destroy()
				table.remove(rings, index)
			else
				local radius = wave.size * (0.15 + 0.85 * (1 - (1 - alpha) ^ 2))
				for point, piece in wave.pieces do
					local angle = math.pi * 2 * point / #wave.pieces
					local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
					local at = wave.origin + outward * radius
					piece.CFrame = CFrame.lookAt(at, at + outward)
					piece.Size = Vector3.new(radius * 0.43, 0.07, 0.09 + 0.14 * (1 - alpha))
					piece.Transparency = 0.25 + 0.75 * alpha
				end
			end
		end
	end)
end

function Effects.setAudio(enabled: boolean)
	Settings.Audio = enabled
	local parent = root
	if not enabled and parent then
		for _, child in parent:GetChildren() do
			if child:FindFirstChildOfClass("Sound") then
				child:Destroy()
			end
		end
	end
end

function Effects.setReduced(enabled: boolean)
	Settings.ReducedEffects = enabled
	local bloom = Lighting:FindFirstChild("CrystalBloom")
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Enabled = not enabled
	end
end

function Effects.play(event: string, position: Vector3, theme: string, primary: boolean, text: string?)
	local parent = root
	local camera = workspace.CurrentCamera
	if not parent or not camera then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	if distance > (if primary then 105 else 66) then
		return
	end
	local reduced = Settings.ReducedEffects
	local palette = palettes[theme] or palettes.Hub
	local recipe = recipes[event]
	playSound(parent, event, position, theme, primary)
	if not recipe then
		return
	end
	local highlight = if event == "Weak" then Color3.fromRGB(255, 225, 105) elseif event == "Crit" then Color3.fromRGB(255, 208, 55) elseif event == "Hurt" then Color3.fromRGB(255, 149, 144) else palette.bright
	if text and primary then
		floatingText(parent, event, position, text, highlight)
	end
	if primary and not reduced and Settings.CameraShake then
		kick = math.max(kick, recipe.kick)
	end
	if primary and not reduced and lightCount < 4 and (event == "Discovery" or event == "Claim" or event == "Upgrade" or event == "Victory") then
		lightCount += 1
		local carrier = part(parent, position + Vector3.yAxis * 1.2, highlight)
		carrier.Transparency = 1
		local light = Instance.new("PointLight")
		light.Color = highlight
		light.Range = 16
		light.Brightness = 1.9
		light.Parent = carrier
		carrier.Destroying:Once(function() lightCount -= 1 end)
		TweenService:Create(light, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
		Debris:AddItem(carrier, 0.62)
	end
	local detail = if reduced then 0.24 elseif not primary or distance > 50 then 0.42 else 1
	local count = math.min(72 - #particles, math.max(1, math.floor(recipe.count * detail)))
	for index = 1, count do
		local angle = 2 * math.pi * (index + random:NextNumber(-0.25, 0.25)) / count
		local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local brightness = if event == "Gravel" and index % 3 ~= 0 then palette.dark
			elseif index % 3 == 0 then palette.accent else highlight
		local origin = position + outward * random:NextNumber(0.15, 0.55)
		local piece = part(parent, origin, brightness)
		local size = if event == "Gravel" then Vector3.new(0.25, 0.23, 0.35)
			else Vector3.new(0.10, 0.10, random:NextNumber(0.32, 0.95))
		piece.Size = size
		if event == "Gravel" then
			piece.Material = Enum.Material.Slate
		end
		table.insert(particles, {
			part = piece, origin = origin, velocity = outward * recipe.spread * random:NextNumber(0.58, 1.15)
				+ Vector3.yAxis * recipe.lift * random:NextNumber(0.6, 1.14),
			size = size, age = 0, duration = recipe.duration * random:NextNumber(0.77, 1),
			gravity = if event == "Gravel" then 26 else 10,
		})
	end
	if recipe.ring > 0 and not reduced and distance <= 70 and #rings < 3 then
		local holder = Instance.new("Folder")
		holder.Name = "Ring"
		holder.Parent = parent
		local pieces = {}
		for _ = 1, if primary then 14 else 8 do
			local segment = part(holder, position, highlight)
			segment.Transparency = 1
			table.insert(pieces, segment)
		end
		table.insert(rings, { holder = holder, pieces = pieces, origin = position,
			size = recipe.ring, age = 0, duration = recipe.duration * 0.82 })
	end
end

return Effects
