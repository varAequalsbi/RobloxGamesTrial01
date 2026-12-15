--!strict

local cooldown = 0.25
return table.freeze({
	AttackCooldown = cooldown,
	AttackWindup = cooldown * 0.22,
	AttackActiveTime = cooldown * 0.38,
	AttackRecovery = cooldown * 0.40,
	AttackTotal = cooldown,
	DodgeDuration = 0.28,
})