-- [BlurRebuilt] T276: Single Race settings, advanced page (damage, respawn, AI difficulty, opponents, handicap).
-- Built from Multiplayer\Shared\MpCustomRaceAdvanced.lua (its split screen subset) on its own layout copy
-- (SinglePlayer\SingleRace\SrRaceSettingsAdvanced.lua). "Opponents" (0-19) replaces the split screen AI padding.
--   A: edit / toggle   LT: basic page   RT: powerups page   B: back to the lobby

GUI =
{
	finished = false,

	table_toggle = false,
	selection = -1,

	options =
	{
		damage		= 1,
		respawn		= 2,
		ai			= 5,
		opponents	= 6,
		handicap	= 8,
	},

	toggles = {},

	CanExit = function( _GUI )
		return false
	end,
}

function Init()
	AddSCUI_Elements()
	Amax.ChangeUiCamera( "Sp_3", UIGlobals.CameraLerpTime, 0 )

	StoreInfoLine()
	SetupInfoLine( UIText.INFO_A_SELECT, UIText.INFO_B_BACK_CONFIRM, UIText.INFO_LT_BASIC, UIText.INFO_RT_POWERUPS )

	GUI.helptext =
	{
		[GUI.options.damage]	= UIText.MP_CRHELP_DAMAGE,
		[GUI.options.respawn]	= UIText.MP_CRHELP_RESPAWN,
		[GUI.options.ai]		= UIText.RBU_SR_AI_HELP,
		[GUI.options.opponents]	= UIText.RBU_SR_OPPONENTS_HELP,
		[GUI.options.handicap]	= UIText.MP_CRHELP_HANDICAP,
	}

	GUI.table_id = SCUI.name_to_id["table"]

	Mp_ReadCustomRaceSettings() -- get latest settings

	SrAdvanced_CreateLeftColumn()
	SrAdvanced_CreateCentreColumn()
	SrAdvanced_CreateRightColumn()
end

function PostInit()
	UIButtons.ChangePanel( SetupScreenTitle( UIText.MP_CUSTOM_RACE_ADVANCED_TITLE, SCUI.name_to_id["centre"], "race_settings" ), UIEnums.Panel._3DAA_WORLD, true )
	GUI.helpline_id = SetupBottomHelpBar( UIText.MP_CRHELP_DAMAGE )

	SrAdvanced_UpdateHelptext()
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

		if selection == GUI.options.respawn then
			PlaySfxToggle()
			Amax.Toggle( GUI.toggles[selection] )
		else
			GUI.table_toggle = not GUI.table_toggle
			UIButtons.ActivateTableElement( GUI.table_id, GUI.table_toggle )
			PlaySfxNext()
		end

	elseif message == UIEnums.Message.ButtonRightTrigger and arg2 == true then
		if UIButtons.TableElementActivated( GUI.table_id ) == false then
			SrAdvanced_Store()

			UISystem.PlaySound( UIEnums.SoundEffect.StickersPage )
			GoScreen( SR_SCREEN_SETTINGS_POWERUPS )
		end

	elseif message == UIEnums.Message.ButtonLeftTrigger and arg2 == true then
		if UIButtons.TableElementActivated( GUI.table_id ) == false then
			SrAdvanced_Store()

			UISystem.PlaySound( UIEnums.SoundEffect.StickersPage )
			GoScreen( SR_SCREEN_SETTINGS )
		end

	elseif message == UIEnums.Message.MenuBack and arg2 == true then
		PlaySfxBack()

		if UIButtons.TableElementActivated( GUI.table_id ) == true then
			GUI.table_toggle = false
			UIButtons.ActivateTableElement( GUI.table_id, false )
		else
			SrAdvanced_Store()
			PlaySfxGraphicNext()
			SingleRace_GoLobby()
		end
	end
end

function FrameUpdate( time )
	SrAdvanced_UpdateHelptext()
end

function EnterEnd()
	RestoreInfoLine()
end

function End()
end

function SrAdvanced_UpdateHelptext()
	local selection = UIButtons.GetTableSelection( GUI.table_id )
	if selection ~= GUI.selection then
		GUI.selection = selection

		if GUI.helptext[selection] ~= nil then
			UIButtons.ChangeText( GUI.helpline_id, GUI.helptext[selection] )
			UIButtons.TimeLineActive( "HelpFade", true, 0.5 )
		end
	end
end

