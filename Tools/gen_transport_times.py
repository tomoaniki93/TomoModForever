"""Builds Modules/QOL/Forever/TransportTimesData.lua: the timetable of every
boat, zeppelin and airship of WoW: Forever.

Source: ShortestPathForever's Data/Routes.lua (cjber, GPL-3.0), itself made
from wago.tools TaxiPathNode (build 1.60.1.71139) and the CMaNGOS
mangos-classic transport model. Usage:
    python3 -I Tools/gen_transport_times.py <ShortestPathForever/Data/Routes.lua> <out.lua>
"""
import sys
import lupa

src, out = sys.argv[1], sys.argv[2]
lua = lupa.LuaRuntime()
ns = lua.eval("{}")
chunk = lua.eval("function(path) return assert(loadfile(path)) end")(src)
chunk("ShortestPathForever", ns)
docks, routes = ns.Docks, ns.Routes

def num(v):
    v = float(v)
    return str(int(v)) if v == int(v) else ("%.1f" % v)

lines = []
for rid in sorted(int(k) for k in routes.keys()):
    r = routes[rid]
    fac = {"Horde": '"H"', "Alliance": '"A"'}.get(r.faction, "nil")
    stops = []
    for i in range(1, len(r.stops) + 1):
        s = r.stops[i]
        d = docks[s.dock]
        stops.append("{ %d, %s, %s, %d, %d }" % (d.map, num(d.x), num(d.y), s.arrive, s.depart))
    frames = []
    for i in range(1, len(r.frames) + 1):
        f = r.frames[i]
        vals = [f[1], f[2], f[3], f[4], f[5]]
        txt = "{ %d, %d, %d, %s, %s%s }" % (vals[0], vals[1], vals[2], num(vals[3]), num(vals[4]), ", 1" if f[6] else "")
        frames.append(txt)
    lines.append("    [%d] = { kind = \"%s\", faction = %s, period = %d,\n        stops = { %s },\n        frames = {\n            %s,\n        } }," % (
        rid, r.kind, fac, r.period, ", ".join(stops), ",\n            ".join(frames)))

head = '''-- =====================================================================
-- Modules/QOL/Forever/TransportTimesData.lua -- boat, zeppelin and
-- airship timetable of WoW: Forever (generated: Tools/gen_transport_times.py)
--
-- From ShortestPathForever (cjber, GPL-3.0), thanks to it: taxi paths of
-- wago.tools TaxiPathNode (build 1.60.1.71139), timetable from the CMaNGOS
-- mangos-classic transport model, periods matched to the sniffed ones.
--   [taxiPath] = { kind, faction ("A" / "H" / nil), period (ms),
--     stops  = { { continent, worldX, worldY, arrive, depart }, ... },
--     frames = { { arrive, depart, continent, worldX, worldY[, 1 = jump to
--                the next frame by teleport] }, ... } }
-- Times are ms into the loop; a stop whose depart is below its arrive
-- spans the loop's start. Where the loop is now comes from a ride
-- (TransportTimes.lua).
-- =====================================================================

TomoMod_TransportTimesData = {
'''
open(out, "w", encoding="utf-8").write(head + "\n".join(lines) + "\n}\n")
print("routes:", len(lines))
