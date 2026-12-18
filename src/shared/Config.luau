-- Game tuning. Pure data: no Roblox globals, no requires.
local Config = {}

Config.Debug = false

Config.TaskTypes = {
	"fire", "lockedDoor", "obstacle", "smokeRoom", "roomCheck",
	"person", "animal", "stretcher", "fuseBox", "gasValve",
}

Config.Tiers = {
	small = { minTasks = 2, maxTasks = 3 },
	medium = { minTasks = 4, maxTasks = 5 },
	large = { minTasks = 6, maxTasks = 9 },
}

-- Ramp: the first entry whose upTo >= callNumber applies.
Config.Ramp = {
	{ upTo = 2, tiers = { small = 1 }, kinds = { "fire", "lockedDoor" } },
	{ upTo = 4, tiers = { medium = 1 }, kinds = { "fire", "lockedDoor", "obstacle", "smokeRoom", "roomCheck" } },
	{
		upTo = math.huge,
		tiers = { small = 1, medium = 2, large = 3 },
		kinds = Config.TaskTypes,
	},
}

Config.ToolReturnSeconds = 20
Config.TeleportButtonDelay = 15
Config.HornCooldown = 6
Config.StretcherSoloSpeedFactor = 0.35
Config.MaxPlayers = 5
Config.ResultsSeconds = 6

return Config
