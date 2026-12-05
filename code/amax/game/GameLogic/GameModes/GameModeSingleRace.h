#ifndef GAMEMODE_SINGLERACE_H
#define GAMEMODE_SINGLERACE_H

#ifdef _MSC_VER
#pragma once
#endif

// [BlurRebuilt] T276: Single Race game mode.
//
// An offline race started from the Single Player menu: one local player, any track, any career car,
// and 0-19 AI opponents. It runs the race through the split screen machinery (custom race play mode,
// level state from the "players" table, local scoring and results), so it derives from the split screen
// mode and only changes how many AI cars are added.

#include <GameLogic/GameModes/GameModeSplitScreen.h>

namespace Game
{

enum E_SINGLERACE_OPPONENTS
{
	E_SINGLERACE_OPPONENTS_MIN		= 0,
	E_SINGLERACE_OPPONENTS_MAX		= 19,	// 1 player + 19 AI = 20 cars, the level state / AI character limit
	E_SINGLERACE_OPPONENTS_DEFAULT	= 19,
};

class C_GameModeSingleRace : public C_GameModeSplitScreen
{
public:
	C_GameModeSingleRace();

	S32		GetNumberOfOpponents() const { return m_NumOpponents; }

protected:
	void	OnSetupRace( lua_State* pState );

	/// Single race uses the opponent count chosen in the race settings instead of the split screen padding table.
	const int CalculateNumberOfAIToAdd( const C_LevelState& levelState ) const;

private:
	S32		m_NumOpponents;
};

} // namespace Game

#endif // GAMEMODE_SINGLERACE_H
