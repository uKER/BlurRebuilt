#include "StdAfx.h"

// [Blur2PC] Single Race: layout records for the Single Race screens. See UiXtClones.h.
//
// A screen's layout is a UIScreen record in gamedata\Xt\UI.bin whose Name is the Lua screen path; screens
// register themselves with UiXt::C_ScreenList when their record is constructed, so a renamed copy opened
// as a second pack is found by C_ScreenControl like any retail screen. The retail screen records hold no
// record handles (fonts and colours are referenced by name), so a copy is self-contained: same components
// and data, with Name pointing at the new name appended to the record's string block.
//
// Flask layout: code/mercury/library/common/xt2/source/common/XtFlask.h; validation and loading rules:
// source/game/XtFlaskImport.cpp (ValidateFlask, XtFlaskImport). The output must stay byte-identical to
// tools/ui_clone/ui_clone.py (keep g_UiXtClones in step with its CLONES).

#include "UiXtClones.h"

#include <xt/xtgame.h>

namespace UiXtClones
{

Debug::Logger&	g_UiXtClonesLog = Debug::GetLogger( "UI.SingleRace" );

#if PLATFORM_PC
// Writes the generated pack to the working directory for `tools/ui_clone/ui_clone.py --compare`.
Debug::Bool		g_UiXtClonesDump( "UI.SingleRace.DumpLayoutPack", false );
#endif

struct S_Clone
{
	const char*	pSource;	// retail screen record (Lua screen path)
	const char*	pName;		// new screen record
};

const S_Clone g_UiXtClones[] =
{
	{ "Multiplayer\\MpSplitscreenLobby.lua",			"SinglePlayer\\SingleRace\\SrLobby.lua" },
	{ "Multiplayer\\Shared\\MpCustomRace.lua",			"SinglePlayer\\SingleRace\\SrRaceSettings.lua" },
	{ "Multiplayer\\Shared\\MpCustomRaceAdvanced.lua",	"SinglePlayer\\SingleRace\\SrRaceSettingsAdvanced.lua" },
	{ "Multiplayer\\Shared\\MpCustomRacePowerups.lua",	"SinglePlayer\\SingleRace\\SrRaceSettingsPowerups.lua" },
	{ "Shared\\Garage.lua",								"SinglePlayer\\SingleRace\\SrGarage.lua" },
};

const U32	kCloneCount		= sizeof( g_UiXtClones ) / sizeof( g_UiXtClones[0] );
const char	kIdSalt[]		= "BlurRebuilt.SingleRace:";

// --- flask format (XtFlask.h) ------------------------------------------------------------------------

const U32	kFlaskTag		= 0x464C534B;	// 'FLSK'
const U32	kFlaskAlign		= 4;
const U32	kBlobCount		= 8;			// types, bases, fields, strings, refs, records, components, data
const U32	kHeaderBytes	= 8 + kBlobCount * 8;

enum E_Blob { E_Types, E_Bases, E_Fields, E_Strings, E_Refs, E_Records, E_Components, E_Data };

const U32	kBlobRowBytes[ kBlobCount ] = { 12, 4, 8, 1, 8, 16, 6, 1 };

const U32	kTbAtom			= 0;
const U32	kTbStruct		= 3;
const U32	kCbObject		= 0;
const U32	kCbHandle		= 2;
const U32	kAtomSz8		= 12;

inline U16 ReadU16( const U8* p )	{ U16 v; memcpy( &v, p, 2 ); return v; }
inline U32 ReadU32( const U8* p )	{ U32 v; memcpy( &v, p, 4 ); return v; }
inline void WriteU16( U8* p, U16 v ) { memcpy( p, &v, 2 ); }
inline void WriteU32( U8* p, U32 v ) { memcpy( p, &v, 4 ); }
inline U32 AlignUp( U32 n )			{ return ( n + kFlaskAlign - 1 ) & ~( kFlaskAlign - 1 ); }

// XtFlaskDecodeStrings / XtFlaskEncodeStrings (XtFlask.cpp), per record block, version 2 packs.
void DecodeStrings( U8* pDst, const U8* pSrc, U32 count )
{
	if ( count == 0 )
		return;

	U8 prev = 0xCC;

	for ( U32 i = 0; i + 1 < count; i++ )
	{
		pDst[ i ] = (U8)( prev - ( pSrc[ i ] ^ 0xB3 ) );
		prev = (U8)( prev + pDst[ i ] - i );
	}

	pDst[ count - 1 ] = 0;
}

void EncodeStrings( U8* pData, U32 count )
{
	U8 prev = 0xCC;

	for ( U32 i = 0; i < count; i++ )
	{
		const U8 old = pData[ i ];
		pData[ i ] = (U8)( ( prev - old ) ^ 0xB3 );
		prev = (U8)( prev + old - i );
	}
}

// zlib-compatible CRC-32 (ui_clone.py uses zlib.crc32).
U32 Crc32( U32 crc, const U8* pData, U32 count )
{
	crc = ~crc;

	for ( U32 i = 0; i < count; i++ )
	{
		crc ^= pData[ i ];

		for ( U32 b = 0; b < 8; b++ )
			crc = ( crc >> 1 ) ^ ( 0xEDB88320u & ( 0u - ( crc & 1u ) ) );
	}

	return ~crc;
}

struct S_Flask
{
	const U8*	pData;
	U32			length;
	U32			version;
	U32			blobOffset[ kBlobCount ];
	U32			blobCount[ kBlobCount ];
	U8*			pSchemaStrings;		// decoded schema strings

