local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Promise = require(ReplicatedStorage.Packages.Promise)
local ProfileService = require(ServerScriptService.ServerPackages.ProfileService)

local Constants = require(ReplicatedStorage.Shared.Modules.Constants)
local TableHelper = require(ReplicatedStorage.Shared.Utils.TableHelper)

local DataManager = {}

DataManager.ProfileLoaded = Signal.new()
DataManager.ProfileReleased = Signal.new()

local ProfileStore = ProfileService.GetProfileStore(
	Constants.DATA_STORE_NAME,
	Constants.DEFAULTS.PLAYER_DATA
)

local profiles = {}

function DataManager.start()
	-- Handle players already in game (e.g. play solo testing)
	for _, player in Players:GetPlayers() do
		task.spawn(DataManager._onPlayerAdded, player)
	end
end

function DataManager.getProfile(player)
	return profiles[player]
end

function DataManager.getProfilePromise(player)
	return Promise.new(function(resolve, reject, onCancel)
		local profile = profiles[player]
		if profile then
			resolve(profile)
			return
		end

		local connection
		connection = DataManager.ProfileLoaded:Connect(function(plr, loadedProfile)
			if plr == player then
				connection:Disconnect()
				resolve(loadedProfile)
			end
		end)

		if not player:IsDescendantOf(Players) then
			connection:Disconnect()
			reject("Player left")
		end

		onCancel(function()
			connection:Disconnect()
		end)
	end)
end

function DataManager._onPlayerAdded(player)
	local profile = ProfileStore:LoadProfileAsync(
		"Player_" .. player.UserId,
		"ForceLoad"
	)

	if profile ~= nil then
		profile:AddUserId(player.UserId)
		profile:Reconcile()

		profile:ListenToRelease(function()
			profiles[player] = nil
			player:Kick("Profile released - please rejoin.")
			DataManager.ProfileReleased:Fire(player, profile)
		end)

		if player:IsDescendantOf(Players) then
			profiles[player] = profile
			DataManager.ProfileLoaded:Fire(player, profile)
			
			print("loaded data for " .. player.Name, profile.Data)
		else
			profile:Release()
		end
	else
		player:Kick("Data failed to load - please rejoin.")
	end
end

function DataManager._onPlayerRemoving(player)
	local profile = profiles[player]
	if profile then
		profile:Release()
		print("saved data for " .. player.Name)
	end
end

return DataManager
