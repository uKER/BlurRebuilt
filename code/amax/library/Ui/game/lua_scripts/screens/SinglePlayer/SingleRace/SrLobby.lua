-- [BlurRebuilt] T276: Single Race lobby.
-- Built from the split screen lobby (Multiplayer\MpSplitscreenLobby.lua) for one player, on its own layout
-- copy (SinglePlayer\SingleRace\SrLobby.lua). Opened as the "single race" app of the Single Player carousel.
--   A: car picker (SrGarage)   X: race settings   Y: reset scores   B: close (handled by SpMain through CanExit)

GUI =
{
	finished = false,
	ready = false,		-- set in PostInit; a B press that brought us here must not close the app
	race_overview_id = -1,

	pad_icons_uv =
	{
		{
			filename = "xbox360_buttons",
			pos = { u = 0.75, v = 0.75 },
			size = { u = 0.125, v = 0.125 },
		},
		{
			filename = "xbox360_buttons",
			pos = { u = 0, v = 0.875 },
			size = { u = 0.125, v = 0.125 },
		},
		{
			filename = "xbox360_buttons",
			pos = { u = 0.125, v = 0.875 },
			size = { u = 0.125, v = 0.125 },
		},
		{
			filename = "xbox360_buttons",
			pos = { u = 0.875, v = 0.75 },
			size = { u = 0.125, v = 0.125 },
		},
	},

	-- B is sent to SpMain, which asks this before closing the app
	CanExit = function( _GUI )
		if _GUI.ready ~= true or _GUI.finished == true or SubScreenActive() == true or UIScreen.IsPopupActive() == true then
			return false
		end

		SingleRace_Leave()
		return true
	end,
}

function Init()
	AddSCUI_Elements()
	Amax.ChangeUiCamera( UIGlobals.CameraNames.MpLobby, UIGlobals.CameraLerpTime, 0 )

	UIShape.ChangeObjectName( SCUI.name_to_id["playlist_icon"], "misc" )
	UIButtons.ChangeText( SCUI.name_to_id["playlist_name"], UIText.RBC_SR_TITLE )

	StoreInfoLine()
	SetupInfoLine( UIText.INFO_A_NEXT, UIText.INFO_B_BACK, UIText.INFO_RACE_SETTINGS, UIText.INFO_RESET_SCORES_Y )
end

function PostInit()
	-- one player frame, from this screen's own layout
	local frame_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_LOBBY, "frame" )

	UIButtons.ChangePosition( frame_id, 0, 0, 0 )
	UIButtons.SetParent( frame_id, SCUI.name_to_id["left"], UIEnums.Justify.TopLeft )

	local p_table = UIGlobals.Splitscreen.players[ 1 ]
	local pad = Profile.GetPrimaryPad()

	if IsTable( p_table ) == true and IsNumber( p_table.pad ) == true then
		pad = p_table.pad
	end

	local name_id = UIButtons.FindChildByName( frame_id, "name" )
	local wins_id = UIButtons.FindChildByName( frame_id, "wins" )
	local points_id = UIButtons.FindChildByName( frame_id, "points" )
	local gamer_id = UIButtons.FindChildByName( frame_id, "gamer_picture" )

	UIButtons.ChangeText( name_id, "PROFILE_PAD" .. pad .. "_NAME" )
	UIButtons.ChangeText( wins_id, "MPL_SPLITSCREEN0_WINS_TOTAL" )
	UIButtons.ChangeText( points_id, "MPL_SPLITSCREEN0_POINTS_TOTAL" )

	UIButtons.ChangeColour( frame_id, UIGlobals.Splitscreen.colours[ pad ] )
	UIButtons.ChangeColour( name_id, UIGlobals.Splitscreen.colours[ pad ] )
	UIButtons.ChangeColour( gamer_id, "!255 255 255 255" )

	UIButtons.SetAlphaIntensity( gamer_id, nil, 1.0 )
	UIButtons.SetAlphaIntensity( name_id, nil, 1.0 )
	UIButtons.SetAlphaIntensity( frame_id, nil, 1.0 )
	LocalGamerPicture( gamer_id, pad )

	local pad_id = UIButtons.FindChildByName( frame_id, "pad_icon" )
	if IsTable( GUI.pad_icons_uv[ pad + 1 ] ) == true then
		UIButtons.ChangeTexture( GUI.pad_icons_uv[ pad + 1 ], 0, pad_id )
		UIButtons.SetActive( pad_id, true )
	end

	GUI.frame_id = frame_id

	-- race information
	GUI.race_overview_id = SCUI.name_to_id["race_overview_node"]
	Mp_RefreshRaceOverview( GUI.race_overview_id, Multiplayer.GetCurrentRace() )

	-- the layout's own template frame
	UIButtons.SetActive( SCUI.name_to_id["frame"], false, true )

	GUI.ready = true
end

function FrameUpdate()
	--
end

function MessageUpdate( message, arg1, arg2, arg3, arg4 )
	if SCUI_MessageUpdate( message, arg1, arg2, arg3, arg4 ) == true then
		return
	end

	if GUI.finished == true or SubScreenActive() == true then
		return
	end

	if message == UIEnums.Message.MenuNext and arg2 == true then
		PlaySfxNext()
		GoScreen( SR_SCREEN_GARAGE )

	elseif message == UIEnums.Message.ButtonX and arg2 == true then
		UISystem.PlaySound( UIEnums.SoundEffect.Filter )
		PlaySfxGraphicBack()
		GoScreen( SR_SCREEN_SETTINGS )

	elseif message == UIEnums.Message.ButtonY and arg2 == true then
		SetupCustomPopup( UIEnums.CustomPopups.SplitscreenResetScores )
	end
end

function EnterEnd()
	local race = Multiplayer.GetCurrentRace()
	Amax.LoadTextureClone( race.thumbnail )
	UIButtons.TimeLineActive( "lobby_fade", true )

	RestoreInfoLine()
end

function End()
	--
end
