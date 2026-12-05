"""Reader/writer for Bizarre Creations' XT "flask" packs (FLSK v1/v2).

Format authority: code/mercury/library/common/xt2/source/common/XtFlask.h and
source/game/XtFlaskImport.cpp (ValidateFlask, FlaskDecodeRecord, XtFlaskImport).
"""
import struct

TB_ATOM, TB_ENUM, TB_FLAGS, TB_STRUCT = range(4)
FB_ATOM, FB_ENUM, FB_FLAGS, FB_STRUCT, FB_PTR, FB_HANDLE, FB_LABEL = range(7)
CB_OBJECT, CB_PTR, CB_HANDLE = range(3)
ATOM_SZ8 = 12
ALIGN = 4
NO_RECORD = 0xFFFF
BLOBS = ('types', 'bases', 'fields', 'strings', 'refs', 'records', 'components', 'data')


def decode_strings(src):
    """XtFlaskDecodeStrings: count bytes in, count-1 decoded bytes plus a terminating NUL."""
    out = bytearray()
    prev = 0xCC
    for i in range(len(src) - 1):
        d = (prev - (src[i] ^ 0xB3)) & 0xFF
        out.append(d)
        prev = (prev + d - i) & 0xFF
    if src:
        out.append(0)
    return bytes(out)


def encode_strings(data):
    """XtFlaskEncodeStrings (in place over count bytes)."""
    out = bytearray(data)
    prev = 0xCC
    for i in range(len(out)):
        old = out[i]
        out[i] = ((prev - old) & 0xFF) ^ 0xB3
        prev = (prev + old - i) & 0xFF
    return bytes(out)


def align(n):
    return (n + ALIGN - 1) & ~(ALIGN - 1)


class Record:
    def __init__(self, ref, components, data, strings):
        self.ref = ref                  # index into Flask.refs
        self.components = components    # list of [type, count, behaviour]
        self.data = bytearray(data)     # component data (dataBytes)
        self.strings = bytearray(strings)  # decoded string bytes

    def name(self):
        """Name of a record whose first field is an Sz8 name (UIScreen.Name and similar)."""
        if len(self.data) < 4:
            return ''
        off = struct.unpack_from('<I', self.data, 0)[0]
        if off >= len(self.strings):
            return ''
        return bytes(self.strings[off:self.strings.index(b'\0', off)]).decode('latin-1')