	S_Flask() : pData( NULL ), length( 0 ), version( 0 ), pSchemaStrings( NULL ) {}
	~S_Flask() { delete [] pSchemaStrings; }

	const U8*	Row( E_Blob blob, U32 index ) const		{ return pData + blobOffset[ blob ] + index * kBlobRowBytes[ blob ]; }

	U16			TypeName( U32 t ) const					{ return ReadU16( Row( E_Types, t ) + 0 ); }
	U16			TypeFieldCount( U32 t ) const			{ return ReadU16( Row( E_Types, t ) + 2 ); }
	U16			TypeBaseCount( U32 t ) const			{ return ReadU16( Row( E_Types, t ) + 4 ); }
	U16			TypeBehaviour( U32 t ) const			{ return ReadU16( Row( E_Types, t ) + 6 ); }
	U16			TypeAtom( U32 t ) const					{ return ReadU16( Row( E_Types, t ) + 8 ); }
	U16			TypeSize( U32 t ) const					{ return ReadU16( Row( E_Types, t ) + 10 ); }

	const char*	SchemaString( U32 offset ) const
	{
		return ( offset < blobCount[ E_Strings ] ) ? (const char*)pSchemaStrings + offset : "";
	}
};

bool ParseFlask( S_Flask& flask, const U8* pData, U32 length )
{
	if ( length < kHeaderBytes || ReadU32( pData ) != kFlaskTag )
		return false;

	flask.pData		= pData;
	flask.length	= length;
	flask.version	= ReadU32( pData + 4 );

	if ( flask.version != 1 && flask.version != 2 )
		return false;

	for ( U32 i = 0; i < kBlobCount; i++ )
	{
		const U32 offset	= ReadU32( pData + 8 + i * 8 );
		const U32 count		= ReadU32( pData + 12 + i * 8 );

		if ( ( offset & ( kFlaskAlign - 1 ) ) != 0 || count > 0x40000000 / kBlobRowBytes[ i ] )
			return false;

		const U32 bytes = count * kBlobRowBytes[ i ];

		if ( offset > length || bytes > length - offset )
			return false;

		flask.blobOffset[ i ]	= offset;
		flask.blobCount[ i ]	= count;
	}

	const U32 stringBytes = flask.blobCount[ E_Strings ];
	flask.pSchemaStrings = new U8[ stringBytes + 1 ];

	if ( flask.version == 2 )
		DecodeStrings( flask.pSchemaStrings, pData + flask.blobOffset[ E_Strings ], stringBytes );
	else
		memcpy( flask.pSchemaStrings, pData + flask.blobOffset[ E_Strings ], stringBytes );

	flask.pSchemaStrings[ stringBytes ] = 0;

	return true;
}

// Flask type index of the named type, or -1.
S32 FindType( const S_Flask& flask, const char* pName )
{
	for ( U32 t = 0; t < flask.blobCount[ E_Types ]; t++ )
	{
		if ( strcmp( flask.SchemaString( flask.TypeName( t ) ), pName ) == 0 )
			return (S32)t;
	}

	return -1;
}

// Flask offset of a type's own (not inherited) field, or -1.
S32 FindFieldOffset( const S_Flask& flask, U32 type, const char* pName )
{
	U32 field = 0;

	for ( U32 t = 0; t < type; t++ )
		field += flask.TypeFieldCount( t );

	for ( U32 i = 0; i < flask.TypeFieldCount( type ); i++ )
	{
		const U8* pField = flask.Row( E_Fields, field + i );

		if ( strcmp( flask.SchemaString( ReadU16( pField ) ), pName ) == 0 )
			return ReadU16( pField + 4 );
	}

	return -1;
}

struct S_Record
{
	U32			ref;			// index into the refs blob
	U32			firstComponent;
	U32			componentCount;
	const U8*	pData;
	U32			dataBytes;
	const U8*	pStrings;		// as stored (encoded in version 2)
	U32			stringBytes;
};

struct S_Clone_Out
{
	XtId		id;
	U16			refType;
	S_Record	source;
	U8*			pData;			// copy of the source data, Name repointed
	U8*			pStrings;		// decoded source strings + new name, encoded again for version 2
	U32			stringBytes;