function SrAdvanced_CreateLeftColumn()
	UIButtons.AddTableCol( GUI.table_id )

	-- damage modes
	GUI.damage_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.damage, UIText.MP_CUSTOM_RACE_DAMAGE, "damage", "fe_icons" )
	UIButtons.AddItem( GUI.damage_id, UIEnums.MpDamageMode.Off,		UIText.MP_CUSTOM_RACE_OFF, false )
	UIButtons.AddItem( GUI.damage_id, UIEnums.MpDamageMode.Low,		UIText.MP_CUSTOM_RACE_LOW, false )
	UIButtons.AddItem( GUI.damage_id, UIEnums.MpDamageMode.Medium,	UIText.MP_CUSTOM_RACE_MEDIUM, false )
	UIButtons.AddItem( GUI.damage_id, UIEnums.MpDamageMode.High,	UIText.MP_CUSTOM_RACE_HIGH, false )
	UIButtons.AddItem( GUI.damage_id, UIEnums.MpDamageMode.OneHit,	UIText.MP_DAMAGE_MODE_ONE_HIT, false )
	UIButtons.SetSelection( GUI.damage_id, UIGlobals.CustomRaceSettings.damage )

	-- ai difficulty (no "off": 0 opponents does that)
	local ai = UIGlobals.CustomRaceSettings.ai
	if ai == nil or ai == UIEnums.MpAI.Off then
		ai = UIEnums.MpAI.Medium
	end

	GUI.ai_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.ai, UIText.MP_CUSTOM_RACE_AI, "add_ai", "common_icons" )
	UIButtons.AddItem( GUI.ai_id, UIEnums.MpAI.Easy,	UIText.MP_CUSTOM_RACE_EASY, false )
	UIButtons.AddItem( GUI.ai_id, UIEnums.MpAI.Medium,	UIText.MP_CUSTOM_RACE_MEDIUM, false )
	UIButtons.AddItem( GUI.ai_id, UIEnums.MpAI.Hard,	UIText.MP_CUSTOM_RACE_HARD, false )
	UIButtons.SetSelection( GUI.ai_id, ai )
end

function SrAdvanced_CreateCentreColumn()
	UIButtons.AddTableCol( GUI.table_id )

	-- respawn
	GUI.toggles[GUI.options.respawn] = SrCustomRace_SetupToggle( GUI.table_id, GUI.options.respawn, UIText.MP_CUSTOM_RACE_RESPAWN, "style_elimination", "common_icons" )
	UIButtons.SetSelection( GUI.toggles[GUI.options.respawn], UIGlobals.CustomRaceSettings.respawn )

	-- opponents
	GUI.opponents_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.opponents, UIText.RBC_SR_OPPONENTS, "add_ai", "common_icons" )
	for i = SR_OPPONENTS_MIN, SR_OPPONENTS_MAX do
		UIButtons.AddItem( GUI.opponents_id, i, "GAME_NUM_" .. i, true )
	end
	UIButtons.SetSelection( GUI.opponents_id, SingleRace_Globals().opponents )
	Amax.SliderUpdateArrows( GUI.opponents_id )
end

function SrAdvanced_CreateRightColumn()
	UIButtons.AddTableCol( GUI.table_id )

	-- handicap
	GUI.handicap_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.handicap, UIText.MP_CUSTOM_RACE_HANDICAP, "handicap", "common_icons" )
	UIButtons.AddItem( GUI.handicap_id, UIEnums.MpHandicap.Off,		UIText.MP_CUSTOM_RACE_OFF, false )
	UIButtons.AddItem( GUI.handicap_id, UIEnums.MpHandicap.Low,		UIText.MP_CUSTOM_RACE_LOW, false )
	UIButtons.AddItem( GUI.handicap_id, UIEnums.MpHandicap.Medium,	UIText.MP_CUSTOM_RACE_MEDIUM, false )
	UIButtons.AddItem( GUI.handicap_id, UIEnums.MpHandicap.High,	UIText.MP_CUSTOM_RACE_HIGH, false )
	UIButtons.SetSelection( GUI.handicap_id, UIGlobals.CustomRaceSettings.handicap )
end

function SrAdvanced_Store()
	UIGlobals.CustomRaceSettings.damage		= UIButtons.GetSelection( GUI.damage_id )
	UIGlobals.CustomRaceSettings.respawn	= UIButtons.GetSelection( GUI.toggles[GUI.options.respawn] )
	UIGlobals.CustomRaceSettings.ai			= UIButtons.GetSelection( GUI.ai_id )
	UIGlobals.CustomRaceSettings.handicap	= UIButtons.GetSelection( GUI.handicap_id )

	SingleRace_Globals().opponents = UIButtons.GetSelection( GUI.opponents_id )

	SingleRace_SetupRace()
end
