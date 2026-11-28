--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/RemoteStateSync.luau
-- Sincroniza auras y escudos activos de otros jugadores al entrar tarde a un servidor
-- o cuando otros jugadores respawnean estando transformados.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))

local RemoteStateSync = {}

local function getRemotePowerScale(player: Player): number
	local eff = player:GetAttribute("PoderEfectivo")
	local base = player:GetAttribute("Poder")
	local val = if typeof(eff) == "number" then eff elseif typeof(base) == "number" then base else 10
	return MathUtils.ComputePowerScale(val)
end

local function applyActiveVisuals(vfxController: any, soundController: any, player: Player, char: Model)
	if not char.Parent then
		return
	end
	if not char:FindFirstChild("HumanoidRootPart") then
		char:WaitForChild("HumanoidRootPart", 5)
	end
	if not char.Parent then
		return
	end

	local pScale = getRemotePowerScale(player)
	local formId = player:GetAttribute("FormaActiva")
	if typeof(formId) == "string" and formId ~= "" then
		vfxController:SetSuperAura(char, true, formId, pScale)
		if soundController then
			soundController:SetLoop(char, "SuperAura", "SuperAuraLoop", 0.65, 1.0)
		end
	end
	if player:GetAttribute("GuardActivo") == true then
		vfxController:SetGuardShield(char, true)
	end
	if player:GetAttribute("KiChargeActivo") == true then
		vfxController:SetKiChargeAura(
			char,
			true,
			if typeof(formId) == "string" and formId ~= "" then formId else nil,
			pScale
		)
		if soundController then
			soundController:SetLoop(char, "KiCharge", "KiChargeLoop", 0.75, 1.0)
		end
	end
	if player:GetAttribute("Volando") == true then
		vfxController:SetFlightTrail(char, true, nil)
		if soundController then
			soundController:SetLoop(char, "FlyLoop", "FlyLoop", 0.35, 0.9)
		end
	end
end

function RemoteStateSync.Start(janitor: Janitor.JanitorObject, vfxController: any, soundController: any?)
	local function watchRemotePlayer(player: Player)
		if player == LocalPlayer then
			return
		end
		if player.Character then
			task.spawn(applyActiveVisuals, vfxController, soundController, player, player.Character)
		end
		janitor:Add(player.CharacterAdded:Connect(function(char)
			task.delay(0.2, function()
				if player.Parent and char.Parent then
					applyActiveVisuals(vfxController, soundController, player, char)
				end
			end)
		end))
	end

	for _, player in ipairs(Players:GetPlayers()) do
		watchRemotePlayer(player)
	end
	janitor:Add(Players.PlayerAdded:Connect(watchRemotePlayer))
end

return RemoteStateSync
