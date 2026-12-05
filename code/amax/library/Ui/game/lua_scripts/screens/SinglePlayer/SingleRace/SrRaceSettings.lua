-- [BlurRebuilt] T276: Single Race settings, basic page (track, laps, car class).
-- Built from Multiplayer\Shared\MpCustomRace.lua on its own layout copy (SinglePlayer\SingleRace\SrRaceSettings.lua).
-- The race type is fixed to Racing: destruction needs other players.
--   A: edit the selected row   RT: advanced page   B: back to the lobby

GUI =
{
	finished = false,

	current_city	= -1,
	route_index		= -1,
	point_to_point	= nil,

	table_toggle	= false,
	selection		= -1,

	options =
	{
		city		= 2,
		route		= 3,
		limit		= 4,
		class		= 5,
	},

	CanExit = function( _GUI )
		return false
	end,
}

function Init()
	AddSCUI_Elements()
	Amax.ChangeUiCamera( "Sp_3", UIGlobals.CameraLerpTime, 0 )

	StoreInfoLine()
	SetupInfoLine( UIText.INFO_A_SELECT, UIText.INFO_B_BACK_CONFIRM, UIText.INFO_RT_ADVANCED )

	GUI.helptext =
	{
		[GUI.options.city]		= UIText.MP_CRHELP_LOCATION,
		[GUI.options.route]		= UIText.MP_CRHELP_TRACK,
		[GUI.options.limit]		= UIText.MP_CRHELP_LAPS,
		[GUI.options.class]		= UIText.MP_CRHELP_CARCLASS,
	}

	GUI.table_id = SCUI.name_to_id["table"]
	GUI.limit_data = Multiplayer.GetCustomRaceLimits()

	Mp_ReadCustomRaceSettings() -- get latest settings
	UIGlobals.CustomRaceSettings.game_mode = UIEnums.MpRaceType.Racing

	SrSettings_CreateLeftColumn()
	SrSettings_CreateCentreColumn()
end

function PostInit()
	UIButtons.SetActive( SCUI.name_to_id["spinner_node"], false )
	UIButtons.SetActive( SCUI.name_to_id["item_node"], false )
	UIButtons.SetActive( SCUI.name_to_id["toggle_node"], false )

	UIButtons.ChangePanel( SetupScreenTitle( UIText.MP_CUSTOM_RACE_BASIC_TITLE, SCUI.name_to_id["centre"], "race_settings" ), UIEnums.Panel._3DAA_WORLD, true )
	GUI.helpline_id = SetupBottomHelpBar( UIText.MP_CRHELP_LOCATION )

	SrSettings_UpdateHelptext()
end

function MessageUpdate( message, arg1, arg2, arg3, arg4 )
	if SCUI_MessageUpdate( message, arg1, arg2, arg3, arg4 ) == true then
		return
	end

	if GUI.finished == true then
		return
	end

	if message == UIEnums.Message.MenuNext and arg2 == true then
		PlaySfxNext()

		GUI.table_toggle = not GUI.table_toggle
		UIButtons.ActivateTableElement( GUI.table_id, GUI.table_toggle )

	elseif message == UIEnums.Message.ButtonRightTrigger and arg2 == true then
		if UIButtons.TableElementActivated( GUI.table_id ) == false then
			SrSettings_Store()

			UISystem.PlaySound( UIEnums.SoundEffect.StickersPage )
			GoScreen( SR_SCREEN_SETTINGS_ADVANCED )
		end

	elseif message == UIEnums.Message.MenuBack and arg2 == true then
		PlaySfxBack()

		if UIButtons.TableElementActivated( GUI.table_id ) == true then
			GUI.table_toggle = false
			UIButtons.ActivateTableElement( GUI.table_id, false )
		else
			SrSettings_Store()
			PlaySfxGraphicNext()
			SingleRace_GoLobby()
		end
	end
end

