#ifndef UIXTCLONES_H
#define UIXTCLONES_H

#ifdef _MSC_VER
#pragma once
#endif

// [Blur2PC] Single Race: the Single Race screens get layout records of their own, made at start-up as
// renamed copies of retail screen records from the player's gamedata\Xt\UI.bin and opened as a second
// pack in the UI's Xt database. Nothing derived from retail data is shipped. tools/ui_clone/ui_clone.py
// builds the same pack offline for checking.

struct XtDb;
struct XtPack;

namespace UiXtClones
{
	// Builds the clone pack from the UI.bin at pUiBinPath and opens it into db (after UI.bin is open).
	// Returns the opened pack, or NULL if UI.bin could not be read or a source record is missing.
	XtPack*	Open( const char* pUiBinPath, XtDb* db );

	// Closes the pack returned by Open (before the UI.bin pack is closed).
	void	Close( XtDb* db, XtPack* pPack );
}

#endif // UIXTCLONES_H
