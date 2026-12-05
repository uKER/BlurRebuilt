-- [BlurRebuilt] T276: Single Race car picker.
-- Built from the Career path of Shared\Garage.lua, on its own layout copy (SinglePlayer\SingleRace\SrGarage.lua),
-- so it looks the same as the Career showroom. Differences: every career car is available (no unlocks), only
-- cars allowed by the race's car class are listed, there are no boss mods, and A starts the race.
--   A: race with this car   X: respray   B: back to the lobby

GUI =
{
	enable_respray = true,

	finished = false,
	carousel_branch = "Garage",

	save_on_exit = false,
	exit_to_game = false,

	dummy_boss_car_rank = 999,

	viewing_id_old = -1,
	viewing_id = -1,

	wait_load_time = 0.5,
	wait_load_timer = 0,
	wait_respray_time = 0.825,
	wait_respray_timer = 0,

	class_icon_names = {  },
	class_node_list_id = -1,

	colour_picker_id = -1,

	mode =
	{
		car = 0,
		colour = 1,
	},

	current_mode = 0,

	current_palette = -1,
	palette_ids = {  },

	class =
	{
		--[[
		{
			class = nil,
			cars = {  },
			ids = { node = nil, icon = nil, },
		},
		--]]
	},

	current =
	{
		class = nil,
		car = {  },
	},

	primary_colour		= "Main_1",
	secondary_colour	= "Main_1",

	CanExit = function( _GUI )
		return false
	end,
}

