-- [BlurRebuilt] T276: Single Race settings, powerups page.
-- Built from Multiplayer\Shared\MpCustomRacePowerups.lua on its own layout copy
-- (SinglePlayer\SingleRace\SrRaceSettingsPowerups.lua).
--   A: edit / toggle   LT: advanced page   B: back to the lobby

GUI =
{
	finished = false,

	table_toggle = false,
	selection = -1,

	options =
	{
		powerups = 1,
		respawn	 = 2,
		random	 = 3,
		bolt	 = 4,
		shock	 = 5,
		mine	 = 6,
		nitro	 = 7,
		barge	 = 8,
		shield	 = 9,
		shunt	 = 10,
		repair	 = 11,
	},

	powerups		= {},
	powerup_toggle	= nil,

	CanExit = function( _GUI )
		return false
	end,
}

function Init()
	AddSCUI_Elements()

	Amax.ChangeUiCamera( "Sp_3", UIGlobals.CameraLerpTime, 0 )

	StoreInfoLine()
	SetupInfoLine( UIText.INFO_A_SELECT, UIText.INFO_B_BACK_CONFIRM, UIText.INFO_LT_ADVANCED )

	GUI.helptext =
	{
		[GUI.options.powerups]	= UIText.MP_CRHELP_POWERUPS,
		[GUI.options.respawn]	= UIText.MP_CRHELP_POWERUPRESPAWN,
		[GUI.options.random]	= UIText.MP_CRHELP_RANDOMPOWERUPS,
		[GUI.options.bolt]		= UIText.MP_CRHELP_BOLT,
		[GUI.options.shock]		= UIText.MP_CRHELP_SHOCK,
		[GUI.options.mine]		= UIText.MP_CRHELP_MINE,
		[GUI.options.nitro]		= UIText.MP_CRHELP_NITRO,
		[GUI.options.barge]		= UIText.MP_CRHELP_BARGE,
		[GUI.options.shield]	= UIText.MP_CRHELP_SHIELD,
		[GUI.options.shunt]		= UIText.MP_CRHELP_SHUNT,
		[GUI.options.repair]	= UIText.MP_CRHELP_REPAIR,
	}

	GUI.table_id = SCUI.name_to_id["table"]

	Mp_ReadCustomRaceSettings() -- get latest settings

	SrPowerups_CreateLeftColumn()
	SrPowerups_CreateCentreColumn()
	SrPowerups_CreateRightColumn()
end

function PostInit()
	UIButtons.ChangePanel( SetupScreenTitle( UIText.MP_CUSTOM_RACE_POWERUPS, SCUI.name_to_id["centre"], "race_settings" ), UIEnums.Panel._3DAA_WORLD, true )
	GUI.helpline_id = SetupBottomHelpBar( UIText.MP_CRHELP_POWERUPS )

	SrPowerups_UpdateHelptext()
	SrPowerups_SetDefault()
end

function MessageUpdate( message, arg1, arg2, arg3, arg4 )
	if SCUI_MessageUpdate( message, arg1, arg2, arg3, arg4 ) == true then
		return
	end

	if GUI.finished == true then
		return
	end

	if message == UIEnums.Message.MenuNext and arg2 == true then
		local selection = UIButtons.GetTableSelection( GUI.table_id )

		if selection == GUI.options.powerups or selection == GUI.options.respawn then
			GUI.table_toggle = not GUI.table_toggle
			UIButtons.ActivateTableElement( GUI.table_id, GUI.table_toggle )
			PlaySfxNext()

		elseif selection == GUI.options.random then
			PlaySfxToggle()
			Amax.Toggle( GUI.random_id )
		else
			PlaySfxToggle()
			Amax.Toggle( GUI.powerups[selection] )

			SrPowerups_SetDefault()
		end

	elseif message == UIEnums.Message.ButtonLeftTrigger and arg2 == true then
		if UIButtons.TableElementActivated( GUI.table_id ) == false then
			SrPowerups_Store()

			UISystem.PlaySound( UIEnums.SoundEffect.StickersPage )
			GoScreen( SR_SCREEN_SETTINGS_ADVANCED )
		end

	elseif message == UIEnums.Message.MenuBack and arg2 == true then
		PlaySfxBack()

		if UIButtons.TableElementActivated( GUI.table_id ) == true then
			GUI.table_toggle = false
			UIButtons.ActivateTableElement( GUI.table_id, false )
		else
			SrPowerups_Store()
			PlaySfxGraphicNext()
			SingleRace_GoLobby()
		end
	end
end

function FrameUpdate( time )
	if UIButtons.TableElementActivated( GUI.table_id ) == true then
		-- has the all on / all off / custom spinner changed
		local powerup_toggle = UIButtons.GetSelection( GUI.powerups_id )
		if powerup_toggle ~= GUI.powerup_toggle then
			GUI.powerup_toggle = powerup_toggle

			if powerup_toggle ~= 2 then
				SrPowerups_ToggleAll( powerup_toggle )
			end
		end
	end

	SrPowerups_UpdateHelptext()
end

function EnterEnd()
	RestoreInfoLine()
end

function End()
end

function SrPowerups_UpdateHelptext()
	local selection = UIButtons.GetTableSelection( GUI.table_id )
	if selection ~= GUI.selection then
		GUI.selection = selection

		if GUI.helptext[selection] ~= nil then
			UIButtons.ChangeText( GUI.helpline_id, GUI.helptext[selection] )
			UIButtons.TimeLineActive( "HelpFade", true, 0.5 )
		end
	end
end

function SrPowerups_ToggleAll( toggle )
	for i, v in pairs( GUI.powerups ) do
		UIButtons.SetSelection( v, toggle )
	end
end

