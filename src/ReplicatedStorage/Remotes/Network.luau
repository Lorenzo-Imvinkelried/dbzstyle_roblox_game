--!strict
-- ReplicatedStorage/Remotes/Network.luau
-- Wrapper centralizado de red para asegurar y obtener RemoteEvents de forma segura.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))

local Network = {}

local function getRemotesFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end
	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Network.EnsureServerRemotes()
	assert(RunService:IsServer(), "Network.EnsureServerRemotes solo puede llamarse en el servidor")
	local folder = getRemotesFolder()
	for _, remoteName in pairs(GameConfig.Remotes) do
		if not folder:FindFirstChild(remoteName) then
			local ev = Instance.new("RemoteEvent")
			ev.Name = remoteName
			ev.Parent = folder
		end
	end
end

function Network.GetEvent(remoteName: string): RemoteEvent
	local folder = getRemotesFolder()
	if RunService:IsServer() then
		local ev = folder:FindFirstChild(remoteName)
		if ev and ev:IsA("RemoteEvent") then
			return ev
		end
		local created = Instance.new("RemoteEvent")
		created.Name = remoteName
		created.Parent = folder
		return created
	end
	return folder:WaitForChild(remoteName) :: RemoteEvent
end

-- Envia un evento solo a jugadores dentro de maxRange studs de origin (plus guaranteedPlayer)
function Network.FireNearby(
	event: RemoteEvent,
	origin: Vector3,
	maxRange: number,
	guaranteedPlayer: Player?,
	...: any
)
	if not RunService:IsServer() then
		return
	end
	local maxDistSq = maxRange * maxRange
	for _, player in ipairs(Players:GetPlayers()) do
		if player == guaranteedPlayer then
			event:FireClient(player, ...)
		else
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local delta = hrp.Position - origin
				if (delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z) <= maxDistSq then
					event:FireClient(player, ...)
				end
			end
		end
	end
end

return Network