class Flask:
    def __init__(self, blob):
        tag, self.version = struct.unpack_from('<II', blob, 0)
        if tag != 0x464C534B or self.version not in (1, 2):
            raise ValueError('not a FLSK v1/v2 pack')
        hdr = {n: struct.unpack_from('<II', blob, 8 + 8 * i) for i, n in enumerate(BLOBS)}
        self.raw = blob
        self.hdr = hdr

        def rows(name, fmt):
            off, cnt = hdr[name]
            sz = struct.calcsize(fmt)
            return [list(struct.unpack_from(fmt, blob, off + sz * i)) for i in range(cnt)]

        self.types = rows('types', '<6H')        # name, fieldCount, baseCount, behaviour, atom, size
        self.bases = rows('bases', '<2H')        # type, offset
        self.fields = rows('fields', '<3H2B')    # name, type, offset, behaviour, array
        so, sc = hdr['strings']
        self.schema_strings_raw = blob[so:so + sc]
        self.schema_strings = decode_strings(self.schema_strings_raw) if self.version == 2 else self.schema_strings_raw
        self.refs = rows('refs', '<I2H')         # id, type, record
        comps = rows('components', '<3H')
        recs = rows('records', '<4I')            # ref, componentCount, dataBytes, stringBytes
        do, dc = hdr['data']
        self.records = []
        ci = 0
        off = do
        for ref, cc, db, sb in recs:
            data = blob[off:off + db]
            sraw = blob[off + db:off + db + sb]
            s = decode_strings(sraw) if self.version == 2 else sraw
            self.records.append(Record(ref, [list(c) for c in comps[ci:ci + cc]], data, s))
            ci += cc
            off += db + sb
        # per-type first base/field index
        self.type_bases, self.type_fields = [], []
        bi = fi = 0
        for t in self.types:
            self.type_bases.append(self.bases[bi:bi + t[2]])
            self.type_fields.append(self.fields[fi:fi + t[1]])
            bi += t[2]
            fi += t[1]

    # --- schema helpers -------------------------------------------------
    def sstr(self, off):
        return self.schema_strings[off:self.schema_strings.index(b'\0', off)].decode('latin-1')

    def type_name(self, t):
        return self.sstr(self.types[t][0])

    def type_index(self, name):
        for i in range(len(self.types)):
            if self.type_name(i) == name:
                return i
        return None

    def element_bytes(self, comp):
        t, count, beh = comp
        return self.types[t][5] if beh == CB_OBJECT else 4

    def component_offsets(self, rec):
        offs, o = [], 0
        for c in rec.components:
            offs.append(o)
            o = align(o + self.element_bytes(c) * c[1])
        return offs, o

    # --- walkers ---------------------------------------------------------
    def walk_struct(self, t, base, visit):
        """Call visit(kind, offset, field_type) for every non-array handle field and Sz8 atom
        inside one object of type t at byte offset base (bases and nested structs included)."""
        for bt, boff in self.type_bases[t]:
            self.walk_struct(bt, base + boff, visit)
        if self.types[t][3] != TB_STRUCT:
            return
        for name, ft, foff, fbeh, arr in self.type_fields[t]:
            if arr:
                continue  # arrays live in their own component; that component is walked itself
            if fbeh == FB_HANDLE:
                visit('handle', base + foff, ft)
            elif fbeh == FB_STRUCT:
                self.walk_struct(ft, base + foff, visit)
            elif fbeh == FB_ATOM and self.types[ft][4] == ATOM_SZ8:
                visit('sz8', base + foff, ft)

    def walk_record(self, rec, visit):
        offs, total = self.component_offsets(rec)
        assert total == len(rec.data), 'component layout does not match dataBytes'
        for (t, count, beh), o in zip(rec.components, offs):
            esz = self.element_bytes((t, count, beh))
            for e in range(count):
                if beh == CB_HANDLE:
                    visit('handle', o + e * esz, t)
                elif beh == CB_OBJECT:
                    if self.types[t][3] == TB_STRUCT:
                        self.walk_struct(t, o + e * esz, visit)
                    elif self.types[t][3] == TB_ATOM and self.types[t][4] == ATOM_SZ8:
                        visit('sz8', o + e * esz, t)

    def handles(self, rec):
        out = []
        self.walk_record(rec, lambda k, off, t: out.append(off) if k == 'handle' else None)
        return out

    def sz8s(self, rec):
        out = []
        self.walk_record(rec, lambda k, off, t: out.append(off) if k == 'sz8' else None)
        return out

    def find_record(self, name):
        for r in self.records:
            if r.name() == name:
                return r
        return None


def write_flask(version, types, bases, fields, schema_strings_raw, refs, records):
    """Serialise a pack. records: list of Record (strings decoded; encoded here for v2)."""
    comps = [c for r in records for c in r.components]
    parts = []

    def pack_rows(fmt, rows):
        return b''.join(struct.pack(fmt, *r) for r in rows)

    blobs = {
        'types': (pack_rows('<6H', types), len(types)),
        'bases': (pack_rows('<2H', bases), len(bases)),
        'fields': (pack_rows('<3H2B', fields), len(fields)),
        'strings': (bytes(schema_strings_raw), len(schema_strings_raw)),
        'refs': (pack_rows('<I2H', refs), len(refs)),
        'records': (pack_rows('<4I', [(r.ref, len(r.components), len(r.data), len(r.strings)) for r in records]), len(records)),
        'components': (pack_rows('<3H', comps), len(comps)),
    }
    data = bytearray()
    for r in records:
        data += r.data
        data += encode_strings(r.strings) if version == 2 else r.strings
    blobs['data'] = (bytes(data), len(data))
    out = bytearray(8 + 8 * len(BLOBS))
    struct.pack_into('<II', out, 0, 0x464C534B, version)
    for i, n in enumerate(BLOBS):
        payload, count = blobs[n]
        while len(out) % ALIGN:
            out.append(0)
        struct.pack_into('<II', out, 8 + 8 * i, len(out), count)
        out += payload
    return bytes(out)
