-- [BlurRebuilt] T276: Single Race helpers.
--
-- Single Race is an offline race started from the Single Player carousel: one local player, any track,
-- any career car and 0-19 AI opponents. It has its own game mode (UIEnums.GameMode.SingleRace) and its
-- own screens in SinglePlayer\SingleRace. In the race it uses the split screen code with one player:
-- IsSplitScreen() is true for it, and UIGlobals.Splitscreen holds the single player.
--
-- Flow: SpMain "single race" -> SrLobby -> (X) SrRaceSettings / SrRaceSettingsAdvanced / SrRaceSettingsPowerups
--       SrLobby -> (A) SrGarage -> race -> results -> SpMain, which reopens SrLobby.
--       B goes back one step; B in SrLobby closes the app and restores the Single Player game mode.

SR_SCREEN_LOBBY				= "SinglePlayer\\SingleRace\\SrLobby.lua"
SR_SCREEN_SETTINGS			= "SinglePlayer\\SingleRace\\SrRaceSettings.lua"
SR_SCREEN_SETTINGS_ADVANCED	= "SinglePlayer\\SingleRace\\SrRaceSettingsAdvanced.lua"
SR_SCREEN_SETTINGS_POWERUPS	= "SinglePlayer\\SingleRace\\SrRaceSettingsPowerups.lua"
SR_SCREEN_GARAGE			= "SinglePlayer\\SingleRace\\SrGarage.lua"

SR_OPPONENTS_MIN		= 0
SR_OPPONENTS_MAX		= 19
SR_OPPONENTS_DEFAULT	= 19

function IsSingleRace()
	return ( Amax.GetGameMode() == UIEnums.GameMode.SingleRace )
end

-- Persistent Single Race state (kept for the whole session, so the settings and car stay as the player left them)
function SingleRace_Globals()
	if IsTable( UIGlobals.SingleRace ) == false then
		UIGlobals.SingleRace =
		{
			settings		= nil,		-- copy of UIGlobals.CustomRaceSettings
			opponents		= SR_OPPONENTS_DEFAULT,
			car_id			= nil,
			colour_id		= 0,
			return_to_lobby	= false,	-- set when a race is launched, SpMain reopens the lobby on return
		}
	end

	return UIGlobals.SingleRace
end

-- Called by SpMain when the "single race" app is opened
function SingleRace_Enter()
	local sr = SingleRace_Globals()

	Amax.SetGameMode( UIEnums.GameMode.SingleRace )
	net_EnableGlobalUpdateRichPresence( false )
	net_MpEnterPlayMode( UIEnums.PlayMode.CustomRace )

	-- one local player, run through the split screen race code
	local pad = Profile.GetPrimaryPad()

	UIGlobals.Splitscreen.primary_pad = pad
	UIGlobals.Splitscreen.can_vote = false
	UIGlobals.Splitscreen.players = { { pad = pad, car_id = sr.car_id, colour_id = sr.colour_id, }, }
	UIGlobals.Splitscreen.pad_to_player = { [ pad ] = 1, }

	Multiplayer.SplitscreenResetScores()

	if IsTable( sr.settings ) == true then
		UIGlobals.CustomRaceSettings = sr.settings
	else
		Mp_ResetCustomRace()
	end

	SingleRace_SetupRace()
end

-- Called when the lobby is closed with B
function SingleRace_Leave()
	local sr = SingleRace_Globals()
	sr.return_to_lobby = false

	if IsSingleRace() == true then
		net_MpEnterPlayMode( UIEnums.PlayMode.Nothing, false )
		Amax.SetGameMode( UIEnums.GameMode.SinglePlayer )
	end

	UIGlobals.Splitscreen.primary_pad = -1
	UIGlobals.Splitscreen.players = {  }
	UIGlobals.Splitscreen.pad_to_player = {  }
end

-- Make UIGlobals.CustomRaceSettings valid for a single race, keep a copy and send it to the game mode
function SingleRace_SetupRace()
	local sr = SingleRace_Globals()
	local t = UIGlobals.CustomRaceSettings

	t.num_players = 1
	t.game_mode = UIEnums.MpRaceType.Racing		-- destruction needs other players

	if t.ai == nil or t.ai == UIEnums.MpAI.Off then
		t.ai = UIEnums.MpAI.Medium				-- the opponent count turns AI off (0)
	end

	if IsNumber( sr.opponents ) == false then
		sr.opponents = SR_OPPONENTS_DEFAULT
	end
	sr.opponents = math.max( SR_OPPONENTS_MIN, math.min( SR_OPPONENTS_MAX, sr.opponents ) )
	t.opponents = sr.opponents

	sr.settings = t

	Amax.SetupRace( t )
end

-- Back to the lobby from the settings pages or the car picker
function SingleRace_GoLobby()
	Amax.ChangeUiSplineCamera( 0, 0, nil, nil, nil, nil, nil, 0 )
	Amax.ChangeUiCamera( UIGlobals.CameraNames.MpLobby, UIGlobals.CameraLerpTime, 0 )
	GoScreen( SR_SCREEN_LOBBY )
end

-- Start the race with the chosen car (from SrGarage)
function SingleRace_LoadRace( car_id, colour_id )
	local sr = SingleRace_Globals()
	local pad = Profile.GetPrimaryPad()

	sr.car_id = car_id
	sr.colour_id = colour_id
	sr.return_to_lobby = true

	UIGlobals.Splitscreen.primary_pad = pad
	UIGlobals.Splitscreen.can_vote = false
	UIGlobals.Splitscreen.players = { { pad = pad, car_id = car_id, colour_id = colour_id, }, }
	UIGlobals.Splitscreen.pad_to_player = { [ pad ] = 1, }

	SingleRace_SetupRace()

	Amax.SendMessage( UIEnums.GameFlowMessage.StopGameRendering )
	Amax.SendMessage( UIEnums.GameFlowMessage.StopGameUpdate )

	-- after the race LoadingUI returns here, and SpMain reopens the lobby
	StoreScreen( UIEnums.ScreenStorage.FE_RETURN, "SinglePlayer\\SpMain.lua" )

	PlaySfxNext()
	StopFrontendMusic()

	UIGlobals.IsLoading = true

	GoLoadingScreen( "Loading\\LoadingMpGame.lua" )
end

-- Settings page widgets: cloned from the Single Race copy of the custom race layout
function SrCustomRace_SetupSpinner( table_id, value, name, icon_name, sheet_name )
	local node_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_SETTINGS, "spinner_node" )
	local spinner_id = UIButtons.FindChildByName( node_id, "spinner" )
	local icon_id = UIButtons.FindChildByName( node_id, "icon" )

	Amax.ChangeText( spinner_id, name )

	if icon_name ~= nil and sheet_name ~= nil then
		UIShape.ChangeSceneName( icon_id, sheet_name )
		UIShape.ChangeObjectName( icon_id, icon_name )
	end
	UIButtons.AddTableRow( table_id, node_id, value )

	return spinner_id
end

function SrCustomRace_SetupToggle( table_id, value, name, icon_name, sheet_name )
	local node_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_SETTINGS, "toggle_node" )
	local toggle_id = UIButtons.FindChildByName( node_id, "toggle" )
	local icon_id = UIButtons.FindChildByName( node_id, "icon" )

	Amax.ChangeText( toggle_id, name )

	if icon_name ~= nil and sheet_name ~= nil then
		UIShape.ChangeSceneName( icon_id, sheet_name )
		UIShape.ChangeObjectName( icon_id, icon_name )
	end
	UIButtons.AddTableRow( table_id, node_id, value )

	return toggle_id
end
