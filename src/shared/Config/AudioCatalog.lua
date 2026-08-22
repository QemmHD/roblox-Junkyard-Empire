--!strict

-- All Creator Store entries are temporary, free audio published by the
-- established ProSoundEffects account. No model or script was imported.
local Assets = table.freeze({
	mechanical_switch = table.freeze({
		soundId = "rbxassetid://9114255888",
		assetId = "9114255888",
		creator = "ProSoundEffects",
		listing = "https://create.roblox.com/store/asset/9114255888",
		name = "Electric Shaver Cu Switch Clicks On Off Cu 2 (SFX)",
		classification = "temporary_supporting_audio",
	}),
	chain_movement = table.freeze({
		soundId = "rbxassetid://9113760343",
		assetId = "9113760343",
		creator = "ProSoundEffects",
		listing = "https://create.roblox.com/store/asset/9113760343",
		name = "Chain Movement 6 (SFX)",
		classification = "temporary_supporting_audio",
	}),
	servo_motor = table.freeze({
		soundId = "rbxassetid://9125924586",
		assetId = "9125924586",
		creator = "ProSoundEffects",
		listing = "https://create.roblox.com/store/asset/9125924586",
		name = "Servo Long Slow Bursts Whir Mostly Constant 3 (SFX)",
		classification = "temporary_supporting_audio",
	}),
	metal_impact = table.freeze({
		soundId = "rbxassetid://9125672726",
		assetId = "9125672726",
		creator = "ProSoundEffects",
		listing = "https://create.roblox.com/store/asset/9125672726",
		name = "Metal Impact Sledge Hammer Hits On 5 Ft I-Beam 13 (SFX)",
		classification = "temporary_supporting_audio",
	}),
	warning_ring = table.freeze({
		soundId = "rbxassetid://9116224192",
		assetId = "9116224192",
		creator = "ProSoundEffects",
		listing = "https://create.roblox.com/store/asset/9116224192",
		name = "Large Metal Triangle Single Ringing Hits 8 (SFX)",
		classification = "temporary_supporting_audio",
	}),
	construction_tool = table.freeze({
		soundId = "rbxassetid://9117882355",
		assetId = "9117882355",
		creator = "ProSoundEffects",
		listing = "https://create.roblox.com/store/asset/9117882355",
		name = "Power Tool 1 (SFX)",
		classification = "temporary_supporting_audio",
	}),
})

local AudioCatalog = {
	Assets = Assets,
	Cues = table.freeze({
		terminal_button = table.freeze({ asset = "mechanical_switch", volume = 0.42, speed = 0.92 }),
		electrical_relay = table.freeze({ asset = "mechanical_switch", volume = 0.30, speed = 0.72 }),
		terminal_boot = table.freeze({ asset = "warning_ring", volume = 0.18, speed = 1.45 }),
		reel_tick = table.freeze({ asset = "chain_movement", volume = 0.12, speed = 1.85 }),
		reel_slowdown = table.freeze({ asset = "chain_movement", volume = 0.18, speed = 0.82 }),
		common_result = table.freeze({ asset = "warning_ring", volume = 0.20, speed = 1.18 }),
		rare_result = table.freeze({ asset = "warning_ring", volume = 0.36, speed = 0.78 }),
		crane_motor = table.freeze({ asset = "servo_motor", volume = 0.40, speed = 0.72 }),
		warning_bell = table.freeze({ asset = "warning_ring", volume = 0.28, speed = 0.62 }),
		chain_movement = table.freeze({ asset = "chain_movement", volume = 0.28, speed = 0.88 }),
		metal_impact = table.freeze({ asset = "metal_impact", volume = 0.55, speed = 0.82 }),
		dust_landing = table.freeze({ asset = "metal_impact", volume = 0.16, speed = 0.52 }),
		vehicle_stored = table.freeze({ asset = "mechanical_switch", volume = 0.28, speed = 1.22 }),
		vehicle_quick_sold = table.freeze({ asset = "warning_ring", volume = 0.24, speed = 1.35 }),
		property_construction = table.freeze({ asset = "construction_tool", volume = 0.34, speed = 0.88 }),
	}),
}

return table.freeze(AudioCatalog)