function Init()
	UIGlobals.SpViewingGarage = true

	AddSCUI_Elements()
	DeferCam_Init( UIEnums.ExtendedCameraType.IntoGarage, 0.1, 0.6 )
	-- Reset garage camera
	UIScreen.AddMessage( UIEnums.CutScene.StartGarageCamera )
	-- Don't allow user control for a bit longer due to long camera transitions
	UIScreen.SetScreenTimers( 0.6, 0.35 )

	StoreInfoLine()
	SetupMenuOptions()

	UISystem.PlaySound( UIEnums.SoundEffect.GarageEnter )
	UIButtons.TimeLineActive( "garage_start", true )
	UIButtons.TimeLineActive( "Hide_LightPaint", true )

	-- career (single player) resprays and car data
	GUI.resprays = GameProfile.GetResprays( false )
	GUI.sp_game_info = SinglePlayer.GameInfo()

	-- start on the car used last time, else the career's last car
	local sr = SingleRace_Globals()

	if IsNumber( sr.car_id ) == true then
		GUI.viewing_id_old = sr.car_id
	elseif IsTable( GUI.sp_game_info ) == true and IsNumber( GUI.sp_game_info.lastVehicle ) == true then
		GUI.viewing_id_old = GUI.sp_game_info.lastVehicle
	end

	GUI.viewing_id = GUI.viewing_id_old

	-- every career car, owned, filtered by the race's car class
	GUI.garage = {  }
	GUI.garage.rank = {  }
	GUI.garage.car_info = {  }
	GUI.garage.cars = SinglePlayer.VehicleInfo()

	if IsTable( GUI.garage.cars ) == false then
		GUI.garage.cars = {  }
	end

	for i, v in pairs( GUI.garage.cars ) do
		GUI.garage.car_info[ i ] = GameData.GetVehicle( i )

		if GUI.garage.car_info[ i ] == nil then
			print( "ERROR: no vehicle info for id", i )
			GUI.garage.cars[ i ] = nil

		elseif Multiplayer.IsRaceCarClassValid( i ) == false then
			GUI.garage.cars[ i ] = nil

		else
			v.own_it = true
			v.tease = false
			v.new = false
			v.allowed = true
			v.has_parent = GUI.garage.car_info[ i ].has_parent

			if v.method == "rank" then
				GUI.garage.rank[ i ] = v.rank
			else
				GUI.garage.rank[ i ] = GUI.dummy_boss_car_rank	-- boss cars after the rank cars
			end
		end
	end

	-- build lists by class
	for i, v in pairs( GUI.garage.cars ) do
		local class = GUI.garage.car_info[ i ].class

		if GUI.class[ "_" .. class ] == nil then
			local class_table = {  }
			class_table.class = class
			class_table.cars = { i }

			GUI.class[ #GUI.class + 1 ] = class_table
			GUI.class[ "_" .. class ] = #GUI.class
		else
			local c = GUI.class[ GUI.class[ "_" .. class ] ]
			c.cars[ #c.cars + 1 ] = i
		end
	end

	table.sort( GUI.class, function( a, b ) return a.class < b.class end )

	-- sort cars as the career showroom does: by unlock rank, then by order
	local sort_func = function( a, b )
		local rank_a = GUI.garage.rank[ a ] or 0
		local rank_b = GUI.garage.rank[ b ] or 0

		if rank_a == rank_b then
			local order_a = GUI.garage.cars[ a ].order or 0
			local order_b = GUI.garage.cars[ b ].order or 0

			if order_a == order_b then
				return ( a < b )
			end

			return ( order_a < order_b )
		end

		return ( rank_a < rank_b )
	end

	for i, v in ipairs( GUI.class ) do
		table.sort( v.cars, sort_func )
	end

	GUI.class_icon_names =
	{
		[ UIEnums.VehicleClass.A ] = "class_a",
		[ UIEnums.VehicleClass.B ] = "class_b",
		[ UIEnums.VehicleClass.C ] = "class_c",
		[ UIEnums.VehicleClass.D ] = "class_d",
	}

	GUI.style_names =
	{
		[ UIEnums.VehicleUiStyle.Balanced ]		= UIText.RBC_STYLE_BALANCED,
		[ UIEnums.VehicleUiStyle.Drifty ]		= UIText.RBC_STYLE_DRIFTY,
		[ UIEnums.VehicleUiStyle.VeryDrifty ]	= UIText.RBC_STYLE_VERY_DRIFTY,
		[ UIEnums.VehicleUiStyle.Grippy ]		= UIText.RBC_STYLE_GRIPPY,
		[ UIEnums.VehicleUiStyle.VeryGrippy ]	= UIText.RBC_STYLE_VERY_GRIPPY,
		[ UIEnums.VehicleUiStyle.OffRoad ]		= UIText.RBC_STYLE_OFF_ROAD,
	}

	GUI.palette_ids =
	{
		[ UIEnums.Palette.Solid ]		= SCUI.name_to_id[ "colour_solid" ],
		[ UIEnums.Palette.Metallic ]	= SCUI.name_to_id[ "colour_metallic" ],
		[ UIEnums.Palette.Pearlecent ]	= SCUI.name_to_id[ "colour_pearl" ],
		[ UIEnums.Palette.Candy ]		= SCUI.name_to_id[ "colour_candy" ],
	}

	UIScreen.BlockInputToContext( true )
end

function PostInit()
	if UIEnums.CurrentPlatform == UIEnums.Platform.PC then
		-- [Blur2PC] Keep the centered vignette exactly viewport-sized at any aspect.
		UIButtons.ChangeSize( SCUI.name_to_id[ "vignette" ], SCREEN_WIDTH, 480 )
	end

	-- as the career showroom
	UIButtons.SetActive( SCUI.name_to_id[ "sp_boss_unlocked_rb" ], true )
	UIButtons.SetActive( SCUI.name_to_id[ "sp_boss_rb" ], true )

	GUI.colour_picker_id = SCUI.name_to_id[ "colour_picker" ]

	-- list of classes
	UIButtons.AddButton( SCUI.elements[ SCUI.name_to_index[ "_class_stencil_read_on" ] ] )

	GUI.class_node_list_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_GARAGE, "_class_node_list" )
	UIButtons.SetParent( GUI.class_node_list_id, SCUI.name_to_id[ "class_dummy" ], UIEnums.Justify.MiddleCentre )

	for i, v in ipairs( GUI.class ) do
		v.ids = {  }

		local class_node_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_GARAGE, "_class_node" )
		local class_icon_id = UIButtons.FindChildByName( class_node_id, "_class_icon" )

		UIShape.ChangeObjectName( class_icon_id, GUI.class_icon_names[ v.class ] )

		UIButtons.AddListItem( GUI.class_node_list_id, class_node_id, i )

		v.ids.node = class_node_id
		v.ids.icon = class_icon_id
	end

	UIButtons.AddButton( SCUI.elements[ SCUI.name_to_index[ "_class_stencil_read_off" ] ] )

	-- list of cars for each class
	UIButtons.AddButton( SCUI.elements[ SCUI.name_to_index[ "_car_stencil_read_on" ] ] )

	for i, v in ipairs( GUI.class ) do
		local node_list_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_GARAGE, "_car_node_list" )
		UIButtons.SetParent( node_list_id, SCUI.name_to_id[ "class_dummy" ], UIEnums.Justify.TopLeft )
		v.ids.node_list = node_list_id

		for j, w in ipairs( v.cars ) do
			local car_node_id = UIButtons.CloneXtGadgetByName( SR_SCREEN_GARAGE, "_car_node" )
			local car_icon_id = UIButtons.FindChildByName( car_node_id, "_car_icon" )
			local car_name_id = UIButtons.FindChildByName( car_node_id, "_car_name" )

			local car = GUI.garage.cars[ w ]
			local car_info = GUI.garage.car_info[ w ]

			UIShape.ChangeSceneName( car_icon_id, car_info.sheet )
			UIShape.ChangeObjectName( car_icon_id, car_info.icon )
			UIButtons.ChangeText( car_name_id, car_info.name )

			UIButtons.AddListItem( node_list_id, car_node_id, j )

			UIButtons.SetActive( car_icon_id, true )
			UIButtons.SetActive( car_name_id, true )

			car.ids = {  }
			car.ids.node = car_node_id
			car.ids.icon = car_icon_id
			car.ids.name = car_name_id
		end

		UIButtons.SetParent( node_list_id, v.ids.node, UIEnums.Justify.MiddleCentre )
	end

	UIButtons.AddButton( SCUI.elements[ SCUI.name_to_index[ "_car_stencil_read_off" ] ] )

	-- start on the previous car, else the first one
	local found = false

	for i, v in ipairs( GUI.class ) do
		for j, w in ipairs( v.cars ) do
			if w == GUI.viewing_id_old then
				UIButtons.SetSelection( GUI.class_node_list_id, i )
				UIButtons.SetSelection( v.ids.node_list, j )
				found = true
				break
			end
		end

		if found == true then
			break
		end
	end

	if found == false and #GUI.class > 0 and #GUI.class[ 1 ].cars > 0 then
		GUI.viewing_id_old = GUI.class[ 1 ].cars[ 1 ]
		UIButtons.SetSelection( GUI.class_node_list_id, 1 )
		UIButtons.SetSelection( GUI.class[ 1 ].ids.node_list, 1 )
	end

	-- disable car upgrades and palette unlocks, as the career showroom
	UIButtons.SetActive( SCUI.name_to_id[ "stat_challenges_title" ], false, true )
	UIButtons.SetActive( SCUI.name_to_id[ "colour_lock" ], false )
	UIButtons.SetXtVar( GUI.colour_picker_id, "disable_additional_palettes", true )
	UIButtons.SetActive( SCUI.name_to_id[ "palette_dummy" ], false, true )

	if #GUI.class == 0 then
		print( "SrGarage: no cars for this car class" )
		return
	end

	-- initial update
	SrGarage_CheckForClassChange( true )

	UIButtons.TimeLineActive( "Hide_Carousel", true )

	local car = SrGarage_GetSelectedCar()
	GUI.viewing_id = car.id
	GUI.wait_load_timer = GUI.wait_load_time
	GUI.wait_respray_timer = GUI.wait_load_time

	Amax.ResetChromeVehicleGarageCheat()

	UIButtons.SetActive( SCUI.name_to_id[ "unlock_rank_icon" ], false )
	UIButtons.SetActive( SCUI.name_to_id[ "unlock_rank_icon_sp" ], true )
