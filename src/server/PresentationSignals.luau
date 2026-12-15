--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PresentationCue") :: RemoteEvent
local Presentation = {}

function Presentation.emit(owner: Player, kind: string, position: Vector3, theme: string?, text: string?, ownerOnly: boolean?)
	if owner.Parent == Players then
		remote:FireClient(owner, kind, position, theme or "Hub", true, text)
	end
	if ownerOnly then
		return
	end
	for _, player in Players:GetPlayers() do
		if player ~= owner then
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") and (root.Position - position).Magnitude <= 55 then
				remote:FireClient(player, kind, position, theme or "Hub", false)
			end
		end
	end
end

return Presentation
