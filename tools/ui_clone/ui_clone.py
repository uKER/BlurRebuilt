"""Build the Single Race UI layout pack from a retail ui.bin.

The game itself builds the same pack in memory at start-up (amax/library/Ui/UiXtClones.cpp) from the
player's own gamedata\\Xt\\UI.bin, so nothing derived from retail data is shipped. This script is the
development/verification copy of that routine: it writes the pack to disk, re-reads it and checks it
with the same rules as XtFlaskImport.cpp's ValidateFlask.

    python tools/ui_clone/ui_clone.py <retail ui.bin> <out .bin> [--compare <pack dumped by the game>]

Keep CLONES in step with g_UiXtClones in UiXtClones.cpp.
"""
import argparse
import struct
import sys
import zlib

import xtflask as flask

# (retail screen record, new screen record) - names are the Lua screen paths under Screens\
CLONES = [
    ('Multiplayer\\MpSplitscreenLobby.lua',          'SinglePlayer\\SingleRace\\SrLobby.lua'),
    ('Multiplayer\\Shared\\MpCustomRace.lua',         'SinglePlayer\\SingleRace\\SrRaceSettings.lua'),
    ('Multiplayer\\Shared\\MpCustomRaceAdvanced.lua', 'SinglePlayer\\SingleRace\\SrRaceSettingsAdvanced.lua'),
    ('Multiplayer\\Shared\\MpCustomRacePowerups.lua', 'SinglePlayer\\SingleRace\\SrRaceSettingsPowerups.lua'),
    ('Shared\\Garage.lua',                            'SinglePlayer\\SingleRace\\SrGarage.lua'),
]

ID_SALT = b'BlurRebuilt.SingleRace:'


def clone_id(name, taken):
    """Record id for a clone: CRC-32 of a salted name, stepped past ids already in use (0 is invalid)."""
    xid = zlib.crc32(ID_SALT + name.encode('latin-1')) & 0xFFFFFFFF
    while xid == 0 or xid in taken:
        xid = (xid + 1) & 0xFFFFFFFF
    return xid


def clone_record(src, rec, new_name):
    """Copy a screen record and rename it. The name is the screen's first Sz8 field (UIScreen.Name at
    component 0, offset 0); every Sz8 that points at the old name is repointed to the new name, which
    is appended to the record's string block."""
    if src.handles(rec):
        # Not the case for any retail screen record; a record with handles would need its referenced
        # records carried as weak refs in the new pack.
        raise ValueError('%s holds record handles; cloning those is not supported' % rec.name())
    new = flask.Record(0, [list(c) for c in rec.components], bytes(rec.data), bytes(rec.strings))
    name_off = len(new.strings)
    new.strings += new_name.encode('latin-1') + b'\0'
    for off in src.sz8s(rec):
        if struct.unpack_from('<I', new.data, off)[0] == 0:
            struct.pack_into('<I', new.data, off, name_off)
    return new


def build_pack(src, taken_ids=()):
    taken = set(taken_ids) | {r[0] for r in src.refs}
    out = []
    for old, new in CLONES:
        rec = src.find_record(old)
        if rec is None:
            raise KeyError('screen record %s not found' % old)
        xid = clone_id(new, taken)
        taken.add(xid)
        out.append((xid, src.refs[rec.ref][1], clone_record(src, rec, new)))
    out.sort(key=lambda x: x[0])               # refs must be sorted by id (ValidateFlask)
    refs = []
    records = []
    for i, (xid, rtype, rec) in enumerate(out):
        rec.ref = i
        refs.append((xid, rtype, i))
        records.append(rec)
    return flask.write_flask(src.version, src.types, src.bases, src.fields, src.schema_strings_raw, refs, records)


def validate(blob):
    """The checks of ValidateFlask that a generated pack can fail."""
    f = flask.Flask(blob)
    last = 0
    for xid, t, r in f.refs:
        assert xid > last, 'refs not strictly increasing'
        assert t < len(f.types)
        assert r == flask.NO_RECORD or r < len(f.records)
        last = xid
    total = 0
    for rec in f.records:
        assert rec.ref < len(f.refs) and rec.components
        _, size = f.component_offsets(rec)
        assert size == len(rec.data), 'dataBytes mismatch'
        total += len(rec.data) + len(rec.strings)
    assert total == f.hdr['data'][1], 'data blob size mismatch'
    return f


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('ui_bin')
    ap.add_argument('out')
    ap.add_argument('--compare', help='pack written by the game (-dumpuiclones) to compare byte for byte')
    a = ap.parse_args()
    src = flask.Flask(open(a.ui_bin, 'rb').read())
    blob = build_pack(src)
    open(a.out, 'wb').write(blob)
    f = validate(blob)
    for (xid, t, r), rec in zip(f.refs, f.records):
        orig = src.find_record(dict((n, o) for o, n in CLONES)[rec.name()])
        same = bytes(orig.data) == bytes(rec.data) or 'name repointed'
        print('%08x %-12s %-52s data %6d strings %5d (%s)' % (xid, f.type_name(t), rec.name(), len(rec.data), len(rec.strings), same))
    if a.compare:
        other = open(a.compare, 'rb').read()
        print('game pack identical' if other == blob else 'game pack DIFFERS')
        return 0 if other == blob else 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
