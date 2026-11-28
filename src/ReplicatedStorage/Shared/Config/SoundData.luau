--!strict
-- ReplicatedStorage/Shared/Config/SoundData.luau
-- Catalogo central de efectos de sonido DBZ construidos sobre los sonidos nativos
-- empaquetados en el cliente de Roblox (rbxasset://sounds/) esculpidos con filtros DSP
-- (Pitch, EQ, Distortion, Flanger, Reverb, Chorus): 100% libre de errores 403/permisos
-- y listo para reemplazar con CustomId propio del Creator Store si lo deseas.

local SoundData = {}

export type SoundLayerDef = {
	Source: string,
	Volume: number,
	Speed: number,
	PitchJitter: number?,
	Looped: boolean?,
	TimePos: number?,
	Duration: number?,
	RollOffMax: number?,
	PitchOctave: number?,
	LowGain: number?,
	MidGain: number?,
	HighGain: number?,
	Distortion: number?,
	FlangeDepth: number?,
	FlangeRate: number?,
	ReverbWet: number?,
	ReverbDecay: number?,
	ChorusMix: number?,
}

export type SoundPreset = {
	CustomId: string?, -- Opcional: pega un ID propio del Creator Store si queres reemplazar este sonido
	Layers: { SoundLayerDef },
}

-- Archivos verificados en content/sounds del cliente oficial de Roblox
local SND_JUMP = "rbxasset://sounds/action_jump.mp3"
local SND_LAND = "rbxasset://sounds/action_jump_land.mp3"
local SND_FALL = "rbxasset://sounds/action_falling.ogg"
local SND_GETUP = "rbxasset://sounds/action_get_up.mp3"
local SND_STEP = "rbxasset://sounds/action_footsteps_plastic.mp3"
local SND_WATER = "rbxasset://sounds/impact_water.mp3"
local SND_SWIM = "rbxasset://sounds/action_swim.mp3"
local SND_EXPLODE = "rbxasset://sounds/impact_explosion_03.mp3"
local SND_UI = "rbxasset://sounds/volume_slider.ogg"

SoundData.Presets = {
	PunchSwing = {
		Layers = {
			{ Source = SND_JUMP, Volume = 0.38, Speed = 1.78, PitchJitter = 0.14, HighGain = 5, LowGain = -8, RollOffMax = 75 },
		},
	},
	PunchHit = {
		Layers = {
			{ Source = SND_LAND, Volume = 0.62, Speed = 1.05, PitchJitter = 0.12, LowGain = 7, Distortion = 0.25, RollOffMax = 95 },
			{ Source = SND_STEP, Volume = 0.44, Speed = 1.55, PitchJitter = 0.14, HighGain = 6, RollOffMax = 85 },
		},
	},
	PunchHeavy = {
		Layers = {
			{ Source = SND_LAND, Volume = 0.78, Speed = 0.54, PitchJitter = 0.08, LowGain = 10, Distortion = 0.42, ReverbWet = 0.35, ReverbDecay = 1.2, RollOffMax = 150 },
			{ Source = SND_EXPLODE, Volume = 0.44, Speed = 1.38, PitchJitter = 0.10, LowGain = 4, MidGain = 4, RollOffMax = 145 },
		},
	},
	Dash = {
		Layers = {
			{ Source = SND_JUMP, Volume = 0.48, Speed = 2.35, PitchJitter = 0.10, FlangeDepth = 0.55, FlangeRate = 8, ReverbWet = 0.25, RollOffMax = 95 },
		},
	},
	FlyStart = {
		Layers = {
			{ Source = SND_JUMP, Volume = 0.52, Speed = 1.42, PitchJitter = 0.08, FlangeDepth = 0.6, FlangeRate = 7, ReverbWet = 0.32, RollOffMax = 120 },
			{ Source = SND_FALL, Volume = 0.34, Speed = 1.55, Duration = 0.42, HighGain = 5, RollOffMax = 110 },
		},
	},
	FlyLoop = {
		Layers = {
			{ Source = SND_FALL, Volume = 0.22, Speed = 0.95, Looped = true, LowGain = -2, HighGain = 5, FlangeDepth = 0.35, FlangeRate = 3, RollOffMax = 95 },
		},
	},
	GuardStart = {
		Layers = {
			{ Source = SND_UI, Volume = 0.46, Speed = 0.86, FlangeDepth = 0.6, FlangeRate = 6, HighGain = 4, ReverbWet = 0.35, RollOffMax = 85 },
			{ Source = SND_GETUP, Volume = 0.26, Speed = 1.9, RollOffMax = 80 },
		},
	},
	GuardBlock = {
		Layers = {
			{ Source = SND_UI, Volume = 0.62, Speed = 0.72, PitchJitter = 0.08, FlangeDepth = 0.72, FlangeRate = 12, Distortion = 0.25, ReverbWet = 0.42, RollOffMax = 110 },
			{ Source = SND_LAND, Volume = 0.42, Speed = 1.35, LowGain = 5, RollOffMax = 100 },
		},
	},
	PushupPulse = {
		Layers = {
			{ Source = SND_GETUP, Volume = 0.26, Speed = 1.25, PitchJitter = 0.08, LowGain = 3, RollOffMax = 55 },
		},
	},
	KiChargeLoop = {
		Layers = {
			{ Source = SND_FALL, Volume = 0.42, Speed = 0.92, Looped = true, LowGain = 8, Distortion = 0.32, FlangeDepth = 0.55, FlangeRate = 5, RollOffMax = 130 },
			{ Source = SND_SWIM, Volume = 0.20, Speed = 1.35, Looped = true, HighGain = 4, ChorusMix = 0.5, RollOffMax = 110 },
		},
	},
	SuperAuraLoop = {
		Layers = {
			{ Source = SND_FALL, Volume = 0.18, Speed = 1.08, Looped = true, LowGain = 4, FlangeDepth = 0.45, FlangeRate = 3.5, ChorusMix = 0.4, RollOffMax = 95 },
		},
	},
	KiBlastFire = {
		Layers = {
			{ Source = SND_JUMP, Volume = 0.56, Speed = 1.88, PitchJitter = 0.10, Distortion = 0.38, FlangeDepth = 0.65, FlangeRate = 10, HighGain = 5, RollOffMax = 145 },
			{ Source = SND_UI, Volume = 0.24, Speed = 1.75, FlangeDepth = 0.5, FlangeRate = 9, RollOffMax = 130 },
		},
	},
	KiExplosion = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 0.84, Speed = 0.94, PitchJitter = 0.08, LowGain = 8, Distortion = 0.22, ReverbWet = 0.48, ReverbDecay = 1.7, RollOffMax = 250 },
			{ Source = SND_LAND, Volume = 0.50, Speed = 0.44, LowGain = 9, RollOffMax = 220 },
		},
	},
	TransformBurst = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 0.95, Speed = 0.62, LowGain = 10, Distortion = 0.32, ReverbWet = 0.62, ReverbDecay = 2.4, RollOffMax = 350 },
			{ Source = SND_FALL, Volume = 0.68, Speed = 1.48, Duration = 1.28, FlangeDepth = 0.72, FlangeRate = 9, Distortion = 0.42, ReverbWet = 0.42, RollOffMax = 320 },
		},
	},
	Detransform = {
		Layers = {
			{ Source = SND_JUMP, Volume = 0.42, Speed = 0.56, LowGain = 3, ReverbWet = 0.4, ReverbDecay = 1.2, RollOffMax = 130 },
		},
	},
	KameChargeLoop = {
		Layers = {
			{ Source = SND_FALL, Volume = 0.46, Speed = 0.82, Looped = true, LowGain = 6, HighGain = 4, FlangeDepth = 0.72, FlangeRate = 8, Distortion = 0.28, RollOffMax = 185 },
			{ Source = SND_SWIM, Volume = 0.34, Speed = 1.15, Looped = true, HighGain = 6, ChorusMix = 0.65, FlangeDepth = 0.5, FlangeRate = 11, RollOffMax = 165 },
		},
	},
	KameFire = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 1.0, Speed = 0.54, LowGain = 10, Distortion = 0.44, ReverbWet = 0.65, ReverbDecay = 2.6, RollOffMax = 440 },
			{ Source = SND_FALL, Volume = 0.88, Speed = 1.58, Duration = 1.38, LowGain = 8, HighGain = 6, Distortion = 0.55, FlangeDepth = 0.75, FlangeRate = 12, ReverbWet = 0.45, RollOffMax = 420 },
		},
	},
	KameDetonate = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 1.0, Speed = 0.42, LowGain = 10, Distortion = 0.54, ReverbWet = 0.72, ReverbDecay = 2.9, RollOffMax = 460 },
			{ Source = SND_WATER, Volume = 0.58, Speed = 0.40, LowGain = 8, Distortion = 0.42, ReverbWet = 0.5, RollOffMax = 380 },
		},
	},
	TreeBreak = {
		Layers = {
			{ Source = SND_WATER, Volume = 0.48, Speed = 0.92, PitchJitter = 0.14, MidGain = 5, Distortion = 0.25, RollOffMax = 135 },
			{ Source = SND_LAND, Volume = 0.44, Speed = 0.78, LowGain = 4, RollOffMax = 135 },
		},
	},
	RockShatter = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 0.62, Speed = 1.28, PitchJitter = 0.10, LowGain = 6, MidGain = 5, ReverbWet = 0.35, RollOffMax = 180 },
			{ Source = SND_LAND, Volume = 0.52, Speed = 0.62, LowGain = 8, RollOffMax = 165 },
		},
	},
	MountainCollapse = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 1.0, Speed = 0.34, LowGain = 10, Distortion = 0.45, ReverbWet = 0.78, ReverbDecay = 3.4, RollOffMax = 540 },
			{ Source = SND_FALL, Volume = 0.62, Speed = 0.46, Duration = 1.85, LowGain = 10, Distortion = 0.42, RollOffMax = 490 },
		},
	},
	BossTelegraph = {
		Layers = {
			{ Source = SND_FALL, Volume = 0.68, Speed = 0.58, Duration = 0.75, LowGain = 10, FlangeDepth = 0.72, FlangeRate = 6, Distortion = 0.45, RollOffMax = 250 },
		},
	},
	BossShockwave = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 0.96, Speed = 0.50, LowGain = 10, Distortion = 0.48, ReverbWet = 0.68, ReverbDecay = 2.5, RollOffMax = 360 },
			{ Source = SND_LAND, Volume = 0.60, Speed = 0.36, LowGain = 9, RollOffMax = 300 },
		},
	},
	EnemyDefeated = {
		Layers = {
			{ Source = SND_EXPLODE, Volume = 0.68, Speed = 1.12, LowGain = 5, ReverbWet = 0.45, ReverbDecay = 1.6, RollOffMax = 190 },
			{ Source = SND_UI, Volume = 0.45, Speed = 1.65, HighGain = 6, ReverbWet = 0.5, RollOffMax = 185 },
		},
	},
	RankUp = {
		Layers = {
			{ Source = SND_UI, Volume = 0.52, Speed = 1.48, HighGain = 5, ChorusMix = 0.65, ReverbWet = 0.55, ReverbDecay = 1.8 },
			{ Source = SND_UI, Volume = 0.44, Speed = 1.98, HighGain = 8, ReverbWet = 0.55, ReverbDecay = 2.0 },
		},
	},
	UiClick = {
		Layers = {
			{ Source = SND_UI, Volume = 0.42, Speed = 1.35, HighGain = 3 },
		},
	},
} :: { [string]: SoundPreset }

return SoundData
