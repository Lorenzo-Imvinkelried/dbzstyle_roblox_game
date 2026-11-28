--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/SoundController.luau
-- Controlador de audio 3D/2D con capas DSP (Pitch, EQ, Distortion, Flanger, Reverb),
-- loops gestionados con Janitor y culling por distancia para multijugador fluido.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundData = require(Shared:WaitForChild("Config"):WaitForChild("SoundData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local SoundController = {}

type ActiveLoop = {
	Sounds: { Sound },
	BaseVolumes: { number },
	BaseSpeeds: { number },
	Janitor: Janitor.JanitorObject,
}

local _loopsByChar: { [Model]: { [string]: ActiveLoop } } = {}
local _soundFolder: Folder? = nil

local function getSoundFolder(): Folder
	if _soundFolder and _soundFolder.Parent then
		return _soundFolder
	end
	local existing = workspace:FindFirstChild("DBZ_SFX")
	if existing and existing:IsA("Folder") then
		_soundFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "DBZ_SFX"
	folder.Parent = workspace
	_soundFolder = folder
	return folder
end

local function isWithinHearRange(worldPos: Vector3, maxRange: number): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return true
	end
	return (cam.CFrame.Position - worldPos).Magnitude <= (maxRange + 55)
end

local function applyDspEffects(sound: Sound, layer: SoundData.SoundLayerDef)
	if layer.PitchOctave and math.abs(layer.PitchOctave - 1) > 0.01 then
		local ps = Instance.new("PitchShiftSoundEffect")
		ps.Octave = math.clamp(layer.PitchOctave, 0.5, 2.0)
		ps.Parent = sound
	end
	if layer.LowGain or layer.MidGain or layer.HighGain then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = layer.LowGain or 0
		eq.MidGain = layer.MidGain or 0
		eq.HighGain = layer.HighGain or 0
		eq.Parent = sound
	end
	if layer.Distortion and layer.Distortion > 0 then
		local dist = Instance.new("DistortionSoundEffect")
		dist.Level = math.clamp(layer.Distortion, 0, 0.95)
		dist.Parent = sound
	end
	if layer.FlangeDepth and layer.FlangeDepth > 0 then
		local fl = Instance.new("FlangeSoundEffect")
		fl.Depth = math.clamp(layer.FlangeDepth, 0.01, 1)
		fl.Rate = math.clamp(layer.FlangeRate or 5, 0, 20)
		fl.Mix = 0.6
		fl.Parent = sound
	end
	if layer.ReverbWet and layer.ReverbWet > 0 then
		local rev = Instance.new("ReverbSoundEffect")
		rev.WetLevel = math.clamp(-12 + layer.ReverbWet * 14, -20, 6)
		rev.DryLevel = 0
		rev.DecayTime = math.clamp(layer.ReverbDecay or 1.4, 0.2, 6)
		rev.Parent = sound
	end
	if layer.ChorusMix and layer.ChorusMix > 0 then
		local ch = Instance.new("ChorusSoundEffect")
		ch.Mix = math.clamp(layer.ChorusMix, 0, 1)
		ch.Rate = 1.4
		ch.Depth = 0.45
		ch.Parent = sound
	end
end

local function createSoundFromLayer(
	preset: SoundData.SoundPreset,
	layer: SoundData.SoundLayerDef,
	parent: Instance,
	intensity: number,
	pitchMult: number
): Sound
	local s = Instance.new("Sound")
	s.SoundId = if preset.CustomId and preset.CustomId ~= "" then preset.CustomId else layer.Source
	s.Volume = math.clamp(layer.Volume * intensity, 0, 1.8)
	local jitter = if layer.PitchJitter then ((math.random() - 0.5) * 2 * layer.PitchJitter) else 0
	s.PlaybackSpeed = math.clamp((layer.Speed + jitter) * pitchMult, 0.2, 4.0)
	s.Looped = layer.Looped == true
	if layer.TimePos then
		s.TimePosition = layer.TimePos
	end
	if layer.RollOffMax then
		s.RollOffMinDistance = 14
		s.RollOffMaxDistance = layer.RollOffMax
	end
	applyDspEffects(s, layer)
	s.Parent = parent
	return s
end

function SoundController:PlayUI(soundKey: string, pitchMult: number?)
	local preset = SoundData.Presets[soundKey]
	if not preset then
		return
	end
	for _, layer in ipairs(preset.Layers) do
		local s = createSoundFromLayer(preset, layer, SoundService, 1.0, pitchMult or 1.0)
		s:Play()
		local life = if layer.Duration then (layer.Duration + 0.2) else 2.2
		Debris:AddItem(s, life)
	end
end

function SoundController:PlayAt(soundKey: string, worldPos: Vector3, intensity: number?, pitchMult: number?)
	local preset = SoundData.Presets[soundKey]
	if not preset or #preset.Layers == 0 then
		return
	end
	local maxRoll = preset.Layers[1].RollOffMax or 140
	if not isWithinHearRange(worldPos, maxRoll) then
		return
	end

	local emitter = Instance.new("Part")
	emitter.Name = "SFX_" .. soundKey
	emitter.Size = Vector3.new(0.2, 0.2, 0.2)
	emitter.Transparency = 1
	emitter.Anchored = true
	emitter.CanCollide = false
	emitter.CanQuery = false
	emitter.CanTouch = false
	emitter.CastShadow = false
	emitter.CFrame = CFrame.new(worldPos)
	emitter.Parent = getSoundFolder()

	local maxLife = 1.6
	local volMult = math.clamp(intensity or 1.0, 0.15, 1.8)
	local pMult = pitchMult or 1.0

	for _, layer in ipairs(preset.Layers) do
		local s = createSoundFromLayer(preset, layer, emitter, volMult, pMult)
		s:Play()
		if layer.Duration then
			maxLife = math.max(maxLife, layer.Duration + 0.35)
			task.delay(layer.Duration * 0.72, function()
				if s.Parent then
					TweenService:Create(s, TweenInfo.new(layer.Duration * 0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Volume = 0,
					}):Play()
				end
			end)
		else
			maxLife = math.max(maxLife, 2.4)
		end
	end

	Debris:AddItem(emitter, maxLife)
end

function SoundController:PlayOnCharacter(soundKey: string, character: Model?, intensity: number?, pitchMult: number?)
	if not character or not character.Parent then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		self:PlayAt(soundKey, hrp.Position, intensity, pitchMult)
	end
end

function SoundController:SetLoop(character: Model?, loopTag: string, soundKey: string?, volumeMult: number?, pitchMult: number?)
	if not character then
		return
	end
	local charLoops = _loopsByChar[character]
	if charLoops and charLoops[loopTag] then
		local prev = charLoops[loopTag]
		charLoops[loopTag] = nil
		prev.Janitor:Destroy()
	end
	if not soundKey or not character.Parent then
		return
	end
	local preset = SoundData.Presets[soundKey]
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not preset or not hrp then
		return
	end

	if not charLoops then
		charLoops = {}
		_loopsByChar[character] = charLoops
	end

	local j = Janitor.new()
	local sounds: { Sound } = {}
	local baseVols: { number } = {}
	local baseSpeeds: { number } = {}
	local vMult = math.clamp(volumeMult or 1.0, 0.1, 1.8)
	local pMult = pitchMult or 1.0

	for _, layer in ipairs(preset.Layers) do
		local s = createSoundFromLayer(preset, layer, hrp, vMult, pMult)
		s.Looped = true
		s:Play()
		j:Add(s)
		table.insert(sounds, s)
		table.insert(baseVols, layer.Volume)
		table.insert(baseSpeeds, layer.Speed)
	end

	j:Add(character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			self:SetLoop(character, loopTag, nil)
		end
	end))

	charLoops[loopTag] = {
		Sounds = sounds,
		BaseVolumes = baseVols,
		BaseSpeeds = baseSpeeds,
		Janitor = j,
	}
end

function SoundController:UpdateLoopPitch(character: Model?, loopTag: string, pitchMult: number, volumeMult: number?)
	if not character then
		return
	end
	local charLoops = _loopsByChar[character]
	local active = if charLoops then charLoops[loopTag] else nil
	if not active then
		return
	end
	for i, s in ipairs(active.Sounds) do
		if s.Parent then
			s.PlaybackSpeed = math.clamp(active.BaseSpeeds[i] * pitchMult, 0.25, 4.0)
			if volumeMult then
				s.Volume = math.clamp(active.BaseVolumes[i] * volumeMult, 0, 1.8)
			end
		end
	end
end

function SoundController:Init(_controllers: Types.ControllerRegistry)
	-- Sin dependencias externas
end

function SoundController:Start()
	-- Los sonidos se disparan por eventos y se limpian via Janitor/Debris
end

return SoundController
