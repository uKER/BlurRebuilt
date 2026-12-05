#include "stdafx.h"

#include <Network/Misc/NetDefines.h>

#include <System/Serialise/FileSystemGlobals.h>

#include <ui/Game/UILocaliser.h>
#include <ui/Graphics/Localisation/Loc.h>
#include <xt/impl/XtLocFile.h>	// [Blur2PC] kXtLocTag for the BlurRebuilt strings table

#include <GameLogic/GameData/LocData.h>
#include <GameSystems.h>

static void LoadMultiplayerTSLocFromDisk(void*)
{
	char buf[128];
	const char* pLanguageCode = UI::C_UILocaliser::Instance().GetLanguageCode();

	sprintf_s(buf, lengthof(buf), "gamedata\\xt\\Loc\\%s.loc", TITLE_STORAGE_LOC_UI_TABLE);
	if (Sys::GetDefaultFileSystem()->FileExists(buf))
		UI::C_TextStringID::LocTable().LoadMultiplayerTSFromDisk( buf, pLanguageCode );
}

Debug::Bool g_DebugLoadMultiplayerTSLocFromDiskOnStartup( "Multiplayer.Localisation.LoadMultiplayerTSLocFromDiskOnStartup", false, Debug::Persist() );
Debug::Function gDebugLoadMultiplayerTSLocFromDisk( "Multiplayer.Localisation.LoadMultiplayerTSLocFromDisk", LoadMultiplayerTSLocFromDisk, 0 );


XT_TYPE( C_LocData, "UIGameLoc" )
	XT_CALLBACK( C_LocData::SorceryCallback )
	XT_FIELD( m_UITableNames, "UITables" )
	XT_FIELD( m_GameTableNames, "GameTables" )
XT_END_TYPE

C_LocData C_LocData::m_sInstance;

// [Blur2PC] Text added by BlurRebuilt (Single Race). It is ours, not retail's, so it lives here rather than
// in a .loc file: LoadBlurRebuiltStrings builds an XTLO table from it in memory (layout: xt2
// include/xt/impl/XtLocFile.h, read by XtLocHack) and adds it to the UI loc tables before they are pushed
// into Lua, so scripts see the names in UIText like any retail string. Ids were chosen as CRC-32 of
// "BlurRebuilt.Loc:<name>" and checked against all 23 retail PC .loc files (no clash). Every language
// gets the English text for now: XtLocHack falls back to a table's first language.
namespace BlurRebuiltLoc
{
	struct S_String
	{
		XtU32			id;
		const char*		pName;
		const wchar_t*	pText;
	};

	const S_String g_Strings[] =
	{
		{ 0x27471149, "RBC_SINGLE_RACE",			L"single race" },
		{ 0x822CB4C2, "RBU_TABHELP_SINGLE_RACE",	L"Race any car on any track" },
		{ 0xC41B419B, "RBC_SR_TITLE",				L"Single Race" },
		{ 0xBD7392A6, "RBC_SR_OPPONENTS",			L"Opponents" },
		{ 0x025BB4FF, "RBU_SR_OPPONENTS_HELP",		L"Set how many AI drivers race against you, from 0 to 19" },
		{ 0xCB61F8FD, "RBU_SR_AI_HELP",				L"Set the difficulty of your AI opponents" },
	};

	const U32 kCount	= sizeof( g_Strings ) / sizeof( g_Strings[0] );
	const S32 kHandle	= 0x42524C43;	// 'BRLC'; retail tables use handles 0..n-1

	inline void Put32( U8* p, XtU32 v ) { memcpy( p, &v, 4 ); }