end

function StartLoop( time )
	SrGarage_UpdateCamera( time )
end

function MessageUpdate( message, arg1, arg2, arg3, arg4 )
	if GUI.finished == true then
		return
	end

	if #GUI.class == 0 then
		if message == UIEnums.Message.MenuBack then
			PlaySfxBack()
			SrGarage_End( false )
		end
		return
	end

	if GUI.current_mode == GUI.mode.car then
		if message == UIEnums.Message.MenuNext then
			SrGarage_End( true )

		elseif message == UIEnums.Message.MenuBack then
			SrGarage_End( false )

		elseif message == UIEnums.Message.ButtonX then
			if GUI.enable_respray == false or GUI.wait_respray_timer < GUI.wait_respray_time then
				return
			end

			local car, car_info = SrGarage_GetSelectedCar()

			if car_info.respray == true then
				PlaySfxNext()
				SrGarage_UpdateCurrentMode( GUI.mode.colour )
			end
		end

	elseif GUI.current_mode == GUI.mode.colour then
		if message == UIEnums.Message.MenuNext then
			UISystem.PlaySound( UIEnums.SoundEffect.GarageReSpray )
			GUI.save_on_exit = true
			SrGarage_RespraySetToProfile()
			Amax.CheckStickerProgress( UIEnums.StickerType.ResprayFirstCar )
			SrGarage_UpdateCurrentMode( GUI.mode.car )

		elseif message == UIEnums.Message.MenuBack then
			PlaySfxBack()

			SrGarage_RespraySetFromProfile( true )
			SrGarage_UpdateCurrentMode( GUI.mode.car )

		elseif message == UIEnums.Message.ButtonX then
			UISystem.PlaySound( UIEnums.SoundEffect.GarageReSpray )

			GUI.save_on_exit = true
			SrGarage_ResprayRevert()
			SrGarage_UpdateCurrentMode( GUI.mode.car )
		end
	end
