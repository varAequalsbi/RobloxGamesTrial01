--!strict

-- Times are in seconds and distances are in studs.
return {
	Player = {
		MaxHealth = 100,
		BaseSwordStat = 15, -- Progression HUD only. BasicMelee uses the fixed combo below.
		AttackReach = 10,
		AttackArc = 160,
		BasicDamage = 1,
		CritEvery = 6,
		CritDamage = 10,
		DodgeDistance = 9,
		DodgeCooldown = 0.72,
		DodgeInvulnerabilityTime = 0.24,
	},
	Gun = { Range = 90, Capacity = 3, Damage = 4, Cooldown = 0.4, Reload = 2 },
	-- Local tests only. Missing entries use normal HP.
	StudioHealthMultipliers = { Moss = 0.6 },
	Bow = {
		Range = 55, Speed = 40, Damage = 3, FullDamage = 6, Cooldown = 1.0,
		ChargeTime = 1.0, SpotRadius = 0.65, SpotSeconds = 4, SpotMultiplier = 2, BonusStart = 15, FullBonus = 30,
	},
	Guardians = {
		Moss = {
			Path = { "PrototypeArena" }, Floor = "ArenaFloor", Spawn = "GuardianSpawn",
			FrostStyle = false, ImmediateClosePose = true,
			Moves = { "Close", "Area" },
			-- Local front-face offsets on the existing chest and raised gem.
			SpotPart = "Chest",
			Spots = {
				Vector3.new(-1.36, 0.77, -1.25), Vector3.new(1.36, 0.77, -1.25),
				Vector3.new(-1.36, -0.73, -1.25), Vector3.new(1.36, -0.73, -1.25),
				Vector3.new(0, 0.2, -1.445),
			},
			Name = "Stone Guardian",
			MaxHealth = 105,
			WalkSpeed = 5.6,
			AwakenTime = 0.85,
			AttackInterval = 0.32,
			CloseStrike = {
				Damage = 10,
				Reach = 8,
				Width = 8,
				Windup = 0.9,
				Recovery = 1.45,
			},
			AreaStrike = {
				Damage = 16,
				Radius = 12,
				SafeRadius = 0,
				Windup = 1.4,
				Recovery = 1.75,
			},
		},
		Upper = {
			Path = { "PrototypeExpedition", "UpperRuinsRoute" }, Floor = "UpperRuinsFloor", Spawn = "FrostGuardianSpawn",
			FrostStyle = true, ImmediateClosePose = false,
			Moves = { "Close", "Area" },
			SpotPart = "Chest", Spots = {} :: {Vector3}, -- Frost has no bow bonus.
			Name = "Frost Guardian",
			MaxHealth = 150,
			WalkSpeed = 6.8,
			AwakenTime = 0.85,
			AttackInterval = 0.31,
			CloseStrike = {
				Damage = 13,
				Reach = 8,
				Width = 7,
				Windup = 0.76,
				Recovery = 1.3,
			},
			AreaStrike = {
				Damage = 20,
				Radius = 14,
				SafeRadius = 6.4,
				Windup = 1.5,
				Recovery = 1.65,
			},
		},
	},
	Training = {
		MaxPower = 12,
		PowerPerDamage = 3,
		PassiveInterval = 12,
		StationRange = 5.5,
		PassiveMovementLimit = 1.4,
		BeatCount = 3,
		BeatInterval = 1.4,
		BeatWindow = 0.27,
	},
	Expedition = {
		DigDuration = 2.0,
		UpgradedDigDuration = 1.65,
		DigDistance = 9,
		RevealTime = 1,
		PatchCooldown = 1.25,
		IncomeTickInterval = 2,
		FirstBrushUpgradeCost = 20,
		SwordUpgradeCost = 35,
		SwordUpgradeDamage = 5,
		Finds = {
			MossArchivist = { Name = "Moss Archivist", IncomePerTick = 1, Biome = "Moss" },
			EmberDancer = { Name = "Ember Dancer", IncomePerTick = 2, Biome = "Moss" },
			GlacierScribe = { Name = "Glacier Scribe", IncomePerTick = 3, Biome = "Upper" },
			MoonBellkeeper = { Name = "Moon Bellkeeper", IncomePerTick = 4, Biome = "Upper" },
		},
	},
}