	void Load()
	{
		// Lookup entries sorted by name (XtLocHack::FindId), translations sorted by id (FindEntry).
		U32 byName[ kCount ];
		U32 byId[ kCount ];

		for ( U32 i = 0; i < kCount; i++ )
			byName[ i ] = byId[ i ] = i;

		for ( U32 i = 1; i < kCount; i++ )
		{
			for ( U32 j = i; j > 0 && strcmp( g_Strings[ byName[ j - 1 ] ].pName, g_Strings[ byName[ j ] ].pName ) > 0; j-- )
			{
				const U32 t = byName[ j ]; byName[ j ] = byName[ j - 1 ]; byName[ j - 1 ] = t;
			}

			for ( U32 j = i; j > 0 && g_Strings[ byId[ j - 1 ] ].id > g_Strings[ byId[ j ] ].id; j-- )
			{
				const U32 t = byId[ j ]; byId[ j ] = byId[ j - 1 ]; byId[ j - 1 ] = t;
			}
		}

		for ( U32 i = 0; i < kCount; i++ )
		{
			if ( const char* pOther = UI::C_TextStringID::LocTable().FindName( g_Strings[ i ].id ) )
				LOGERROR( UI::g_Log, DBSTR "BlurRebuilt string %s shares its id with %s", g_Strings[ i ].pName, pOther );
		}

		// File: XtLocHeader, toc block (XtLocToc, one XtLocLang, lookup XtLocTable + entries + names),
		// then the language block (XtLocTable + entries + UTF-16 texts).
		const U32 kHeaderBytes	= 16;
		const U32 kTocBytes		= 12;
		const U32 kLangBytes	= 24;

		U32 nameBytes = 0;
		U32 textBytes = 0;

		for ( U32 i = 0; i < kCount; i++ )
		{
			nameBytes += (U32)strlen( g_Strings[ i ].pName ) + 1;
			textBytes += ( (U32)wcslen( g_Strings[ i ].pText ) + 1 ) * 2;
		}

		const U32 lookupOffset	= kTocBytes + kLangBytes;
		const U32 tocSize		= lookupOffset + 8 + 8 * kCount + nameBytes;
		const U32 langOffset	= ( kHeaderBytes + tocSize + 3 ) & ~3u;
		const U32 langSize		= 8 + 8 * kCount + textBytes;
		const U32 total			= langOffset + langSize;

		U8* pFile = new U8[ total ];
		memset( pFile, 0, total );

		Put32( pFile + 0, kXtLocTag );
		Put32( pFile + 4, 1 );
		Put32( pFile + 8, kHeaderBytes );
		Put32( pFile + 12, tocSize );

		U8* pToc = pFile + kHeaderBytes;
		Put32( pToc + 0, kTocBytes );		// langOffset
		Put32( pToc + 4, 1 );				// langCount
		Put32( pToc + 8, lookupOffset );
		memcpy( pToc + kTocBytes, "en", 3 );
		Put32( pToc + kTocBytes + 16, langOffset );
		Put32( pToc + kTocBytes + 20, langSize );

		U8* pLookup = pToc + lookupOffset;
		Put32( pLookup + 0, kCount );
		Put32( pLookup + 4, 8 );

		U32 nameAt = 8 + 8 * kCount;

		for ( U32 i = 0; i < kCount; i++ )
		{
			const S_String& str = g_Strings[ byName[ i ] ];
			const U32 bytes = (U32)strlen( str.pName ) + 1;

			Put32( pLookup + 8 + 8 * i, str.id );
			Put32( pLookup + 12 + 8 * i, nameAt );
			memcpy( pLookup + nameAt, str.pName, bytes );
			nameAt += bytes;
		}

		U8* pLang = pFile + langOffset;
		Put32( pLang + 0, kCount );
		Put32( pLang + 4, 8 );

		U32 textAt = 8 + 8 * kCount;

		for ( U32 i = 0; i < kCount; i++ )
		{
			const S_String& str = g_Strings[ byId[ i ] ];
			const U32 chars = (U32)wcslen( str.pText ) + 1;

			Put32( pLang + 8 + 8 * i, str.id );
			Put32( pLang + 12 + 8 * i, textAt );

			for ( U32 c = 0; c < chars; c++ )
			{
				const U16 ch = (U16)str.pText[ c ];
				memcpy( pLang + textAt + c * 2, &ch, 2 );
			}

			textAt += chars * 2;
		}

		// LoadFromMemory copies the table and language block.
		UI::C_TextStringID::LocTable().LoadFromMemory( pFile, total, kHandle );

		delete [] pFile;
	}
}