end

function FrameUpdate( time )
	if #GUI.class == 0 then
		return
	end

	SrGarage_UpdateCamera( time )

	SrGarage_CheckForClassChange()
	SrGarage_CheckForCarChange()

	SrGarage_UpdateWaitLoadTimer( time )
end

function EndLoop( time )
	--
end

function EnterEnd()
	UISystem.PlaySound( UIEnums.SoundEffect.GarageExit )
	UIButtons.TimeLineActive( "garage_start", false )
	UIButtons.TimeLineActive( "Show_Garage", false )
	UIButtons.TimeLineActive( "Hide_LightPaint", false )
	RestoreInfoLine()

	if GUI.exit_to_game ~= true then
		Amax.ChangeEnvironmentSettings( false )
	end
end

function End()
	UIGlobals.SpViewingGarage = false
end

function SrGarage_CheckForClassChange( force )
	local class_selection = UIButtons.GetSelection( GUI.class_node_list_id )

	if class_selection ~= GUI.current.class or force == true then
		for i, v in ipairs( GUI.class ) do
			UIButtons.SetSelected( v.ids.node_list, ( i == class_selection ) )
			UIButtons.SetActive( v.ids.node_list, ( ( i == class_selection ) or ( i == GUI.current.class ) ) )
		end

		if GUI.current.class == nil then
			GUI.current.class = class_selection
		end

		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_top" ], "more", ( class_selection ~= 1 ) )
		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_top" ], "push", ( class_selection < GUI.current.class ), 0 )
		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_bottom" ], "more", ( class_selection ~= #GUI.class ) )
		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_bottom" ], "push", ( class_selection > GUI.current.class ), 0 )

		GUI.current.class = class_selection

		if force ~= true then
			GUI.wait_load_timer = 0
			GUI.wait_respray_timer = 0
		end

		SrGarage_CheckForCarChange( true )
	end
end

function SrGarage_CheckForCarChange( force )
	local car_selection = UIButtons.GetSelection( GUI.class[ GUI.current.class ].ids.node_list )

	if car_selection ~= GUI.current.car[ GUI.current.class ] or force == true then
		if GUI.current.car[ GUI.current.class ] == nil then
			GUI.current.car[ GUI.current.class ] = car_selection
		end

		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_left" ], "more", ( car_selection ~= 1 ) )
		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_left" ], "push", ( car_selection < GUI.current.car[ GUI.current.class ] ), 0 )
		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_right" ], "more", ( car_selection ~= #GUI.class[ GUI.current.class ].cars ) )
		UIButtons.PrivateTimeLineActive( SCUI.name_to_id[ "arrow_right" ], "push", ( car_selection > GUI.current.car[ GUI.current.class ] ), 0 )

		GUI.current.car[ GUI.current.class ] = car_selection

		if force ~= true then
			GUI.wait_load_timer = 0
			GUI.wait_respray_timer = 0
		end

		SrGarage_UpdateStats()
	end