function FrameUpdate( time )
	-- Rebuild the route list if the city changes
	local city_id = UIButtons.GetSelection( GUI.city_id )
	if GUI.current_city ~= city_id then
		GUI.current_city = city_id
		GUI.route_index = -1 -- force this to refresh

		SrSettings_BuildRouteList( GUI.route_id )
	end

	-- Refresh the thumbnail and route map if the route changes
	local route_index = UIButtons.GetSelectionIndex( GUI.route_id ) + 1
	if GUI.route_index ~= route_index and IsTable( GUI.routes[route_index] ) == true then
		GUI.route_index = route_index

		local point_to_point = GUI.routes[route_index].point_to_point
		if point_to_point ~= GUI.point_to_point then
			GUI.point_to_point = point_to_point

			-- force to 1 and lock out laps for point to points
			UIButtons.SetActive( UIButtons.GetNodeID( GUI.table_id, GUI.options.limit ), not point_to_point )
			UIButtons.SetSelection( GUI.limit_id, Select( point_to_point, 1, UIGlobals.CustomRaceSettings.laps ) )
		end

		Mp_RouteThumbnail( SCUI.name_to_id["thumbnail"], GUI.routes[route_index].thumbnail, 1 )

		SrSettings_UpdateTrackMap()
	end

	SrSettings_UpdateHelptext()
end

function EnterEnd()
	RestoreInfoLine()
end

function End()
end

function SrSettings_UpdateHelptext()
	local selection = UIButtons.GetTableSelection( GUI.table_id )
	if selection ~= GUI.selection then
		GUI.selection = selection

		if GUI.helptext[selection] ~= nil then
			UIButtons.ChangeText( GUI.helpline_id, GUI.helptext[selection] )
			UIButtons.TimeLineActive( "HelpFade", true, 0.5 )
		end
	end
end

function SrSettings_CreateLeftColumn()
	UIButtons.AddTableCol( GUI.table_id )

	-- laps
	GUI.limit_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.limit, UIText.MP_LAPS, "lap", "common_icons" )
	UIButtons.ClearItems( GUI.limit_id )
	for i = 1, GUI.limit_data.max_laps do
		UIButtons.AddItem( GUI.limit_id, i, "GAME_NUM_" .. i, true )
	end
	UIButtons.SetSelection( GUI.limit_id, UIGlobals.CustomRaceSettings.laps )
	Amax.SliderUpdateArrows( GUI.limit_id )

	-- car class
	GUI.class_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.class, UIText.MP_CAR_CLASS, "all_classes", "common_icons" )
	UIButtons.AddItem( GUI.class_id, UIEnums.MpVehicleClass.ClassA, UIText.MP_CLASS_A, false )
	UIButtons.AddItem( GUI.class_id, UIEnums.MpVehicleClass.ClassB, UIText.MP_CLASS_B, false )
	UIButtons.AddItem( GUI.class_id, UIEnums.MpVehicleClass.ClassC, UIText.MP_CLASS_C, false )
	UIButtons.AddItem( GUI.class_id, UIEnums.MpVehicleClass.ClassD, UIText.MP_CLASS_D, false )
	UIButtons.AddItem( GUI.class_id, UIEnums.MpVehicleClass.Any, UIText.MP_CLASS_ANY, false )
	UIButtons.SetSelection( GUI.class_id, UIGlobals.CustomRaceSettings.class )
end

function SrSettings_CreateCentreColumn()
	UIButtons.AddTableCol( GUI.table_id )

	-- cities
	GUI.city_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.city, UIText.MP_LOCATION, "location", "fe_icons" )
	SrSettings_BuildCityList( GUI.city_id )

	local city_node_id = UIButtons.GetNodeID( GUI.table_id, GUI.options.city )
	UIButtons.ChangeSize( UIButtons.FindChildByName( city_node_id, "background_box" ), 48, 6, 0 )
	UIButtons.ChangeSize( UIButtons.FindChildByName( city_node_id, "background_inner_box" ), 48, 6, 0 )

	-- routes
	GUI.route_id = SrCustomRace_SetupSpinner( GUI.table_id, GUI.options.route, UIText.MP_TRACK, "route", "fe_icons" )

	local route_node_id = UIButtons.GetNodeID( GUI.table_id, GUI.options.route )
	UIButtons.ChangeSize( UIButtons.FindChildByName( route_node_id, "background_box" ), 48, 6, 0 )
	UIButtons.ChangeSize( UIButtons.FindChildByName( route_node_id, "background_inner_box" ), 48, 6, 0 )

	SrSettings_BuildRouteList( GUI.route_id )
	GUI.current_city = UIButtons.GetSelection( GUI.city_id )
