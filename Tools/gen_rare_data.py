"""Builds Modules/QOL/RareAlert/RareData.lua: the rare NPCs of WoW: Forever.

Source: RareScanner for Forever (maqjav, Maggie Wazosky), version given on
the command line: Tables/NpcInfoTables.lua (zones, spawn points, level),
Tables/NpcSpawnInfoTables.lua (respawn times), the English names from the
comments. Usage:
    python3 -I Tools/gen_rare_data.py <RareScanner folder> <version> <out.lua>
"""
import re, sys
import lupa

root, version, out = sys.argv[1], sys.argv[2], sys.argv[3]
lua = lupa.LuaRuntime()
private = lua.eval("{}")
for f in ("Tables/NpcInfoTables.lua", "Tables/NpcSpawnInfoTables.lua", "Tables/ZoneTables.lua"):
    lua.eval("function(p, priv) local fn = assert(loadfile(p)); fn('RareScanner', priv) end")(f"{root}/{f}", private)
info, spawn = private.NPC_INFO, private.NPC_SPAWN_INFO

# English names: the comment ending each entry, given to the last entry
# opened at the table's top level (one tab in).
names, cur = {}, None
for line in open(f"{root}/Tables/NpcInfoTables.lua", encoding="utf-8"):
    m = re.match(r"^\t\[(\d+)\] = \{", line)
    if m:
        cur = int(m.group(1))
    c = re.search(r"\};\s*--\s*(.+?)\s*$", line)
    if c and cur is not None and cur not in names:
        names[cur] = c.group(1)

def lstr(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

def spots(z):
    pts = []
    ov = z.overlay
    if ov:
        for i in range(1, len(ov) + 1):
            a, b = str(ov[i]).split("-")
            pts.append(a.zfill(4) + b.zfill(4))
    elif z.x and z.y:
        pts.append(str(int(z.x)).zfill(4) + str(int(z.y)).zfill(4))
    return pts

rows, skipped = [], 0
for npc in sorted(int(k) for k in info.keys()):
    e = info[npc]
    name = names.get(npc, "?")
    if "DNT" in name or "Test Creature" in name:
        skipped += 1
        continue
    zones = []
    zid = e.zoneID
    if lua.eval("type")(zid) == "table":
        for mid in sorted(int(k) for k in zid.keys()):
            z = zid[mid]
            zones.append((mid, int(z.x or 0), int(z.y or 0), spots(z)))
    elif zid and int(zid) > 0:
        zones.append((int(zid), int(e.x or 0), int(e.y or 0), spots(e)))
    parts = [f"n = {lstr(name)}"]
    if e.level: parts.append(f"l = {int(e.level)}")
    if zones:
        zs = []
        for mid, x, y, pts in zones:
            zs.append("[%d] = { %d, %d, %s }" % (mid, x, y, lstr("".join(pts))))
        parts.append("z = { " + ", ".join(zs) + " }")
    s = spawn[npc] if spawn else None
    if s:
        if s.exact: parts.append(f"r = {{ {int(s.exact)}, {int(s.exact)} }}")
        elif s.min: parts.append(f"r = {{ {int(s.min)}, {int(s.max or s.min)} }}")
        if s.event: parts.append("ev = true")
    rows.append(f"    [{npc}] = {{ {', '.join(parts)} }},")

dungeons = []
for k in sorted(int(k) for k in private.DUNGEONS_IDS.keys()):
    dungeons.append(f"    [{k}] = {lstr(private.DUNGEONS_IDS[k])},")

head = f'''-- =====================================================================
-- Modules/QOL/RareAlert/RareData.lua -- the rare NPCs of WoW: Forever
-- (generated: Tools/gen_rare_data.py, from RareScanner {version})
--
-- From RareScanner for Forever (maqjav, Maggie Wazosky), thanks to them.
--   [npcID] = {{ n = English name (the client gives the localized one),
--              l = level, z = {{ [uiMapID] = {{ x, y, spots }} }} (x / y in
--              0-10000; spots: every known spawn point, 8 digits each:
--              xxxxyyyy), r = {{ min, max }} respawn in seconds,
--              ev = true when an event or a summon brings it }}
-- Map IDs over 100000 are dungeons (RareData.dungeons), no world map.
-- =====================================================================

TomoMod_RareData = {{
'''
tail = "\n}\n\nTomoMod_RareData_Dungeons = {\n" + "\n".join(dungeons) + "\n}\n"
open(out, "w", encoding="utf-8").write(head + "\n".join(rows) + tail)
print("rares:", len(rows), "skipped:", skipped, "named:", sum(1 for r in rows if 'n = "?"' not in r))