end

function SrGarage_GetSelectedCar()
	local id = GUI.class[ GUI.current.class ].cars[ GUI.current.car[ GUI.current.class ] ]
	return GUI.garage.cars[ id ], GUI.garage.car_info[ id ]
end

function SrGarage_UpdateStats()
	local car, car_info = SrGarage_GetSelectedCar()

	-- manufacturer badge
	local man_square_id = SCUI.name_to_id[ "stat_man_square" ]
	local man_rect_id = SCUI.name_to_id[ "stat_man_rect" ]
	local man_lock_id = SCUI.name_to_id[ "stat_man_lock" ]

	UIButtons.SetActive( man_lock_id, false )

	if car_info.man_texture_square == true then
		UIButtons.SetActive( man_square_id, true )
		UIButtons.SetActive( man_rect_id, false )
		UIButtons.ChangeTexture( { filename = car_info.man_texture }, 0, man_square_id )
	else
		UIButtons.SetActive( man_square_id, false )
		UIButtons.SetActive( man_rect_id, true )
		UIButtons.ChangeTexture( { filename = car_info.man_texture }, 0, man_rect_id )
	end

	local class_icon_id = SCUI.name_to_id[ "stat_class_icon" ]
	local car_name_id = SCUI.name_to_id[ "stat_car_name" ]

	UIShape.ChangeObjectName( class_icon_id, GUI.class_icon_names[ car_info.class ] )
	UIButtons.ChangeText( car_name_id, car_info.name )
	UIButtons.ChangeColour( car_name_id, "Main_White" )
	UIButtons.ChangeColour( class_icon_id, GUI.primary_colour )

	-- stats
	UIButtons.ChangeText( SCUI.name_to_id[ "stat_style_text" ], GUI.style_names[ car_info.style ] )

	Amax.SetChickletsValue( SCUI.name_to_id[ "chick_acceleration" ], car_info.acceleration )
	Amax.SetChickletsValue( SCUI.name_to_id[ "chick_speed" ], car_info.speed )
	Amax.SetChickletsValue( SCUI.name_to_id[ "chick_off_road" ], car_info.stability )
	Amax.SetChickletsValue( SCUI.name_to_id[ "chick_difficulty" ], car_info.difficulty )
	Amax.SetChickletsValue( SCUI.name_to_id[ "chick_health" ], car_info.strength )

	UIButtons.TimeLineActive( "locked_on", false )
	UIButtons.TimeLineActive( "boss_locked_on", false )
	UIButtons.TimeLineActive( "stats_off", false )
	UIButtons.TimeLineActive( "not_allowed_on", false )

	SrGarage_UpdateCarInfoLines()
end