function SrPowerups_SetDefault()
	local on_count = 0
	local off_count = 0

	for i, v in pairs( GUI.powerups ) do
		if UIButtons.GetSelection( v ) == 1 then
			on_count = on_count + 1
		else
			off_count = off_count + 1
		end
	end

	if on_count == 0 then
		UIButtons.SetSelection( GUI.powerups_id, 0 )		-- all off
	elseif off_count == 0 then
		UIButtons.SetSelection( GUI.powerups_id, 1 )		-- all on
	else
		UIButtons.SetSelection( GUI.powerups_id, 2 )		-- custom
	end
end

function SrPowerups_AddToggle( option, text, icon, glow )
	local id = SrCustomRace_SetupToggle( GUI.table_id, option, text, icon, "perk_icons" )
	CustomRace_SetupPowerupIcon( id, glow )
	GUI.powerups[option] = id
	return id
end

function SrPowerups_CreateLeftColumn()
	UIButtons.AddTableCol( GUI.table_id )

	local p = UIGlobals.CustomRaceSettings.powerups

	-- all on / all off / custom
	GUI.powerups_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.powerups, UIText.MP_CUSTOM_RACE_POWERUPS, "perk_option", "perk_icons" )
	UIButtons.AddItem( GUI.powerups_id, 0,		UIText.MP_CUSTOM_RACE_OFF, false )
	UIButtons.AddItem( GUI.powerups_id, 1,		UIText.MP_CUSTOM_RACE_ON, false )
	UIButtons.AddItem( GUI.powerups_id, 2,		UIText.MP_CUSTOM_RACE_CUSTOM, false )
	UIButtons.SetSelection( GUI.powerups_id, 1 )

	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.nitro,	UIText.MP_POWERUP_NITRO,	"perk_nitro",	"Nitro_Glow" ),		BoolToNumber( p.nitro ) )
	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.bolt,		UIText.MP_POWERUP_BOLT,		"perk_bolt",	"Blindfire_Glow" ),	BoolToNumber( p.bolt ) )
	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.mine,		UIText.MP_POWERUP_MINE,		"perk_mine",	"Flash_Glow" ),		BoolToNumber( p.mine ) )
end

function SrPowerups_CreateCentreColumn()
	UIButtons.AddTableCol( GUI.table_id )

	local p = UIGlobals.CustomRaceSettings.powerups

	-- powerup respawn
	GUI.respawn_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.respawn, UIText.MP_CUSTOM_RACE_POWERUP_RESPAWN, "drop_mode", "common_icons" )
	UIButtons.AddItem( GUI.respawn_id, UIEnums.MpPowerupRespawnMode.None,		UIText.MP_POWERUP_RESPAWN_MODE_NEVER, false )
	UIButtons.AddItem( GUI.respawn_id, UIEnums.MpPowerupRespawnMode.Normal,		UIText.MP_POWERUP_RESPAWN_MODE_NORMAL, false )
	UIButtons.AddItem( GUI.respawn_id, UIEnums.MpPowerupRespawnMode.Long,		UIText.MP_POWERUP_RESPAWN_MODE_LONG, false )
	UIButtons.AddItem( GUI.respawn_id, UIEnums.MpPowerupRespawnMode.VeryLong,	UIText.MP_POWERUP_RESPAWN_MODE_VERY_LONG, false )
	UIButtons.AddItem( GUI.respawn_id, UIEnums.MpPowerupRespawnMode.AlwaysOn,	UIText.MP_POWERUP_RESPAWN_MODE_ALWAYS_ON, false )
	UIButtons.SetSelection( GUI.respawn_id, UIGlobals.CustomRaceSettings.powerup_respawn )

	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.barge,	UIText.MP_POWERUP_BARGE,	"perk_barge",	"Barge_Glow" ),		BoolToNumber( p.barge ) )
	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.repair,	UIText.MP_POWERUP_REPAIR,	"perk_repair",	"Repair_Glow" ),	BoolToNumber( p.repair ) )
	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.shock,	UIText.MP_POWERUP_SHOCK,	"perk_shock",	"Shock_Glow" ),		BoolToNumber( p.shock ) )
end

function SrPowerups_CreateRightColumn()
	UIButtons.AddTableCol( GUI.table_id )

	local p = UIGlobals.CustomRaceSettings.powerups

	-- random powerups
	GUI.random_id = SrCustomRace_SetupToggle( GUI.table_id, GUI.options.random, UIText.MP_CUSTOM_RACE_RANDOM_POWERUPS, "perk_question", "perk_icons" )
	UIButtons.SetSelection( GUI.random_id, UIGlobals.CustomRaceSettings.random_powerups )

	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.shunt,	UIText.MP_POWERUP_SHUNT,	"perk_shunt",	"Shunt_Glow" ),		BoolToNumber( p.shunt ) )
	UIButtons.SetSelection( SrPowerups_AddToggle( GUI.options.shield,	UIText.MP_POWERUP_SHIELD,	"perk_shield",	"Shield_Glow" ),	BoolToNumber( p.shield ) )
end

function SrPowerups_Store()
	local p = UIGlobals.CustomRaceSettings.powerups

	UIGlobals.CustomRaceSettings.random_powerups	= UIButtons.GetSelection( GUI.random_id )
	UIGlobals.CustomRaceSettings.powerup_respawn	= UIButtons.GetSelection( GUI.respawn_id )

	p.bolt		= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.bolt] ) )
	p.barge		= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.barge] ) )
	p.nitro		= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.nitro] ) )
	p.shunt		= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.shunt] ) )
	p.shock		= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.shock] ) )
	p.repair	= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.repair] ) )
	p.mine		= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.mine] ) )
	p.shield	= NumberToBool( UIButtons.GetSelection( GUI.powerups[GUI.options.shield] ) )

	SingleRace_SetupRace()
end
