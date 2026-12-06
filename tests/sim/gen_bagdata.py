"""Bag data of the test fixture as a Lua table for the simulator stand-in.
usage: gen_bagdata.py <bagdata.json> <out.lua>"""
import io
import json
import sys

BS = chr(92)
# Enum.ItemBind by the words of the fixture
BIND = {"при поднятии": 1, "при надевании": 2, "при использовании": 3, "предмет задания": 4}


def q(s):
    return '"' + s.replace(BS, BS + BS).replace('"', BS + '"') + '"'


def main(src, dst):
    d = json.load(open(src, encoding="utf-8"))
    out = io.StringIO()
    out.write("-- generated from tests/fixtures/bagdata.json\nSC_SIM_BAGDATA = {\n  bags = {\n")
    for b in d["bags"]:
        out.write("    { bag = %d, size = %d, reagent = %s },\n"
                  % (b["bag"] - 1, b["size"], "true" if b["reagent"] else "false"))
    out.write("  },\n  items = {\n")
    for _, it in d["items"].items():
        out.write("    [%d] = { name = %s, q = %d, ilvl = %d, cls = %d, sub = %d, sell = %d, bind = %s, quest = %s, "
                  "icon = %s, subName = %s, clsName = %s },\n"
                  % (it["id"], q(it["name"]), it["q"], it["ilvl"] or 0, it["cls"], it["sub"], it["sell"] or 0,
                     str(BIND[it["bind"]]) if it["bind"] is not None else "nil", "true" if it["quest"] else "false",
                     q(it["icon"]), q(it.get("subName") or ""), q(it.get("clsName") or "")))
    out.write("  },\n  slots = {\n")
    for s in d["slots"]:
        if s.get("id") is None:
            continue
        out.write("    { bag = %d, slot = %d, id = %d, count = %d },\n" % (s["bag"] - 1, s["slot"], s["id"], s["count"] or 1))
    out.write("  },\n}\n")
    open(dst, "w", encoding="utf-8", newline="\n").write(out.getvalue())


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