	S_Clone_Out() : id( 0 ), refType( 0 ), pData( NULL ), pStrings( NULL ), stringBytes( 0 ) {}
	~S_Clone_Out() { delete [] pData; delete [] pStrings; }
};

U32 ElementBytes( const S_Flask& flask, const U8* pComponent )
{
	return ( ReadU16( pComponent + 4 ) == kCbObject ) ? flask.TypeSize( ReadU16( pComponent ) ) : 4;
}

// Walks the record table (as ValidateFlask does) and returns the UIScreen record named pName.
bool FindScreenRecord( const S_Flask& flask, U32 screenType, U32 nameOffset, const char* pName, S_Record& out )
{
	U32 component	= 0;
	U32 data		= flask.blobOffset[ E_Data ];
	const U32 dataEnd = data + flask.blobCount[ E_Data ];

	for ( U32 i = 0; i < flask.blobCount[ E_Records ]; i++ )
	{
		const U8* pRecord = flask.Row( E_Records, i );

		S_Record rec;
		rec.ref				= ReadU32( pRecord + 0 );
		rec.firstComponent	= component;
		rec.componentCount	= ReadU32( pRecord + 4 );
		rec.dataBytes		= ReadU32( pRecord + 8 );
		rec.stringBytes		= ReadU32( pRecord + 12 );

		if ( rec.componentCount == 0 || rec.componentCount > flask.blobCount[ E_Components ] - component )
			return false;

		if ( rec.dataBytes > dataEnd - data || rec.stringBytes > dataEnd - data - rec.dataBytes )
			return false;

		rec.pData		= flask.pData + data;
		rec.pStrings	= rec.pData + rec.dataBytes;

		component	+= rec.componentCount;
		data		+= rec.dataBytes + rec.stringBytes;

		const U8* pFirst = flask.Row( E_Components, rec.firstComponent );

		if ( ReadU16( pFirst ) != screenType || ReadU16( pFirst + 4 ) != kCbObject || rec.dataBytes < nameOffset + 4 )
			continue;

		const U32 nameString = ReadU32( rec.pData + nameOffset );

		if ( nameString >= rec.stringBytes )
			continue;

		U8* pDecoded = new U8[ rec.stringBytes ];

		if ( flask.version == 2 )
			DecodeStrings( pDecoded, rec.pStrings, rec.stringBytes );
		else
			memcpy( pDecoded, rec.pStrings, rec.stringBytes );

		pDecoded[ rec.stringBytes - 1 ] = 0;

		const bool match = ( strcmp( (const char*)pDecoded + nameString, pName ) == 0 );

		delete [] pDecoded;

		if ( match )
		{
			out = rec;
			return true;
		}
	}

	return false;
}

bool IdTaken( const S_Flask& flask, XtDb* db, const S_Clone_Out* pClones, U32 count, XtId id )
{
	if ( id == 0 )
		return true;

	// refs are sorted by id (ValidateFlask)
	S32 lo = 0;
	S32 hi = (S32)flask.blobCount[ E_Refs ] - 1;

	while ( lo <= hi )
	{
		const S32 mid = ( lo + hi ) / 2;
		const XtId midId = ReadU32( flask.Row( E_Refs, mid ) );

		if ( midId == id )
			return true;

		if ( midId < id )
			lo = mid + 1;
		else
			hi = mid - 1;
	}

	for ( U32 i = 0; i < count; i++ )
	{
		if ( pClones[ i ].id == id )
			return true;
	}

	return db && XtGetRecord( db, id ) != NULL;
}

// Builds the clone pack. Returns NULL (and logs why) on failure; the caller deletes [] the result.
U8* Build( const U8* pUiBin, U32 length, XtDb* db, U32& outLength )
{
	S_Flask flask;

	if ( !ParseFlask( flask, pUiBin, length ) )
	{
		LOGERROR( g_UiXtClonesLog, "UI.bin is not a flask pack this code can read" );
		return NULL;
	}

	const S32 screenType = FindType( flask, "UIScreen" );
	const S32 nameOffset = ( screenType >= 0 ) ? FindFieldOffset( flask, (U32)screenType, "Name" ) : -1;

	if ( screenType < 0 || nameOffset < 0 || flask.TypeBehaviour( (U32)screenType ) != kTbStruct )
	{
		LOGERROR( g_UiXtClonesLog, "UI.bin has no UIScreen.Name" );
		return NULL;
	}

	S_Clone_Out clones[ kCloneCount ];

	for ( U32 c = 0; c < kCloneCount; c++ )
	{
		S_Clone_Out& clone = clones[ c ];

		if ( !FindScreenRecord( flask, (U32)screenType, (U32)nameOffset, g_UiXtClones[ c ].pSource, clone.source ) )
		{
			LOGERROR( g_UiXtClonesLog, "UI.bin has no screen record %s", g_UiXtClones[ c ].pSource );
			return NULL;
		}

		const S_Record& src = clone.source;

		for ( U32 i = 0; i < src.componentCount; i++ )
		{
			if ( ReadU16( flask.Row( E_Components, src.firstComponent + i ) + 4 ) == kCbHandle )
			{
				// Not the case for any retail screen; such a record would need its targets as weak refs.
				LOGERROR( g_UiXtClonesLog, "%s holds record handles; not cloned", g_UiXtClones[ c ].pSource );
				return NULL;
			}
		}

		// Data: unchanged except UIScreen.Name, which points at the appended new name.
		clone.pData = new U8[ src.dataBytes ];
		memcpy( clone.pData, src.pData, src.dataBytes );
		WriteU32( clone.pData + nameOffset, src.stringBytes );

		const U32 nameBytes = (U32)strlen( g_UiXtClones[ c ].pName ) + 1;

		clone.stringBytes	= src.stringBytes + nameBytes;
		clone.pStrings		= new U8[ clone.stringBytes ];

		if ( flask.version == 2 )
			DecodeStrings( clone.pStrings, src.pStrings, src.stringBytes );
		else
			memcpy( clone.pStrings, src.pStrings, src.stringBytes );

		memcpy( clone.pStrings + src.stringBytes, g_UiXtClones[ c ].pName, nameBytes );

		if ( flask.version == 2 )
			EncodeStrings( clone.pStrings, clone.stringBytes );

		// Record id: CRC-32 of the salted name, stepped past ids in use.
		XtId id = Crc32( 0, (const U8*)kIdSalt, sizeof( kIdSalt ) - 1 );
		id = Crc32( id, (const U8*)g_UiXtClones[ c ].pName, nameBytes - 1 );

		while ( IdTaken( flask, db, clones, c, id ) )
			id++;

		clone.id		= id;
		clone.refType	= ReadU16( flask.Row( E_Refs, src.ref ) + 4 );
	}

	// Refs must be sorted by id; record i is ref i.
	U32 order[ kCloneCount ];

	for ( U32 i = 0; i < kCloneCount; i++ )
		order[ i ] = i;

	for ( U32 i = 1; i < kCloneCount; i++ )
	{
		for ( U32 j = i; j > 0 && clones[ order[ j - 1 ] ].id > clones[ order[ j ] ].id; j-- )
		{
			const U32 t = order[ j ];
			order[ j ] = order[ j - 1 ];
			order[ j - 1 ] = t;
		}
	}

	// Blob sizes. The schema (types, bases, fields, strings) is UI.bin's, copied as stored.
	U32 componentCount	= 0;
	U32 dataBytes		= 0;

	for ( U32 i = 0; i < kCloneCount; i++ )
	{
		componentCount	+= clones[ i ].source.componentCount;
		dataBytes		+= clones[ i ].source.dataBytes + clones[ i ].stringBytes;
	}

	U32 counts[ kBlobCount ];
	counts[ E_Types ]		= flask.blobCount[ E_Types ];
	counts[ E_Bases ]		= flask.blobCount[ E_Bases ];
	counts[ E_Fields ]		= flask.blobCount[ E_Fields ];
	counts[ E_Strings ]		= flask.blobCount[ E_Strings ];
	counts[ E_Refs ]		= kCloneCount;
	counts[ E_Records ]		= kCloneCount;
	counts[ E_Components ]	= componentCount;
	counts[ E_Data ]		= dataBytes;

	U32 offsets[ kBlobCount ];
	U32 total = kHeaderBytes;

	for ( U32 i = 0; i < kBlobCount; i++ )
	{
		total		= AlignUp( total );
		offsets[ i ] = total;
		total		+= counts[ i ] * kBlobRowBytes[ i ];
	}

	U8* pOut = new U8[ total ];
	memset( pOut, 0, total );

	WriteU32( pOut + 0, kFlaskTag );
	WriteU32( pOut + 4, flask.version );

	for ( U32 i = 0; i < kBlobCount; i++ )
	{
		WriteU32( pOut + 8 + i * 8, offsets[ i ] );
		WriteU32( pOut + 12 + i * 8, counts[ i ] );
	}

	for ( U32 b = E_Types; b <= E_Strings; b++ )
		memcpy( pOut + offsets[ b ], flask.pData + flask.blobOffset[ b ], counts[ b ] * kBlobRowBytes[ b ] );

	U8* pRefs		= pOut + offsets[ E_Refs ];
	U8* pRecords	= pOut + offsets[ E_Records ];
	U8* pComponents	= pOut + offsets[ E_Components ];
	U8* pData		= pOut + offsets[ E_Data ];

	for ( U32 i = 0; i < kCloneCount; i++ )
	{
		const S_Clone_Out& clone = clones[ order[ i ] ];

		WriteU32( pRefs + 0, clone.id );
		WriteU16( pRefs + 4, clone.refType );
		WriteU16( pRefs + 6, (U16)i );
		pRefs += 8;

		WriteU32( pRecords + 0, i );
		WriteU32( pRecords + 4, clone.source.componentCount );
		WriteU32( pRecords + 8, clone.source.dataBytes );
		WriteU32( pRecords + 12, clone.stringBytes );
		pRecords += 16;

		const U32 componentBytes = clone.source.componentCount * kBlobRowBytes[ E_Components ];
		memcpy( pComponents, flask.Row( E_Components, clone.source.firstComponent ), componentBytes );
		pComponents += componentBytes;

		memcpy( pData, clone.pData, clone.source.dataBytes );
		pData += clone.source.dataBytes;
		memcpy( pData, clone.pStrings, clone.stringBytes );
		pData += clone.stringBytes;
	}

	outLength = total;
	return pOut;
}

void PackOpenCallback( XtPackOpenStatus* status, void* )
{
	LOGWARN( g_UiXtClonesLog, "Single Race layout pack: %s", status->message );
}

XtPack* Open( const char* pUiBinPath, XtDb* db )
{
	if ( !db )
		return NULL;

	Sys::I_File* pFile = Sys::GetDefaultFileSystem()->Open( pUiBinPath );

	if ( !pFile )
	{
		LOGERROR( g_UiXtClonesLog, "cannot open %s", pUiBinPath );
		return NULL;
	}

	const U32 length = (U32)pFile->Length();
	U8* pUiBin = new U8[ length ];
	const bool read = pFile->Read( pUiBin, length ) ? true : false;

	delete pFile;

	U32 packLength = 0;
	U8* pPack = read ? Build( pUiBin, length, db, packLength ) : NULL;

	delete [] pUiBin;

	if ( !pPack )
		return NULL;

#if PLATFORM_PC
	if ( g_UiXtClonesDump )
	{
		FILE* f = fopen( "UI_SingleRace_layouts.bin", "wb" );

		if ( f )
		{
			fwrite( pPack, 1, packLength, f );
			fclose( f );
		}
	}
#endif

	XtPackOpenParams params;
	params.callback	= PackOpenCallback;
	params.context	= 0;

	// XtFlaskImport copies what it keeps, so the buffer can go once the pack is open.
	XtPack* pXtPack = XtPackOpen( db, pPack, packLength, &params );

	delete [] pPack;

	if ( !pXtPack )
		LOGERROR( g_UiXtClonesLog, "the Single Race layout pack did not open" );

	return pXtPack;
}

void Close( XtDb* db, XtPack* pPack )
{
	if ( db && pPack )
		XtPackClose( db, pPack );
}

} // namespace UiXtClones