end

function SrSettings_BuildCityList( menu_id )
	GUI.cities = Multiplayer.GetCustomRaceCities( UIEnums.MpRaceType.Racing )
	UIButtons.ClearItems( menu_id )
	for i, v in ipairs( GUI.cities ) do
		UIButtons.AddItem( menu_id, v.id, v.name, false )
	end
	UIButtons.SetSelectionByIndex( menu_id, 0 )
	UIButtons.SetSelection( menu_id, UIGlobals.CustomRaceSettings.city_id )

	Amax.SliderUpdateArrows( menu_id )
end

function SrSettings_BuildRouteList( menu_id )
	GUI.routes = Multiplayer.GetCustomRaceRoutes( UIButtons.GetSelection( GUI.city_id ), UIEnums.MpRaceType.Racing )

	UIButtons.ClearItems( menu_id )
	for i, v in ipairs( GUI.routes ) do
		UIButtons.AddItem( menu_id, v.id, v.name, false )
	end
	UIButtons.SetSelectionByIndex( menu_id, 0 )
	UIButtons.SetSelection( menu_id, UIGlobals.CustomRaceSettings.route_id )

	Amax.SliderUpdateArrows( menu_id )
end

function SrSettings_UpdateTrackMap()
	local map_route_id		= SCUI.name_to_id["map_track"]
	local map_draw_id		= SCUI.name_to_id["map_track_draw"]
	local map_startline_id	= SCUI.name_to_id["map_startline"]

	local city = GUI.cities[UIButtons.GetSelectionIndex( GUI.city_id )+1]
	local route = GUI.routes[UIButtons.GetSelectionIndex( GUI.route_id )+1]

	UIButtons.SetActive( map_route_id, false )
	UIButtons.SetActive( map_draw_id, false )
	UIButtons.SetActive( map_startline_id, false )

	if IsTable( city ) == false or IsTable( route ) == false then
		return
	end

	-- ids of all shapes that need swapping
	local map_ids = { map_route_id, map_draw_id, }

	for i, v in pairs( map_ids ) do
		if UIShape.ChangeSceneName( v, city.debug_tag .. "_ui" ) == false then
			return
		end
		if UIShape.ChangeObjectName( v, route.debug_tag .. "_ui" ) == false then
			if UIShape.ChangeObjectName( v, route.debug_tag ) == false then
				return
			end
		end

		UIButtons.SetActive( v, true )
	end

	-- start line
	if UIShape.ChangeSceneName( map_startline_id, city.debug_tag .. "_ui" ) == true and UIShape.ChangeObjectName( map_startline_id, route.debug_tag .. "_start_line" ) == true then
		UIButtons.SetActive( map_startline_id, true )
	end
end

function SrSettings_Store()
	UIGlobals.CustomRaceSettings.game_mode	= UIEnums.MpRaceType.Racing
	UIGlobals.CustomRaceSettings.city_id	= UIButtons.GetSelection( GUI.city_id )
	UIGlobals.CustomRaceSettings.route_id	= UIButtons.GetSelection( GUI.route_id )
	UIGlobals.CustomRaceSettings.laps		= UIButtons.GetSelection( GUI.limit_id )
	UIGlobals.CustomRaceSettings.time		= 1
	UIGlobals.CustomRaceSettings.class		= UIButtons.GetSelection( GUI.class_id )

	SingleRace_SetupRace()
end
