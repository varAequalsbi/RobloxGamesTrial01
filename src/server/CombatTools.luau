--!strict
local Players = game:GetService("Players")
local Models = require(script.Parent.CombatModels)
local Config = require(script.Parent.PrototypeConfig)
local gun, bow = Config.Gun, Config.Bow
local Weapons = {}
type Loadout = {
	tools: {[string]: Tool}, ammo: number, reloadEnd: number, gunReady: number, bowReady: number, draw: number?,
}
local states: {[Player]: Loadout} = {}
type Arrow = {releaseDistance: number, damage: number, model: Model, tip: Vector3, direction: Vector3, remaining: number, last: number}
local arrows: {[Model]: {Arrow}} = {}

local function publish(state: Loadout)
	local tool = state.tools.Gun
	tool:SetAttribute("Ammo", state.ammo)
	tool:SetAttribute("Capacity", gun.Capacity)
	tool:SetAttribute("ReloadEnd", state.reloadEnd)
end

local function join(player: Player)
	if states[player] then return end
	local state: Loadout = {tools = {}, ammo = gun.Capacity, reloadEnd = 0, gunReady = 0, bowReady = 0, draw = nil}
	states[player] = state
	local function supply(pack: Instance)
		if not pack:IsA("Backpack") or pack.Parent ~= player or states[player] ~= state then return end
		for _, kind in {"Sword","Gun","Bow"} do
			local old = state.tools[kind]
			if old and (old.Parent == pack or (player.Character and old.Parent == player.Character)) then continue end
			if old then old:Destroy() end
			local tool = Models.tool(kind, player:GetAttribute("SwordLevel") == 2)
			state.tools[kind] = tool
			if kind == "Gun" then publish(state) end
			if kind == "Bow" then
				tool:SetAttribute("ChargeTime",bow.ChargeTime)
				tool.Unequipped:Connect(function() state.draw = nil end)
			end
			tool.Parent = pack
		end
	end
	player.ChildAdded:Connect(supply)
	local pack = player:FindFirstChildOfClass("Backpack")
	if pack then supply(pack) end
end

function Weapons.start()
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(p) states[p] = nil end)
	for _, p in Players:GetPlayers() do join(p) end
end

function Weapons.equipped(player: Player, tool: any): string?
	local state = states[player]
	if not state or not player.Character or typeof(tool) ~= "Instance" or not tool:IsA("Tool")
		or tool.Parent ~= player.Character then return nil end
	for kind, issued in state.tools do
		if issued == tool then return kind end
	end
	return nil
end

local function reload(player: Player, state: Loadout, now: number)
	if state.reloadEnd > 0 or state.ammo >= gun.Capacity then return end
	state.reloadEnd = now + gun.Reload
	publish(state)
	-- The deadline belongs to the player, independent of the equipped Tool.
	local function complete()
		if states[player] ~= state then return end
		local left = state.reloadEnd - workspace:GetServerTimeNow()
		if left > 0 then task.delay(left,complete) return end
		state.reloadEnd = 0
		state.ammo = gun.Capacity
		publish(state)
	end
	task.delay(gun.Reload,complete)
end

function Weapons.reload(player: Player, tool: any)
	if Weapons.equipped(player,tool) ~= "Gun" then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then reload(player,states[player],workspace:GetServerTimeNow()) end
end

local function cast(start: Vector3, delta: Vector3): RaycastResult?
	local ignore: {Instance} = {}
	for _, p in Players:GetPlayers() do
		if p.Character then table.insert(ignore,p.Character) end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignore
	params.FilterType = Enum.RaycastFilterType.Exclude
	return workspace:Raycast(start,delta,params)
end

function Weapons.draw(player: Player, now: number)
	local state = states[player]
	if not state.draw then state.draw = now end
end

function Weapons.cancelDraw(player: Player)
	local state = states[player]
	if state then state.draw = nil end
end

function Weapons.aiming(player: Player, guardian: Model): boolean
	local list = arrows[guardian]
	return states[player].draw ~= nil or (list ~= nil and #list > 0)
end

function Weapons.fire(player: Player, kind: string, guardian: Model, origin: Vector3, aim: any, now: number, guardianRoot: Vector3?): Vector3?
	local state = states[player]
	local started = state.draw
	if kind == "Bow" then
		state.draw = nil
		if not started or now < state.bowReady then return nil end
	end
	if typeof(aim) ~= "Vector3" then return nil end
	local offset = aim - origin
	if not (offset.Magnitude > 0.01 and offset.Magnitude < 1e6) then return nil end
	local direction = offset.Unit
	if kind == "Gun" then
		if now < state.gunReady or state.reloadEnd > 0 or state.ammo <= 0 then return nil end
		state.gunReady = now + gun.Cooldown
		state.ammo -= 1
		if state.ammo == 0 then reload(player,state,now) else publish(state) end
		local result = cast(origin,direction * gun.Range)
		Models.flash(origin,if result then result.Position else origin + direction * gun.Range)
		if result and result.Instance:IsDescendantOf(guardian) then return result.Position end
	elseif kind == "Bow" and started and guardianRoot then
		local releaseDistance = (origin - guardianRoot).Magnitude
		local charge = math.clamp((now - started) / bow.ChargeTime, 0, 1)
		local damage = math.round(bow.Damage + (bow.FullDamage - bow.Damage) * charge)
		state.tools.Bow:SetAttribute("ReadyAt", now + bow.Cooldown)
		state.bowReady = now + bow.Cooldown
		local model = Models.arrow()
		model:PivotTo(CFrame.lookAt(origin,origin + direction))
		model.Parent = workspace
		local list = arrows[guardian] or {}
		arrows[guardian] = list
		table.insert(list,{releaseDistance=releaseDistance, damage=damage, model=model, tip=origin, direction=direction, remaining=bow.Range, last=now})
	end
	return nil
end

function Weapons.step(guardian: Model, now: number, hit: (Vector3, number, number) -> ())
	local list = arrows[guardian]
	if not list then return end
	for i = #list,1,-1 do
		local a = list[i]
		local distance = math.min(a.remaining,(now-a.last)*bow.Speed)
		if distance <= 0 then continue end
		local delta = a.direction*distance
		local result = cast(a.tip,delta)
		a.remaining -= distance
		if result or a.remaining <= 0 then
			table.remove(list,i)
			a.model:Destroy()
			if result and result.Instance:IsDescendantOf(guardian) then hit(result.Position, a.damage, a.releaseDistance) end
		else
			a.last = now
			a.tip += delta
			a.model:PivotTo(CFrame.lookAt(a.tip,a.tip+a.direction))
		end
	end
end

function Weapons.clear(guardian: Model)
	local list = arrows[guardian]
	if list then
		for _, a in list do a.model:Destroy() end
		arrows[guardian] = nil
	end
end
return Weapons