function SrGarage_UpdateCarInfoLines()
	local car, car_info = SrGarage_GetSelectedCar()

	local options = {  }

	options[ #options + 1 ] = UIText.INFO_A_SELECT
	options[ #options + 1 ] = UIText.INFO_B_BACK

	if GUI.enable_respray == true and car_info.respray == true then
		options[ #options + 1 ] = UIText.INFO_SPRAY_X
	end

	SetupInfoLine( unpack( options ) )
end

function SrGarage_UpdateWaitLoadTimer( time )
	if GUI.wait_respray_timer <= GUI.wait_respray_time then
		GUI.wait_respray_timer = GUI.wait_respray_timer + time
	end

	if GUI.wait_load_timer >= GUI.wait_load_time then
		return
	end

	GUI.wait_load_timer = GUI.wait_load_timer + time

	if GUI.wait_load_timer < GUI.wait_load_time then
		return
	end

	-- load in the new car
	local car = SrGarage_GetSelectedCar()

	if car.id == GUI.viewing_id then
		return
	end

	SrGarage_LoadCar( car )
	GUI.viewing_id = car.id
end

function SrGarage_UpdateCurrentMode( new_mode )
	if new_mode == GUI.current_mode then
		return
	end

	-- turn off current mode
	if GUI.current_mode == GUI.mode.car then
		UIButtons.SetSelected( GUI.class_node_list_id, false )
		UIButtons.SetSelected( GUI.class[ GUI.current.class ].ids.node_list, false )
		UIButtons.TimeLineActive( "more", false ) -- arrows

	elseif GUI.current_mode == GUI.mode.colour then
		UIButtons.TimeLineActive( "colour_on", false )
		UIButtons.SetSelected( GUI.colour_picker_id, false )
		RestoreInfoLine()
	end

	GUI.current_mode = new_mode

	-- turn on new mode
	if new_mode == GUI.mode.car then
		UIButtons.SetSelected( GUI.class_node_list_id, true )
		UIButtons.SetSelected( GUI.class[ GUI.current.class ].ids.node_list, true )
		SrGarage_CheckForClassChange( true ) -- arrows

	elseif new_mode == GUI.mode.colour then
		UIButtons.TimeLineActive( "colour_on", true )
		UIButtons.SetSelected( GUI.colour_picker_id, true )
		StoreInfoLine()
		SetupInfoLine( UIText.INFO_A_SELECT, UIText.INFO_B_BACK, UIText.INFO_REVERT_MAN_X )
		SrGarage_RespraySetFromProfile()
	end
end

-- confirm == true: race with the selected car; false: back to the lobby
function SrGarage_End( confirm )
	if #GUI.class == 0 then
		-- GoScreen (in SingleRace_GoLobby) marks the screen finished; setting it here would stop the change
		UIButtons.TimeLineActive( "Hide_Carousel", false )
		SingleRace_GoLobby()
		return
	end

	local car, car_info = SrGarage_GetSelectedCar()

	if confirm == true then
		UISystem.PlaySound( UIEnums.SoundEffect.GarageSelectVehicle )

		-- make sure the car on screen is the one we race
		if car.id ~= GUI.viewing_id then
			SrGarage_LoadCar( car )
			GUI.viewing_id = car.id
		end

		local colour_id = 0
		local respray = GUI.resprays[ car.id ]

		if car_info.respray == true and IsTable( respray ) == true and IsNumber( respray.id_xt ) == true then
			colour_id = respray.id_xt
		end

		if GUI.save_on_exit == true then
			StartAsyncSave()
		end

		GUI.finished = true
		GUI.exit_to_game = true

		SingleRace_LoadRace( car.id, colour_id )
	else
		PlaySfxBack()

		-- put the car that was on screen before back
		if GUI.viewing_id ~= GUI.viewing_id_old and GUI.viewing_id_old ~= -1 then
			Amax.LoadCar( GUI.viewing_id_old, false, false, nil )
			GUI.viewing_id = GUI.viewing_id_old
		end

		if GUI.save_on_exit == true then
			StartAsyncSave()
		end

		UIButtons.TimeLineActive( "Hide_Carousel", false )
		SingleRace_GoLobby()
	end
end

function SrGarage_RespraySetFromProfile( backing_out )
	local car = SrGarage_GetSelectedCar()
	local respray = GUI.resprays[ car.id ]

	if respray == nil then
		Amax.SetColourPickerFromRespray( GUI.colour_picker_id, 0, 0, false )
		Amax.ResprayCar( Select( backing_out, -1, GUI.colour_picker_id ) )
	else
		Amax.SetColourPickerFromRespray( GUI.colour_picker_id, respray.id_xt, respray.index, false )
		Amax.ResprayCar( GUI.colour_picker_id )
	end
end

function SrGarage_RespraySetToProfile()
	local car = SrGarage_GetSelectedCar()
	local id_xt_, index_ = Amax.ResprayCar( GUI.colour_picker_id, car.id, false )
	GUI.resprays[ car.id ] = { id_xt = id_xt_, index = index_, }
end

function SrGarage_ResprayRevert()
	local car = SrGarage_GetSelectedCar()
	Amax.ResprayCar( -1, car.id, false )
	GUI.resprays[ car.id ] = nil
end

function SrGarage_UpdateCamera( time )
	if DeferCam_Update( time ) == true then
		if #GUI.class > 0 then
			SrGarage_LoadCar( SrGarage_GetSelectedCar() )
		end

		Amax.ChangeEnvironmentSettings( true )
	end
end

function SrGarage_LoadCar( car )
	Amax.LoadCar( car.id, false, false, nil )
end
