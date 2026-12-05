#include "stdafx.h"

// [BlurRebuilt] T276: Single Race game mode. See GameModeSingleRace.h.

#include <GameLogic/GameModes/GameModeDefines.h>
#include <GameLogic/GameModes/GameModeSingleRace.h>

#include <GameLogic/Structures/LevelState.h>
#include <ui/Game/UILUA.h>

Debug::Logger &g_GameModeSingleRaceLogger( Debug::GetLogger("GameMode.SingleRace") );

namespace Game
{

C_GameModeSingleRace::C_GameModeSingleRace()
	: C_GameModeSplitScreen()
	, m_NumOpponents( E_SINGLERACE_OPPONENTS_DEFAULT )
{
	SetInternalNameAndID( "SingleRace", E_GameMode_SingleRace );
}

void C_GameModeSingleRace::OnSetupRace( lua_State* pState )
{
	C_GameModeSplitScreen::OnSetupRace( pState );

	if ( !pState || lua_type( pState, 1 ) != LUA_TTABLE )
		return;

	// The settings table is rebuilt by several screens; keep the last value when it is not present.
	if ( Lua::DataMemberType( pState, "opponents" ) == LUA_TNUMBER )
	{
		S32 sOpponents = m_NumOpponents;
		Lua::GetDataMember( pState, "opponents", sOpponents );

		if ( sOpponents < E_SINGLERACE_OPPONENTS_MIN )
			sOpponents = E_SINGLERACE_OPPONENTS_MIN;
		if ( sOpponents > E_SINGLERACE_OPPONENTS_MAX )
			sOpponents = E_SINGLERACE_OPPONENTS_MAX;

		m_NumOpponents = sOpponents;
	}

	LOGINFO( g_GameModeSingleRaceLogger, "SetupRace: %d player(s), %d opponent(s)", GetNumberOfPlayers(), m_NumOpponents );
}

const int C_GameModeSingleRace::CalculateNumberOfAIToAdd( const C_LevelState& levelState ) const
{
	if ( levelState.mRaceMode == Game::E_RaceMode_Multiplayer_Destruction )
		return 0;

	// Never go past the 20 car limit, whatever the player count
	S32 sMaxAI = E_NUM_SPLITSCREEN_TOTAL_PLAYERS_MAX - (S32)levelState.mNumCars;
	if ( sMaxAI < 0 )
		sMaxAI = 0;

	return ( m_NumOpponents < sMaxAI ) ? m_NumOpponents : sMaxAI;
}

} // namespace Game