Btl::String GetFileErrorString()
{
	Btl::String msg;
	const WCHAR* pString = UI::C_TextStringID( "PRO_DIRTY_DISC_ERROR" ).String();
	msg.Printf("%S", pString);
	return msg;
}

void C_LocData::Init()
{
	if ( m_bInitialised )
		return;

	MEMORY_TRACKER_PUSH("ui.loc");

	const char* pLanguageCode = UI::C_UILocaliser::Instance().GetLanguageCode();

	//--------------------------------------------------------------------------------------
	// Load in the UI loc table and push it into lua
	//--------------------------------------------------------------------------------------
	if ( !m_UITableNames.elements )
	{
		LOGERROR( UI::g_Log, DBSTR "No loc tables found - eek! - trying to load 'Common.loc' for the default language" );
		UI::C_TextStringID::LocTable().Load( "gamedata\\xt\\Loc\\Common.loc", NULL, NULL, 0 );
	}
	else
	{
		char buf[128];

		// load them all in
		for ( S32 i = 0; i < m_UITableNames.count; i++ )
		{
			sprintf_s(buf, lengthof(buf), "gamedata\\xt\\Loc\\%s.loc", m_UITableNames[i].Text());
			if (Sys::GetDefaultFileSystem()->FileExists(buf))
				UI::C_TextStringID::LocTable().Load( buf, pLanguageCode, NULL, i );
		}
	}

	// [Blur2PC] BlurRebuilt's own strings join the UI tables before they reach Lua
	BlurRebuiltLoc::Load();

	UI::C_TextStringID::LocTable().CreateLuaEnums( UI::g_pUILua->GetState() );

	//--------------------------------------------------------------------------------------
	// Load in the game loc tables here so that they dont get pushed into lua. As that would be bad
	//--------------------------------------------------------------------------------------
	if ( m_GameTableNames.elements )
	{
		char buf[128];

		// load them all in
		for ( S32 i = 0; i < m_GameTableNames.count; i++ )
		{
			sprintf_s(buf, lengthof(buf), "gamedata\\xt\\Loc\\%s.loc", m_GameTableNames[i].Text());
			if (Sys::GetDefaultFileSystem()->FileExists(buf))
				UI::C_TextStringID::LocTable().Load( buf, pLanguageCode, NULL, m_UITableNames.count + i );
		}
	}

	// initialise the localiser
	UI::C_UILocaliser::Instance().Init();

	Sys::SetFileReadErrorStringCallback(&GetFileErrorString);

	Game::C_GameSystems::Instance().MountPaksByLanguageCode(pLanguageCode);

	m_bInitialised = true;

	if( true == g_DebugLoadMultiplayerTSLocFromDiskOnStartup )
		LoadMultiplayerTSLocFromDisk(NULL);

	MEMORY_TRACKER_POP("ui.loc");
}

void C_LocData::Update()
{

}

bool C_LocData::ReplaceLoc( const char *locName, const U8* pMemory, const U32 size )
{
	if ( !m_bInitialised )
		return false;

	for ( S32 i = 0; i < m_UITableNames.count; ++i )
	{
		if( 0 == strcmp(locName, m_UITableNames[i].Text() ) )
		{
			UI::C_TextStringID::LocTable().Destroy( i );

			return UI::C_TextStringID::LocTable().LoadFromMemory( pMemory, size, i );
		}		
	}

	LOGERROR( UI::g_Log, DBSTR "Loc file: %s was not found in UI Tables.", locName );

	return false;
}


void C_LocData::Delete()
{
	UI::C_TextStringID::LocTable().DestroyAll();
	m_bInitialised = false;
}


// sorcery callback
void C_LocData::SorceryCallback( XtEventType type, XtRecord* pRecord, C_LocData* pLoc, XtCallbackContext* )
{
	switch ( type )
	{
		case kXtEtConstruct:
			// set the global instance
			C_LocData::Instance( *pLoc );
			break;

		case kXtEtDestruct:
			//
			break;
	}
}
