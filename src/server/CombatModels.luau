--!strict
local Models = {}
local V, C, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local gold, mint, ink = rgb(255,184,79), rgb(79,255,228), rgb(43,38,74)
local neon, metal = Enum.Material.Neon, Enum.Material.Metal

local function piece(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, handle: Part?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Color, p.Material = color, material
	p.Massless, p.Anchored = true, false
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Parent = parent
	if handle then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = handle, p, p
	end
	return p
end

function Models.tool(kind: string, upgraded: boolean): Tool
	local tool = Instance.new("Tool")
	tool.Name, tool.CanBeDropped, tool.RequiresHandle = kind, false, true
	tool:SetAttribute("CombatTool", kind)
	local h = piece(tool, "Handle", V(0.26,0.76,0.26), C(), ink, metal, nil)
	local function add(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		return piece(tool, name, size, cf, color, material, h)
	end
	if kind == "Sword" then
		local function attach(name: string, size: Vector3, height: number, color: Color3, material: Enum.Material)
			add(name, size, C(0,height,0), color, material)
		end
		local trim = if upgraded then Color3.fromRGB(250, 209, 112) else Color3.fromRGB(156, 190, 199)
		local edge = if upgraded then Color3.fromRGB(255, 228, 143) else Color3.fromRGB(143, 240, 224)
		attach("Guard", Vector3.new(0.98, 0.16, 0.34), 0.4, trim, Enum.Material.Metal)
		attach("Blade", Vector3.new(0.44, 2.68, 0.16), 1.79, edge, Enum.Material.Neon)
		attach("Tip", Vector3.new(0.27, 0.62, 0.15), 3.34, edge, Enum.Material.Neon)
		attach("Fuller", Vector3.new(0.19, 2.33, 0.18), 1.69, Color3.fromRGB(39, 78, 93), Enum.Material.Metal)
		attach("Pommel", Vector3.new(0.39, 0.24, 0.35), -0.41, trim, Enum.Material.Metal)

	elseif kind == "Gun" then
		add("Shell",V(0.58,0.58,1.68),C(0,0.53,-0.48),ink,metal)
		add("Sunstone",V(0.64,0.35,0.96),C(0,0.56,-0.28),gold,metal)
		add("Glow",V(0.66,0.09,0.68),C(0,0.58,-0.32),mint,neon)
		add("Halo",V(0.61,0.61,0.16),C(0,0.53,-1.28),mint,neon)
	else
		for _, sign in {-1,1} do
			local function link(a: Vector3, b: Vector3, width: number, color: Color3, material: Enum.Material)
				add("Arc", V(width,width,(a-b).Magnitude), CFrame.lookAt((a+b)/2,b), color,material)
			end
			local a,b,c = V(0,sign*0.32,0), V(0,sign*1.25,-0.23), V(0,sign*2,0.56)
			link(a,b,0.21,gold,metal)
			link(b,c,0.15,ink,metal)
			link(c,V(0,0,0.56),0.045,mint,neon)
			add("Star",V(0.22,0.22,0.22),C(b),mint,neon)
		end
	end
	return tool
end

function Models.arrow(): Model
	local model = Instance.new("Model")
	model.Name = "SunArrow"
	local function add(name: string, size: Vector3, cf: CFrame, color: Color3)
		local p = piece(model,name,size,cf,color,neon,nil)
		p.Anchored = true
	end
	add("Shaft",V(0.095,0.095,2),C(0,0,1),gold)
	for _, sign in {-1,1} do
		add("Point",V(0.1,0.1,0.55),C(0.12*sign,0,0.24)*CFrame.Angles(0,sign*0.5,0),mint)
		add("Fin",V(0.09,0.23,0.45),C(0,0.1*sign,1.86),mint)
	end
	model.WorldPivot = C()
	return model
end

function Models.flash(a: Vector3,b: Vector3)
	if (a-b).Magnitude < 0.01 then return end
	local p = piece(workspace,"SunFlash",V(0.07,0.07,(a-b).Magnitude),CFrame.lookAt((a+b)/2,b),mint,neon,nil)
	p.Anchored = true
	game:GetService("Debris"):AddItem(p,0.075)
end
return Models