"""The rules of Shelf Control, checked on its real files in Lua 5.1 (lupa): groups, layout,
bag types, saved data, strings. No game here and none imitated: the windows are
checked on the game's own templates in wow-ui-sim (tests/sim, tools/sim.ps1).
   run_test.py <harness.lua> <add-on folder>
The groups are checked against the same rules written a second time in Python
(tests/fixtures/fine_group.py): what an item is for by the game's data (Data/ItemUses.lua), then its
class and subclass."""
import json
import re
import sys
from pathlib import Path
from lupa.lua51 import LuaRuntime

harness, addon = sys.argv[1], sys.argv[2]
TOC = next(Path(addon).glob("*.toc")).name
FIX = Path(__file__).resolve().parent / "fixtures"
# The files that hold rules and call the game only from functions the checks do not use.
PURE = [r"Locales\enUS.lua", r"Locales\ruRU.lua", r"Locales\Locales.lua", r"Core\Core.lua", r"Core\DB.lua",
        r"Data\ProfessionReagents.lua", r"Data\ItemUses.lua", r"Data\ItemTypes.lua", r"Logic\Groups.lua", r"Logic\Layout.lua",
        r"Logic\Store.lua", r"Game\EquipSets.lua", r"Game\Scan.lua", r"Settings\Kit\Class.lua", r"Settings\Dock.lua", r"Settings\Tabs.lua",
        r"Settings\Catalog.lua", r"Settings\Changes.lua"]
failures = []


def check(label, cond, detail=""):
    print(("PASS  " if cond else "FAIL  ") + label + (f"  [{detail}]" if detail and not cond else ""))
    if not cond:
        failures.append(label)


def new_runtime(locale="enUS"):
    lua = LuaRuntime(unpack_returned_tuples=True)
    assert lua.eval("_VERSION") == "Lua 5.1"
    with open(harness, encoding="utf-8") as fh:
        lua.execute("local f = assert(loadstring(...)); return f", fh.read())(addon, TOC, " ".join(PURE))
    lua.globals().locale = locale
    return lua


def ltable(lua, obj):
    if isinstance(obj, dict):
        t = lua.table()
        for k, v in obj.items():
            t[k] = ltable(lua, v)
        return t
    if isinstance(obj, (list, tuple)):
        t = lua.table()
        for i, v in enumerate(obj, 1):
            t[i] = ltable(lua, v)
        return t
    return obj


def llist(t):
    if t is None:
        return []
    return [t[i] for i in range(1, len(t) + 1)]


# ------------------------------------------------------------------ reference: fine_group by class and subclass
ref = {}
exec((FIX / "fine_group.py").read_text(encoding="utf-8"), ref)
fine_group = ref["fine_group"]
GROUP_ID = {"Зелья": "potions", "Эликсиры и усиления": "elixirs", "Еда и питьё": "food", "Прочие расходники": "consumables",
            "Задания": "quest", "Травы": "herbs", "Ткань": "cloth", "Кожа": "leather", "Для готовки": "cooking",
            "Металл и камень": "metal", "Детали": "parts", "Стихии": "elemental", "Для наложения чар": "enchanting",
            "Рецепты": "recipes",
            "Прочие материалы": "materials", "Шаманское": "reagents", "На аукцион": "auction", "Торговцу": "vendor",
            "Инструменты": "tools", "Лагерь": "camp", "Сундуки": "chests", "Снаряжение": "gear", "Сумки": "bags",
            "Разное": "misc"}
SECTION_ID = {"Расходники": "consumables", "Задания": "quest", "Ремесло": "crafting", "Классовое": "class",
              "Продать": "sell", "Прочее": "other", "Личное": "personal"}
BIND = {None: None, "при поднятии": 1, "при надевании": 2, "при использовании": 3, "предмет задания": 4}

items128 = json.loads((FIX / "items128.json").read_text(encoding="utf-8"))
bagdata = json.loads((FIX / "bagdata.json").read_text(encoding="utf-8"))

# ------------------------------------------------------------------ 1. groups (pure)
lua = new_runtime()
lua.globals().LoadAddon()
ns = lua.globals().addonNS
G, Lay, S = ns.Groups, ns.Layout, ns.Store
check("load: the rule files load without the game", llist(lua.globals().loaded) == PURE, str(llist(lua.globals().loaded)))

pool = items128 + [dict(id=v["id"], name=v["name"], q=v["q"], ilvl=v["ilvl"], cls=v["cls"], sub=v["sub"], sell=v["sell"],
                        bind=v["bind"], quest=v["quest"]) for v in bagdata["items"].values()]
bad = []
for it in pool:
    order = ns.CONSUMABLE_ORDER[it["id"]]
    big, fine = fine_group({**it, "slot": None}, ns.ITEM_USE[it["id"]], order and order // 100000)
    exp_group, exp_section = GROUP_ID[fine], SECTION_ID[big]
    # 0.2.0: a reagent the class rules leave in «materials»/«misc» goes to the profession that uses it
    if exp_group in ("materials", "misc") and ns.REAGENT_GROUP[it["id"]]:
        exp_group = ns.REAGENT_GROUP[it["id"]]
        exp_section = "crafting"
    got = G.BaseGroup(ltable(lua, {**it, "bind": BIND[it["bind"]]}))
    if got != exp_group or G.SectionOf(got) != exp_section:
        bad.append(f'{it["id"]} {it["name"]}: {got}/{G.SectionOf(got)} vs {exp_group}/{exp_section}')
check(f"groups: {len(pool)} items of the study match the reference rules", not bad, "; ".join(bad[:4]))
check("groups: grey without a price is «Miscellaneous», never for the vendor",
      G.BaseGroup(ltable(lua, dict(id=1, cls=15, sub=0, q=0, sell=0))) == "misc")
check("groups: an item of the type «Quest» is a quest item only while a quest in the log asks for it",
      G.BaseGroup(ltable(lua, dict(id=4582, cls=12, sub=0, q=1, sell=745, needed=True))) == "quest"
      and G.BaseGroup(ltable(lua, dict(id=4582, cls=12, sub=0, q=1, sell=745))) == "misc"
      and G.BaseGroup(ltable(lua, dict(id=2589, cls=7, sub=5, q=1, sell=13, needed=True))) == "cloth")
check("groups: grey with a price is for the vendor", G.BaseGroup(ltable(lua, dict(id=1, cls=15, sub=0, q=0, sell=5))) == "vendor")
check("groups: an item saved in an equipment set is in «Sets», also a grey one with a price",
      G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=1, q=0, sell=5, set=True))) == "sets"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=1, q=0, sell=5))) == "vendor"
      and tuple(G.Reason(ltable(lua, dict(id=1, cls=2, sub=20, q=1, sell=4, set=True)))) == ("cond", "sets")
      and G.Resolve("sets") == "sets" and G.FALLBACK["sets"] == "gear" and G.SectionOf("sets") == "personal")
check("groups: a grey thing without a price that can be worn is gear, not a quest item",
      G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=1, q=0, sell=0, bind=1))) == "gear"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=2, sub=10, q=0, sell=0, quest=True))) == "quest")
check("groups: arrows and bullets are with the class reagents",
      G.BaseGroup(ltable(lua, dict(id=1, cls=6, sub=2, q=1, sell=1))) == "reagents"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=6, sub=3, q=1, sell=1))) == "reagents")
check("groups: ore, parts, elemental and enchanting materials have groups of their own in «Crafting»",
      [G.BaseGroup(ltable(lua, dict(id=1, cls=7, sub=s, q=1, sell=1))) for s in (7, 1, 10, 12, 11)]
      == ["metal", "parts", "elemental", "enchanting", "materials"]
      and G.BaseGroup(ltable(lua, dict(id=3858, cls=7, sub=7, q=1, sell=1))) == "metal"     # an ore a potion needs
      and all(G.SectionOf(g) == "crafting" for g in ("metal", "parts", "elemental", "enchanting")))
check("groups: recipes are a group of «Crafting», not «Miscellaneous»",
      G.BaseGroup(ltable(lua, dict(id=1, cls=9, sub=6, q=2, sell=100))) == "recipes" and G.SectionOf("recipes") == "crafting")
check("groups: what an item is for wins over its class (game data): the Philosopher's Stone and the watchman's "
      "torch are tools, a camp tent is «Camp», a mana stone a class conjures is a consumable used in a fight",
      G.BaseGroup(ltable(lua, dict(id=9149, cls=4, sub=0, q=1, sell=0, bind=1, slotless=True))) == "tools"
      and G.BaseGroup(ltable(lua, dict(id=280612, cls=15, sub=0, q=2, sell=0, bind=1))) == "tools"
      and G.BaseGroup(ltable(lua, dict(id=279978, cls=0, sub=8, q=1, sell=0))) == "camp"
      and G.BaseGroup(ltable(lua, dict(id=5514, cls=4, sub=0, q=1, sell=0, slotless=True))) == "potions")
check("groups: armor that cannot be worn is not gear",
      G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=0, q=3, sell=0, bind=1, slotless=True))) == "misc"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=0, q=3, sell=0, bind=1))) == "gear")
check("groups: bind-on-equip green armour is for the auction, soulbound is gear",
      G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=2, q=2, sell=50, bind=2))) == "auction"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=4, sub=2, q=2, sell=50, bind=1))) == "gear")
# Seen in the game: Тисненые кожаные сапоги (bind on equip, once worn: isBound) lay in «For the auction».
check("groups: a bind-on-equip piece already bound (worn once) is gear, not for the auction",
      G.BaseGroup(ltable(lua, dict(id=2309, cls=4, sub=2, q=2, sell=50, bind=2, bound=True))) == "gear")
check("groups: the hearthstone is a tool, a Forever camp item (candle, sleeping bag) is «Camp»",
      G.BaseGroup(ltable(lua, dict(id=6948, cls=15, sub=0, q=1, sell=0))) == "tools"
      and G.BaseGroup(ltable(lua, dict(id=211527, cls=15, sub=0, q=3, sell=0))) == "camp"
      and G.BaseGroup(ltable(lua, dict(id=279950, cls=15, sub=0, q=1, sell=0))) == "camp"
      and G.SectionOf("camp") == "personal")
check("groups: camp fixtures, the Scarlet Banner and the Adventurer's Tent belong to Camp",
      all(G.BaseGroup(ltable(lua, dict(id=i, cls=cls, sub=sub))) == "camp"
          for i, cls, sub in [(278030, 15, 4), (288185, 15, 4), (279965, 0, 8), (279966, 0, 8),
                              (279967, 0, 8), (279938, 0, 8), (279990, 0, 8)]))
check("groups: profession tools are identified without skill checks, including items filed as reagents",
      all(G.BaseGroup(ltable(lua, dict(id=i, cls=cls, sub=sub))) == "tools"
          for i, cls, sub in [(6256, 2, 20), (2901, 2, 14), (7005, 2, 14), (5956, 2, 14), (6218, 7, 12),
                              (9149, 4, 0), (271965, 2, 14), (280317, 2, 14), (15846, 0, 8)]))
check("groups: ordinary consumables, ingredients and camp blueprints stay out of Tools and Camp",
      [G.BaseGroup(ltable(lua, dict(id=i, cls=cls, sub=sub)))
       for i, cls, sub in [(999001, 0, 8), (3371, 7, 11), (16206, 7, 12), (18984, 15, 4), (273119, 9, 5)]]
      == ["consumables", "alchemy", "enchanting", "misc", "recipes"])
check("groups: vials go to «Alchemy» by the game's recipes (class Trade Goods, subclass Other)",
      G.BaseGroup(ltable(lua, dict(id=3371, cls=7, sub=11, q=1, sell=1))) == "alchemy"
      and G.SectionOf("alchemy") == "crafting")
check("groups: fish used only by alchemy recipes goes to «Alchemy», by the recipes, not by a list",
      G.BaseGroup(ltable(lua, dict(id=6358, cls=7, sub=11, q=1, sell=4))) == "alchemy")
check("groups: raw meat and spices used by cooking recipes go to «Cooking»",
      G.BaseGroup(ltable(lua, dict(id=2678, cls=7, sub=11, q=1, sell=1))) == "cooking"
      and G.BaseGroup(ltable(lua, dict(id=769, cls=15, sub=0, q=1, sell=1))) == "cooking")
check("groups: the game's subclass wins over the recipes (a herb used by alchemy stays a herb, water stays food)",
      G.BaseGroup(ltable(lua, dict(id=2447, cls=7, sub=9, q=1, sell=1))) == "herbs"
      and G.BaseGroup(ltable(lua, dict(id=159, cls=0, sub=5, q=1, sell=1))) == "food")
check("groups: an item no recipe uses stays where its class puts it",
      G.BaseGroup(ltable(lua, dict(id=999999, cls=7, sub=11, q=1, sell=1))) == "materials")
check("groups: every group has a section and a name, every condition a group and a name, in both languages",
      all(G.SECTION_OF[g] for g in llist(G.GROUPS))
      and all(ns.LOCALES.enUS["grp." + g] and ns.LOCALES.ruRU["grp." + g] for g in llist(G.GROUPS))
      and all(ns.LOCALES.enUS["sec." + s] and ns.LOCALES.ruRU["sec." + s] for s in llist(G.SECTIONS))
      and all(G.SECTION_OF[G.CONDITION_GROUP[c]] and ns.LOCALES.enUS["cond." + c] and ns.LOCALES.ruRU["cond." + c]
              for c in llist(G.CONDITIONS)))
check("conditions: what is opened for its loot is «Chests», whatever the game files it under; a quest item with "
      "loot inside stays a quest item",
      G.BaseGroup(ltable(lua, dict(id=5758, cls=15, sub=0, q=2, sell=250))) == "chests"       # Mithril Lockbox
      and G.BaseGroup(ltable(lua, dict(id=5523, cls=0, sub=8, q=1, sell=4))) == "chests"      # Small Barnacled Clam
      and G.BaseGroup(ltable(lua, dict(id=5758, cls=15, sub=0, q=2, sell=250, bind=4))) == "quest"
      and G.SectionOf("chests") == "other")
check("conditions: a condition is asked before the type - a quest key is a quest item, a grey pick with a price is "
      "for the vendor; plain keys go to Miscellaneous and plain picks go to Tools",
      G.BaseGroup(ltable(lua, dict(id=1, cls=13, sub=0, q=1, sell=0, bind=4))) == "quest"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=2, sub=14, q=0, sell=7))) == "vendor"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=13, sub=0, q=1, sell=0))) == "misc"
      and G.BaseGroup(ltable(lua, dict(id=1, cls=2, sub=14, q=1, sell=7))) == "tools")


def reason(it):
    return list(G.Reason(ltable(lua, it)))


check("conditions: an item's group is given by a condition or by its type, and the rules say which",
      reason(dict(id=1, cls=15, sub=0, q=0, sell=5)) == ["cond", "junk"]
      and reason(dict(id=5758, cls=15, sub=0, q=2, sell=250)) == ["cond", "open"]
      and reason(dict(id=1, cls=4, sub=2, q=2, sell=50, bind=2)) == ["cond", "boe"]
      and reason(dict(id=3371, cls=7, sub=11, q=1, sell=1)) == ["cond", "alchemy"]
      and reason(dict(id=1, cls=0, sub=7, q=1, sell=1)) == ["type", "0:7"]
      and reason(dict(id=5514, cls=4, sub=0, q=1, sell=0, slotless=True)) == ["type", "0:8"]
      and reason(dict(id=999001, cls=4, sub=0, q=1, sell=0, slotless=True)) == ["type", "4:0"])
rules = lua.table()
G.SetRule(rules, 123, "vendor", "potions")
check("rules: a moved item keeps its new group", G.GroupOf(rules, ltable(lua, dict(id=123)), "potions") == "vendor")
G.SetRule(rules, 123, "potions", "potions")
check("rules: moving it back to its own group removes the rule", rules[123] is None)
check("rules: an unknown group is refused", not G.SetRule(rules, 5, "nope", "potions"))
mine = ltable(lua, dict(id="u1", name="Mine", section="other", words=llist(G.ParseWords(" СВИТОК ; Бинт,, "))))


def group_of(it, rules=None):
    it = ltable(lua, it)
    return G.GroupOf(rules, it, G.BaseGroup(it))


SCROLL, BANDAGE = dict(id=1, cls=0, sub=4, q=1, name="x"), dict(id=2, cls=0, sub=7, q=1, name="Wool Bandage")
G.Configure(ltable(lua, dict(custom=[mine], types={"0:4": "u1"})))
check("own groups: a group of the player's takes an item by a word of its name, in any letter case, and the item "
      "types he gave it",
      llist(mine.words) == ["свиток", "бинт"] and llist(G.WordsOf("u1")) == ["свиток", "бинт"]
      and group_of(SCROLL) == "u1" and G.TypeGroup("0:4") == "u1" and G.DefaultTypeGroup("0:4") == "consumables"
      and group_of(dict(id=2, cls=7, sub=5, q=1, name="Льняной бинт")) == "u1"
      and group_of(dict(id=3, cls=7, sub=5, q=1, name="Льняная ткань")) == "cloth")
check("own groups: the player's move of an item wins over the words and the type",
      group_of(SCROLL, ltable(lua, {1: "vendor"})) == "vendor")
G.Configure(ltable(lua, dict(custom=[mine], types={"0:4": "u1"}, conditions=dict(junk="u1"), off={"u1": True},
                             names=dict(potions="Flasks"))))
check("own groups: a group that is switched off takes nothing - its words, types and conditions go where they "
      "usually do; a built-in group goes by the player's name",
      group_of(SCROLL) == "consumables" and G.TypeGroup("0:4") == "consumables" and G.ConditionGroup("junk") == "vendor"
      and group_of(dict(id=2, cls=7, sub=5, q=1, name="Льняной бинт")) == "cloth"
      and G.GroupName("potions") == "Flasks" and G.DefaultGroupName("potions") == ns.LOCALES.enUS["grp.potions"])
G.Configure(ltable(lua, dict(custom=[mine], types={"0:7": "potions", "0:8": "nope"}, filters=dict(food=dict(words=["бинт"])))))
check("types: an item type goes to the group the player gave it; words win over the type; of two groups with the "
      "word the one higher in the list takes the item; a group that is gone does not count",
      group_of(BANDAGE) == "potions" and G.TypeGroup("0:7") == "potions"
      and group_of(dict(id=2, cls=0, sub=7, q=1, name="Льняной бинт")) == "food"
      and G.WordOwner("бинт", "food") == "u1" and G.WordOwner("бинт", "u1") == "food" and G.WordOwner("бин") is None
      and G.IsAbove("food", "u1") and not G.IsAbove("u1", "food")
      and group_of(dict(id=3, cls=0, sub=8, q=1, name="x")) == "consumables" and G.TypeGroup("0:8") == "consumables"
      and llist(G.WordsOf("food")) == ["бинт"])
G.Configure(ltable(lua, dict(custom=[mine], filters=dict(food=dict(words=["бинт"])), sectionOrder=["other"])))
check("words: the list in another order - the group that is higher now takes the item",
      group_of(dict(id=2, cls=0, sub=7, q=1, name="Льняной бинт")) == "u1" and G.IsAbove("u1", "food")
      and G.SectionOf(llist(G.Listed())[0]) == "other")
G.Configure(ltable(lua, dict(custom=[mine], always={"u1": False, "food": True, "potions": True}, off={"potions": True})))
check("even when empty: «For the vendor» and the player's own groups unless he chose otherwise; any group he "
      "ticked; never one that is off",
      G.IsAlways("vendor") and not G.IsAlways("u1") and G.IsAlways("food") and not G.IsAlways("potions")
      and not G.IsAlways("cloth") and G.DefaultAlways("u1") and not G.DefaultAlways("food"))
G.Configure(ltable(lua, dict(conditions=dict(junk="misc", open="nope"), types={"15:0": "bags"})))
check("conditions: a condition goes to the group the player gave it, whatever the item's type; a group that is "
      "gone does not count",
      G.ConditionGroup("junk") == "misc" and G.ConditionGroup("open") == "chests" and G.ConditionGroup("quest") == "quest"
      and group_of(dict(id=1, cls=15, sub=0, q=0, sell=5)) == "misc"
      and group_of(dict(id=1, cls=2, sub=7, q=0, sell=5)) == "misc"
      and group_of(dict(id=5758, cls=15, sub=0, q=2, sell=250)) == "chests"
      and group_of(dict(id=1, cls=15, sub=0, q=1, sell=5)) == "bags")
own_sec = ltable(lua, dict(id="s1", name="Fishing"))
G.Configure(ltable(lua, dict(custom=[dict(id="u1", name="Mine", section="s1"), dict(id="u2", name="Lost", section="s9")],
                             sections=[own_sec], groupSections=dict(tools="s1", camp="s9"), sectionNames=dict(quest="Tasks"))))
check("sections: a section of the player's own holds the groups he put in it, a built-in one too; a group whose "
      "section is gone stands where it came from",
      llist(G.AllSections())[0] == "personal" and llist(G.AllSections())[-1] == "s1"
      and G.IsSection("s1") and G.IsCustomSection("s1") and not G.IsCustomSection("quest")
      and G.SectionName("s1") == "Fishing" and G.SectionName("quest") == "Tasks"
      and G.SectionOf("u1") == "s1" and G.SectionOf("tools") == "s1" and G.SectionOf("camp") == "personal"
      and G.SectionOf("u2") == "other" and G.SectionOf("potions") == "consumables")
G.Configure(None)
check("order: a saved order is made whole (unknown dropped, missing appended)",
      llist(G.Order(ltable(lua, ["sell", "nope", "quest"]), G.SECTIONS)) ==
      ["sell", "quest", "personal", "consumables", "crafting", "class", "other"])
check("lower case: Latin, Russian and Ё, byte by byte", ns.Lower("Зелье ЛЕЧЕНИЯ Ёж Abc") == "зелье лечения ёж abc")
check("order inside a group: weak and strong potions of one kind stand together",
      G.KindOf("Слабое лечебное зелье") == G.KindOf("Сильное лечебное зелье")
      and G.KindOf("Minor Healing Potion") == G.KindOf("Greater Healing Potion"))

# ------------------------------------------------------------------ consumables by use (game spell data)
_sorted = lua.eval("""function(list, group)
  local t = {}
  for i, e in ipairs(list) do t[i] = e end
  table.sort(t, addonNS.Groups.LessFor(group))
  local ids = {}
  for i, e in ipairs(t) do ids[i] = e.itemID end
  return ids
end""")
def line_up(group, entries):
    """entries: (itemID, name, ilvl[, cls, sub]) in a shuffled order; the item numbers as the group lines them up"""
    es = [dict(itemID=e[0], name=e[1], ilvl=e[2], count=1, order=n, stack=dict(cls=e[3], sub=e[4]) if len(e) > 3 else {})
          for n, e in enumerate(entries)]
    return llist(_sorted(ltable(lua, es), group))
def group_by_use(i, cls, sub):
    return G.BaseGroup(ltable(lua, dict(id=i, cls=cls, sub=sub, q=1, sell=1)))
check("consumables: healing potions weaker first by how much they heal (118 → 858 → 929 → 1710), not by item level",
      line_up("potions", [(1710, "Greater Healing Potion", 31), (118, "Minor Healing Potion", 5),
                          (929, "Healing Potion", 22), (858, "Lesser Healing Potion", 13)]) == [118, 858, 929, 1710])
check("consumables: in «Potions» healing, then bandages, mana, both at once, a fight's tricks (speed)",
      line_up("potions", [(2459, "Swiftness Potion", 20), (6149, "Greater Mana Potion", 41), (274935, "Tonic", 40),
                          (1251, "Linen Bandage", 5), (3827, "Mana Potion", 32), (1710, "Greater Healing Potion", 31),
                          (3385, "Lesser Mana Potion", 24), (118, "Minor Healing Potion", 5)])
      == [118, 1710, 1251, 3385, 3827, 6149, 274935, 2459])
check("consumables: without mana potions the rest keep their order",
      line_up("potions", [(2459, "Swiftness Potion", 20), (1251, "Linen Bandage", 5), (118, "Minor Healing Potion", 5)])
      == [118, 1251, 2459])
check("consumables: a bandage, a tonic and a speed potion are «Potions»; a buffing rum is a preparation "
      "(«Elixirs»), a rum that only gets one drunk is provisions («Food»); a sharpening stone is a preparation",
      [group_by_use(i, c, s) for i, c, s in [(1251, 0, 7), (274935, 0, 1), (2459, 0, 1), (21151, 0, 5), (9260, 0, 1),
                                             (7964, 0, 8)]]
      == ["potions", "potions", "potions", "elixirs", "food", "elixirs"])
check("consumables: in «Elixirs» buffs, then utility, then gear (the sharpening stone last)",
      line_up("elixirs", [(7964, "Solid Sharpening Stone", 35), (8827, "Elixir of Water Walking", 40),
                          (21151, "Rumsey Rum Black Label", 1)]) == [21151, 8827, 7964])
check("consumables: in «Food» food, water, alcohol, each weaker first",
      line_up("food", [(281282, "Strong Ale", 10), (1645, "Moonberry Juice", 35), (16766, "Undermine Clam Chowder", 45),
                       (9260, "Volatile Rum", 1), (9451, "Refreshing Spring Water", 25), (5525, "Boiled Clams", 20)])
      == [5525, 16766, 9451, 1645, 9260, 281282])
check("consumables: what the data does not know stays in its type's group and comes after what it knows, by kind, "
      "weaker first",
      group_by_use(999001, 0, 8) == "consumables" and group_by_use(999002, 0, 1) == "potions"
      and line_up("potions", [(999003, "Zeta Draught", 30), (999002, "Zeta Draught", 10), (118, "Minor Healing Potion", 5)])
      == [118, 999002, 999003])
check("consumables: «простое» is only a strength - simple and greater of one kind stand together",
      G.KindOf("Простое лечебное зелье") == G.KindOf("Сильное лечебное зелье"))
check("tools: fishing lures (game data: an enchant that raises fishing) are tools, right after the fishing pole",
      group_by_use(6532, 0, 8) == "tools" and group_by_use(6530, 0, 8) == "tools"
      and line_up("tools", [(6532, "Bright Baubles", 1, 0, 8), (6256, "Fishing Pole", 1, 2, 20),
                            (6530, "Nightcrawlers", 1, 0, 8), (9149, "Philosopher's Stone", 1, 4, 0),
                            (6948, "Hearthstone", 1, 15, 0)])
      == [6948, 9149, 6256, 6530, 6532])
_rules_lua = ltable(lua, {8827: "food"})
check("consumables: the player's move wins - the water walking elixir he put in «Food» stays there, first of it",
      G.GroupOf(_rules_lua, ltable(lua, dict(id=8827, cls=0, sub=2)), G.BaseGroup(ltable(lua, dict(id=8827, cls=0, sub=2))))
      == "food"
      and line_up("food", [(5525, "Boiled Clams", 20), (8827, "Elixir of Water Walking", 40)]) == [8827, 5525])
G.Configure(ltable(lua, dict(types={"0:1": "elixirs"})))
check("consumables: the group the player chose for a type wins over the use (a drink of type «Potion» stays with "
      "the type), the other types still go by use",
      group_by_use(9260, 0, 1) == "elixirs" and group_by_use(21151, 0, 5) == "elixirs")
G.Configure()
def use_reason(i, cls, sub):
    return reason(dict(id=i, cls=cls, sub=sub, q=1, sell=1))
check("consumables: an item that goes by its use keeps its own type as the reason («everything like it»): the "
      "sharpening stone «Other» 0:8, the rum «Food and drink» 0:5, the volatile rum «Potion» 0:1",
      use_reason(7964, 0, 8) == ["type", "0:8"] and use_reason(21151, 0, 5) == ["type", "0:5"]
      and use_reason(9260, 0, 1) == ["type", "0:1"] and group_by_use(7964, 0, 8) == "elixirs")
G.Configure(ltable(lua, dict(types={"0:2": "food"})))
check("consumables: the player's choice for another type does not take an item that only went to that type's "
      "group by use - all elixirs to «Food»: the rum and the stone stay in «Elixirs»",
      group_by_use(21151, 0, 5) == "elixirs" and group_by_use(7964, 0, 8) == "elixirs"
      and group_by_use(999004, 0, 2) == "food")
G.Configure(ltable(lua, dict(types={"0:8": "misc"})))
check("consumables: the choice for the stone's own type («Other») takes it", group_by_use(7964, 0, 8) == "misc")
G.Configure(ltable(lua, dict(types={"0:5": "potions"})))
check("consumables: the player's choice for the item's own type takes it (all «Food and drink» to «Potions»: "
      "the rum too)", group_by_use(21151, 0, 5) == "potions" and group_by_use(5525, 0, 5) == "potions")
G.Configure(ltable(lua, dict(types={"0:5": "food"})))
check("consumables: all of its type sent back to the type's own group takes the rum there too",
      group_by_use(21151, 0, 5) == "food")
G.Configure()
check("consumables: the choice taken back - the rum goes by its use again", group_by_use(21151, 0, 5) == "elixirs")
rum_rules = ltable(lua, {21151: "food"})
check("consumables: the player's move of one item wins over its use and is taken back by moving it home",
      G.GroupOf(ltable(lua, {21151: "food"}), ltable(lua, dict(id=21151, cls=0, sub=5)), "elixirs") == "food"
      and G.SetRule(rum_rules, 21151, "elixirs", "elixirs") and rum_rules[21151] is None)

en, ru = ns.LOCALES.enUS, ns.LOCALES.ruRU
check("languages: what a consumable type went by before the player's choice - «by use», «по назначению»",
      en.SET_EDIT_BY_USE == "by use" and ru.SET_EDIT_BY_USE == "по назначению")
missing = [k for k, _ in en.items() if k != "TITLE" and ru[k] is None]
check("languages: ruRU has every string of enUS", not missing, str(missing[:5]))
fmt_bad = [k for k, v in en.items() if ru[k] is not None and v.count("%") != ru[k].count("%")]
check("languages: the same placeholders in both", not fmt_bad, str(fmt_bad[:5]))


# ------------------------------------------------------------------ 2. layout (pure)
def fixture_stacks(rt):
    out, order = [], 0
    for s in bagdata["slots"]:
        order += 1
        if not s["id"]:
            continue
        it = bagdata["items"][str(s["id"])]
        group = rt.globals().addonNS.Groups.BaseGroup(ltable(rt, {**it, "bind": BIND[it["bind"]]}))
        out.append(dict(key=f'{s["bag"]}:{s["slot"]}', bag=s["bag"], slot=s["slot"], itemID=s["id"], count=s["count"] or 1,
                        name=it["name"], ilvl=it["ilvl"], group=group, order=order, special=bool(s["reagentBag"])))
    return out


MEASURE = lua.eval("function(t) return #t * 3 end")
_same = lua.eval("function(a, b) return a == b end")


def same(a, b):
    """The same Lua table? (lupa gives a new Python object for every access)"""
    return bool(_same(a, b))
stacks = fixture_stacks(lua)
PINS = [6948, 6256, 211527]


def build(extra=None, st=None):
    base = dict(pins=PINS, empties=[dict(kind="normal", free=23),
                                    dict(kind="family32r", free=2, special=True, btype="herb", name="Herb Pouch")])
    base.update(extra or {})
    c = ltable(lua, base)
    c.measure = MEASURE
    return Lay.Build(ltable(lua, st or stacks), c)


personal_stacks = [
    dict(key="camp" + str(id), itemID=id, name=name, group="camp")
    for id, name in [(279938, "A workbench"), (279967, "Fish bowl"), (278030, "Banner"),
                     (288185, "Tent"), (279981, "Campfire"), (279966, "Fishing hut"), (279965, "Fishing rack")]
] + [
    dict(key="set" + str(id), itemID=id, name=name, group="sets", set=set_name)
    for id, name, set_name in [(2901, "A pick", "Zulu"), (6256, "Fishing pole", "Alpha"), (7005, "Knife", "Alpha")]
]
for view in ("shelves", "headers"):
    personal = build(dict(pins=[], view=view, shelfNames="always"), personal_stacks)
    groups = [b for b in llist(personal.blocks) if b.section.id == "personal"]
    check(f"layout ({view}): Personal is first, with one Camp group and the sets named in order",
          llist(personal.sections)[0].id == "personal"
          and [(b.group, b.label) for b in groups] == [("camp", G.GroupName("camp")), ("sets", "Alpha"), ("sets", "Zulu")])
    check(f"layout ({view}): camp items stand together by purpose before names are compared",
          [c.itemID for c in llist(personal.cells) if c.group == "camp" and c.kind == "slot"]
          == [279981, 288185, 278030, 279967, 279966, 279965, 279938])
    empty_personal = build(dict(pins=[], view=view), [dict(key="1", itemID=1, name="Misc", group="misc")])
    check(f"layout ({view}): Personal is absent when all three groups are empty",
          all(s.id != "personal" for s in llist(empty_personal.sections)))


lay = build()
cells = llist(lay.cells)
W = lay.g.width
check("layout: 11 columns of 37 px, 7 px apart, are 477 px", lay.g.cell == 37 and W == 11 * 44 - 7, f"{lay.g.cell} {W}")
check("layout: every cell is inside the width", all(c.x >= 0 and c.x + lay.g.cell <= W for c in cells))
over = [(a.group, b.group) for i, a in enumerate(cells) for b in cells[i + 1:] if Lay.Overlaps(lay, a, b)]
check("layout: no two cells overlap", not over, str(over[:3]))
blocks = llist(lay.blocks)
check("layout: groups fit the width", all(b.x + b.w <= W for b in blocks))
bover = [(a.group, b.group) for i, a in enumerate(blocks) for b in blocks[i + 1:]
         if a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h]
check("layout: groups do not overlap", not bover, str(bover[:3]))
snap = lambda w: -(-(w + 7) // lay.g.step) * lay.g.step - 7   # a labelled group ends on a cell column
check("layout: a group is as wide as its cells and not narrower than its label, up to the next cell column",
      all(b.w == snap(max(b.cols * lay.g.step - 7, len(b.label.encode()) * 3 + Lay.LABEL_PAD)) for b in blocks if b.label)
      and any(b.cols == 1 for b in blocks))


def row_gaps(layout):
    """The spaces between neighbours in the rows of small groups, in px."""
    bl = llist(layout.blocks)
    return [b.x - (a.x + a.w) for a, b in zip(bl, bl[1:]) if same(a.section, b.section) and a.y == b.y]


check("layout: groups of a row stand on the cell columns: one cell step from a group to the next (7 px apart)",
      row_gaps(lay) and set(row_gaps(lay)) == {7}, str(sorted(set(row_gaps(lay)))))
wide = build(dict(groupSpacing="free", groupGap=30))
narrow = build(dict(groupSpacing="free", groupGap=4))
check("settings: «Own gap» - the gap between groups of a row as set, never under 10 px; the rows stay as they were",
      set(row_gaps(wide)) == {30} and set(row_gaps(narrow)) == {10} and wide.q.rowGap == lay.q.rowGap,
      f"{sorted(set(row_gaps(wide)))} {sorted(set(row_gaps(narrow)))}")
rows = build(dict(sectionRows=dict(consumables=True)))
cons_rows = [b for b in llist(rows.blocks) if b.section.id == "consumables"]
check("settings: in a section set so, every group starts a new row; the other sections stay as they were",
      len(cons_rows) > 1 and all(b.x == 0 for b in cons_rows) and len({b.y for b in cons_rows}) == len(cons_rows)
      and any(b.x > 0 for b in llist(rows.blocks) if b.section.id != "consumables"))
res = {}
for c in cells:
    if c.kind == "reserve":
        res[c.group] = res.get(c.group, 0) + 1
check("layout: one reserve cell in each group", all(res.get(b.group) == 1 for b in blocks) and len(res) == len(blocks))
check("layout: the reserve is the last cell of its group",
      all([c for c in cells if same(c.block, b)][-1].kind == "reserve" for b in blocks))
secs = [s.id for s in llist(lay.sections)]
check("layout: sections in the fixed order", secs == [b for b in llist(G.SECTIONS) if b in secs], str(secs))
empty_groups = [b.group for b in blocks if b.group != "vendor" and not any(c.kind == "slot" for c in cells if same(c.block, b))]
check("layout: no empty groups (except «For the vendor», the place to drop what to sell)", not empty_groups, str(empty_groups))
pinned_keys = [p.key for p in llist(lay.pins) if p.kind == "slot"]
grid_keys = [c.key for c in cells if c.kind == "slot"]
check("layout: every stack is shown exactly once", sorted(pinned_keys + grid_keys) == sorted(s["key"] for s in stacks))
pin_ids = [p.itemID for p in llist(lay.pins) if p.kind == "slot"]
check("layout: «Pinned» keeps the player's order", pin_ids and pin_ids == sorted(pin_ids, key=PINS.index))
check("layout: pinned items are not in the grid", not any(c.itemID in PINS for c in cells if c.kind == "slot"))
check("layout: the strip ends with the «+» cell", llist(lay.pins)[-1].kind == "addpin")
emp = llist(lay.empties)
check("layout: one «Empty» cell per bag type", len(emp) == 2)
check("layout: the free cell of a bag of another type knows the kind, the type and the name of its bag",
      (emp[0].emptyKind, emp[0].btype, emp[0].free) == ("normal", None, 23)
      and (emp[1].emptyKind, emp[1].btype, emp[1].free, emp[1].name) == ("family32r", "herb", 2, "Herb Pouch"))
check("layout: «Junk» is drawn even with nothing to sell", "sell" in secs)

per_group = {}
for st in stacks:
    if st["itemID"] not in PINS:
        per_group[st["group"]] = per_group.get(st["group"], 0) + 1
big, big_n = max(per_group.items(), key=lambda kv: kv[1])
layf = build(dict(cols=big_n))
bigr = [c for c in llist(layf.cells) if c.group == big]
bigbr = next(b for b in llist(layf.blocks) if b.group == big)
check("layout: a group whose items fill its rows gets its reserve at the start of a row of its own (2026-12-19)",
      big_n >= 6 and bigr[-1].kind == "reserve" and bigr[-1].x == bigbr.x
      and bigr[-1].y > max(c.y for c in bigr[:-1])
      and all(sum(1 for c in llist(layf.cells) if c.kind == "reserve" and c.group == g) == 1 for g in per_group))
lay8 = build(dict(cols=8, cell=40))
c8 = llist(lay8.cells)
check("settings: 8 columns of 40 px", lay8.g.width == 8 * 47 - 7 and all(c.x + 40 <= lay8.g.width for c in c8)
      and not any(Lay.Overlaps(lay8, a, b) for i, a in enumerate(c8) for b in c8[i + 1:]))
layr = build(dict(reserve=False))
check("settings: reserve off - no reserve cells except the empty «For the vendor»",
      [c.group for c in llist(layr.cells) if c.kind == "reserve"] in ([], ["vendor"]))
lo = build(dict(sectionOrder=["sell", "quest"], groupOrder=["food", "potions"]))
los = [s.id for s in llist(lo.sections)]
check("settings: section order", los[:2] == ["sell", "quest"], str(los))
cons = next(s for s in llist(lo.sections) if s.id == "consumables")
check("settings: group order", llist(cons.groups)[:2] == ["food", "potions"], str(llist(cons.groups)))


def positions(layout):
    return {(c.kind, c.key, c.group, c.x, c.y) for c in llist(layout.cells)}


def rctx():
    c = ltable(lua, {})
    c.isPinned = lua.eval("function(id) return %s end" % " or ".join(f"id == {p}" for p in PINS))
    c.groupOf = lua.eval("function(st) return st.group end")
    return c


before = positions(lay)
gone = next(s for s in stacks if s["group"] == "potions")
left = [s for s in stacks if s["key"] != gone["key"]]
Lay.Reconcile(lay, ltable(lua, left), rctx())
check("frozen: the cell of a used-up item stays as a gap", next(c for c in llist(lay.cells) if c.key == gone["key"]).state == "gap")
check("frozen: no other cell moved", positions(lay) == before)
reserve_pos = next((c.x, c.y) for c in llist(lay.cells) if c.kind == "reserve" and c.group == "potions")
new1 = dict(key="9:1", bag=9, slot=1, itemID=118, count=3, name="Minor Healing Potion", ilvl=5, group="potions", order=999)
cur = left + [new1]
Lay.Reconcile(lay, ltable(lua, cur), rctx())
check("frozen: a new item takes the reserve of its group, in place",
      any(c.key == "9:1" and c.state == "item" and (c.x, c.y) == reserve_pos for c in llist(lay.cells)))
check("frozen: still nothing moved", {(p[3], p[4]) for p in positions(lay)} == {(p[3], p[4]) for p in before})
new2 = dict(key="9:2", bag=9, slot=2, itemID=858, count=1, name="Lesser Healing Potion", ilvl=10, group="potions", order=1000)
cur = cur + [new2]
Lay.Reconcile(lay, ltable(lua, cur), rctx())
check("frozen: the next new item of the group takes its gap", any(c.key == "9:2" and c.state == "item" for c in llist(lay.cells)))
new3 = dict(key="9:3", bag=9, slot=3, itemID=929, count=1, name="Healing Potion", ilvl=20, group="potions", order=1001)
unpl = Lay.Reconcile(lay, ltable(lua, cur + [new3]), rctx())[0]
check("frozen: with no reserve and no gap a new item waits in «New»",
      [u.key for u in llist(unpl)] == ["9:3"] and not any(c.key == "9:3" for c in llist(lay.cells)))

lay = build()
first = llist(lay.sections)[0]
below = [(c.key, c.kind, c.x, c.y) for c in llist(lay.cells) if not same(c.block.section, first)]
col = ltable(lua, {first.id: True})
Lay.Reflow(lay, col)
moved = [(c.key, c.kind, c.x, c.y + first.bodyH + lay.q.bodyTop) for c in llist(lay.cells) if not same(c.block.section, first)]
check("collapse: the sections below move up by the collapsed body", below == moved)
Lay.Reflow(lay, ltable(lua, {}))
check("collapse: opening it again restores every cell", below == [(c.key, c.kind, c.x, c.y) for c in llist(lay.cells)
                                                               if not same(c.block.section, first)])


def drawn_boxes(layout):
    """What a window draws, as boxes: the open groups of the usual view, or in «Shelves» every drawn cell and
    every section's icon; and the cells of the free slots (unless they stand in «Pinned», another frame) with
    the label of their row."""
    cell = layout.g.cell
    if layout.shelves:
        out = [(c.x, c.y, cell, cell, c.group) for c in llist(layout.cells) if Lay.IsDrawn(c)]
        # a collapsed shelf that keeps its place as a slim bar is a bar as wide as the window
        out += [(s.x, s.y, layout.g.width, Lay.SLIM_H, s.id) if s.collapsed and layout.slim else (s.x, s.y, cell, cell, s.id)
                for s in llist(layout.sections)]
    else:
        out = [(b.x, b.y, b.w, b.h, b.group) for b in llist(layout.blocks) if not b.section.collapsed]
    if layout.emptyIn != "pins":
        lb = layout.emptyLabel
        if lb:
            out.append((lb.x, lb.y, lb.w, lb.h, "empty"))
        else:
            out += [(e.x, e.y, cell, cell, "empty") for e in llist(layout.empties)]
    return out


def boxes_ok(layout):
    bx = drawn_boxes(layout)
    inside = all(x >= 0 and x + w <= layout.g.width and y >= 0 and y + h <= layout.height for x, y, w, h, _ in bx)
    clash = [(a[4], b[4]) for i, a in enumerate(bx) for b in bx[i + 1:]
             if a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]]
    return inside and not clash, clash[:3]


usual = build()
shv = build(dict(view="shelves"))
ok, clash = boxes_ok(shv)
check("shelves: icons, cells and free slots fit the width and do not overlap", ok, str(clash))
scells = llist(shv.cells)
check("shelves: every stack is shown once, in the same groups",
      sorted((c.key, c.group) for c in scells if c.kind == "slot") == sorted((c.key, c.group) for c in llist(usual.cells) if c.kind == "slot"))
ssecs = llist(shv.sections)
check("shelves: the left column holds only the sections' icons, each at the first row of its shelf",
      shv.g.rail == shv.g.step and all(c.x >= shv.g.rail for c in scells)
      and all(s.x == 0 and s.y == min(c.y for c in scells if same(c.block.section, s)) for s in ssecs))
check("shelves: every section starts a row of its own, under the one before it",
      all(b.y >= a.y + a.bodyH + shv.q.shelfGap for a, b in zip(ssecs, ssecs[1:])))
check("shelves: no group has a label; the window is one column wider than the usual view and lower",
      not any(b.label for b in llist(shv.blocks)) and shv.g.width == usual.g.width + shv.g.step and shv.height < usual.height,
      f"{shv.height} vs {usual.height}")
before = positions(shv)
Lay.Reflow(shv, ltable(lua, {ssecs[1].id: True, ssecs[2].id: True}))
ok, clash = boxes_ok(shv)
iy = ssecs[1].y
check("shelves: collapsed sections are icons in the bottom row from the left edge, under the open shelves; "
      "nothing overlaps",
      ok and (ssecs[1].x, ssecs[2].x, ssecs[2].y) == (0, shv.g.step, iy) and shv.height == iy + shv.g.cell
      and all(s.y + s.bodyH + shv.q.shelfGap <= iy for s in ssecs if not s.collapsed), str(clash))
Lay.Reflow(shv, ltable(lua, {}))
check("shelves: opening them again restores every cell", positions(shv) == before)
Lay.Reflow(shv, ltable(lua, {s.id: True for s in ssecs}))
ok, clash = boxes_ok(shv)
check("shelves: with every section collapsed the window is its bottom row, under the line of «Pinned»",
      ok and min(s.y for s in ssecs) == shv.top == shv.q.shelfGap and shv.height == max(s.y for s in ssecs) + shv.g.cell,
      f"{shv.height} {clash}")
stay = build(dict(view="shelves", shelfCollapsed="stay"))
tsecs, before = llist(stay.sections), positions(stay)
Lay.Reflow(stay, ltable(lua, {tsecs[1].id: True}))
ok, clash = boxes_ok(stay)
check("shelves: with «Collapsed shelf: stays in place» a collapsed section keeps its place as a row of one cell, "
      "the shelves below move up to it, the window ends with the last shelf",
      ok and (tsecs[1].x, tsecs[1].y) == (0, tsecs[0].y + tsecs[0].bodyH + stay.q.shelfGap)
      and tsecs[2].y == tsecs[1].y + stay.g.cell + stay.q.shelfGap
      and stay.height == tsecs[-1].y + tsecs[-1].bodyH, str(clash))
Lay.Reflow(stay, ltable(lua, {}))
check("shelves: opening it again restores every cell there too", positions(stay) == before)

# sizes by density on bagdata.json, «+» off: compact < normal < spacious in height, the width stays; every
# group starts on a cell column; nothing overlaps
for view, key in (("headers", "density"), ("shelves", "shelfDensity")):
    sized = {d: build(dict(view=view, reserve=False, **{key: d})) for d in ("compact", "normal", "spacious")}
    hs = [sized[d].height for d in ("compact", "normal", "spacious")]
    fits = all(boxes_ok(x)[0] for x in sized.values())
    cols_ok = all((b.x - x.g.rail) % x.g.step == 0 for x in sized.values() for b in llist(x.blocks))
    check(f"density ({view}): compact is lower than normal, normal than spacious, the width is the same, "
          f"groups start on cell columns, nothing overlaps",
          hs[0] < hs[1] < hs[2] and len({x.g.width for x in sized.values()}) == 1 and fits and cols_ok,
          f"heights {hs} width {sized['normal'].g.width}")
check("shelves: the strip «Pinned» starts after the rail and has the columns of a shelf; in the usual view after its "
      "label, on the first cell column past it",
      (shv.g.pinX, shv.g.pinCols) == (shv.g.rail, shv.g.cols) and usual.g.pinX == 2 * usual.g.step >= Lay.PIN_LABEL_W)
for corner in ("TOPRIGHT", "TOPLEFT"):
    each = build(dict(view="shelves", emptyEach=True, emptyCorner=corner, collapsed={ssecs[0].id: True}))
    ok, clash = boxes_ok(each)
    icon = next(s for s in llist(each.sections) if s.collapsed)
    below = icon.y + each.g.cell + each.q.shelfGap
    check(f"shelves ({corner}): every free slot drawn: they stand in the item columns on a shelf of their own, "
          "with the bag's icon, under the icons of the collapsed sections, whatever the corner",
          ok and each.emptyAt == "each" and min((e.y, e.x) for e in llist(each.empties)) == (below, each.g.rail)
          and each.emptyShelf and each.emptyShelf.y == below and all(e.x >= each.g.rail for e in llist(each.empties))
          and each.height == below + each.emptyShelf.rows * each.g.step - 7, str(clash))


# «Empty», the block: the corner the player chose, in a row with the items when it fits whole there
def bag_kinds(k):
    return [dict(kind=f"bag{i}", free=1, special=True, btype="herb", name=f"Bag {i}") for i in range(k)]


def in_row(layout, x0):
    """The cells of the block stand side by side in one row from x0."""
    emp = llist(layout.empties)
    return bool(emp) and all((e.x, e.y) == (x0 + i * layout.g.step, emp[0].y) for i, e in enumerate(emp))


def start_after(layout, used, first_col):
    """The first column of something put one empty column after a row whose last thing ends at «used» px."""
    step = layout.g.step
    return -(-(used + 7) // step) + 1 if used > first_col * step else first_col


def shelf_rows(layout, sec):
    """The rows of cells of a shelf, top first: (y, where its last cell ends)."""
    rows = {}
    for c in llist(layout.cells):
        if same(c.block.section, sec):
            rows[c.y] = max(rows.get(c.y, 0), c.x + layout.g.cell)
    return sorted(rows.items())


def pin_ok(layout, left):
    """The block in the last row of «Pinned» (the strip's own coordinates): at its right end, or one empty
    column after the «+»; the window is as tall as with no free slot at all."""
    g, m = layout.g, len(llist(layout.pins)) - (layout.pinRows - 1) * layout.g.pinCols
    n = len(llist(layout.empties))
    x0 = (m + 1) * g.step if left else (g.pinCols - n) * g.step
    bare = build(dict(view="shelves" if layout.shelves else "headers", empties=[]))
    return ((layout.emptyAt, layout.emptyIn) == ("pins", "pins") and in_row(layout, x0)
            and llist(layout.empties)[0].y == (layout.pinRows - 1) * g.step and x0 >= (m + 1) * g.step
            and layout.height == bare.height and boxes_ok(layout)[0])


for view in ("headers", "shelves"):
    check(f"free slots ({view}): by default the block stands at the right end of the last row of «Pinned», "
          "past its «+»; the window does not grow", pin_ok(build(dict(view=view)), False))
    check(f"free slots ({view}): top left: in «Pinned» one empty column after the «+»",
          pin_ok(build(dict(view=view, emptyCorner="TOPLEFT")), True))

# «Pinned» full in its last row: a row of its own right under it. A pin row fits iff its free columns
# after the «+» and one empty column hold the block.
ids = []
for s in stacks:
    if s["itemID"] not in ids:
        ids.append(s["itemID"])
seen, wrong, jam = set(), [], None
for k in range(len(ids)):
    pl = build(dict(view="shelves", pins=ids[:k]))
    m = len(llist(pl.pins)) - (pl.pinRows - 1) * pl.g.pinCols
    if m in seen:
        continue
    seen.add(m)
    fits = m + 1 + 2 <= pl.g.pinCols
    jam = jam if fits or jam is not None else k
    if (pl.emptyAt == ("pins" if fits else "top")) is False or not boxes_ok(pl)[0]:
        wrong.append((m, pl.emptyAt))
    if len(seen) > pl.g.pinCols + 1:
        break
check("free slots: the block joins «Pinned» only when it fits whole in its last row after the «+»; else a row "
      "of its own right under it", not wrong and any(m + 3 > 11 for m in seen), f"{wrong} {sorted(seen)}")
full = build(dict(view="shelves", pins=ids[:jam]))
fsec = llist(full.sections)[0]
check("free slots (shelves): under a full «Pinned» the own row stands under its line, at the right end, with no "
      "icon in the rail; the shelves move down under a line of their own",
      full.emptyAt == "top" and llist(full.empties)[0].y == full.top == full.q.shelfGap and not full.emptyShelf
      and llist(full.empties)[-1].x + full.g.cell == full.g.width
      and llist(full.lines)[:2] == [(full.top - 1) / 2, full.top + full.g.cell + (full.q.shelfGap - 1) / 2]
      and fsec.y == full.top + full.g.cell + full.q.shelfGap and boxes_ok(full)[0], f"{full.emptyAt} {jam}")

# no «Pinned»: the top row stays, with the block alone in it, at the right end. «Shelves»: no icon in the rail;
# «Sections»: «Empty» at its left as «Pinned» has
for view in ("shelves", "headers"):
    nop = build(dict(view=view, pins=[], pinsOn=False))
    emp, s0 = llist(nop.empties), llist(nop.sections)[0]
    check(f"free slots ({view}): with no «Pinned» the block is the top row alone, at the right end",
          nop.emptyAt == "top" and all(e.y == 0 for e in emp) and emp[-1].x + nop.g.cell == nop.g.width
          and s0.y >= nop.g.cell and boxes_ok(nop)[0]
          and (not nop.emptyShelf if view == "shelves" else
               nop.emptyName and (nop.emptyName.x, nop.emptyName.y) == (nop.g.pinX - Lay.PIN_LABEL_W, 0)),
          f"{nop.emptyAt} {[(e.x, e.y) for e in emp]}")
    tl = build(dict(view=view, pins=[], pinsOn=False, emptyCorner="TOPLEFT"))
    check(f"free slots ({view}): with no «Pinned», top left - the top row from the first item column",
          tl.emptyAt == "top" and in_row(tl, tl.g.pinX) and llist(tl.empties)[0].y == 0)

# never among the items of a shelf, collapsed or not
sec0 = llist(build(dict(view="shelves")).sections)[0]
never = [build(dict(view="shelves", pins=[], pinsOn=False, shelfCollapsed=c, collapsed={sec0.id: True}))
         for c in ("stay", "slim", "bottom")]
check("free slots (shelves): a collapsed first shelf (in its place, a slim bar, or in the bottom row) does not "
      "take the block: it stays the top row alone",
      all(x.emptyAt == "top" and llist(x.empties)[0].y == 0 and boxes_ok(x)[0] for x in never),
      str([x.emptyAt for x in never]))

# the bank: its «Pinned» with nothing pinned stands only while an item is dragged; the block never goes
# into it, it stays a row of its own over the shelves when the strip comes and goes
bank = [build(dict(view=v, pins=[], pinsMayHide=True, hideEmptyPins=h)) for v in ("shelves", "headers") for h in (True, False)]
rel = lambda l: [(e.x, e.y - llist(l.sections)[0].bodyY) for e in llist(l.empties)]
check("free slots: the bank's empty «Pinned» never takes the block; it stays a row of its own over the shelves "
      "whether the strip is drawn or not",
      all(b.emptyAt == "top" and boxes_ok(b)[0] for b in bank) and rel(bank[0]) == rel(bank[1])
      and rel(bank[2]) == rel(bank[3]), str([b.emptyAt for b in bank]))

# «Sections», bottom: in the last row of labelled groups the block gets a label «Empty» of its own above it;
# with no room there, a row of its own at the bottom with «Empty» at its left
seen, wrong = set(), []
for cols in range(8, 17):
    hb = build(dict(view="headers", cols=cols, emptyCorner="BOTTOMRIGHT"))
    lb, emp = hb.emptyLabel, llist(hb.empties)
    if hb.emptyAt == "line" and lb:
        good = (lb.x + lb.w == hb.g.width and lb.w >= len("Empty") * 3 + Lay.LABEL_PAD and in_row(hb, lb.x)
                and emp[0].y == lb.y + lb.h - hb.g.cell)
    elif hb.emptyAt == "line":
        good = emp[-1].x + hb.g.cell == hb.g.width
    else:
        good = (hb.emptyAt == "bottom" and hb.emptyName and hb.emptyLineY and emp[0].y + hb.g.cell == hb.height
                and emp[-1].x + hb.g.cell == hb.g.width)
    seen.add("label" if lb else hb.emptyAt)
    if not (good and boxes_ok(hb)[0]):
        wrong.append((cols, hb.emptyAt))
check("free slots (sections, BOTTOMRIGHT): the last row of groups takes the block with a label of its own, as "
      "wide as a group, at the right end; else a row of its own at the bottom; nothing overlaps",
      not wrong and "label" in seen, f"{wrong} {sorted(seen)}")

# «In a row with items» off: always a row of its own in the chosen corner
for view in ("headers", "shelves"):
    own = build(dict(view=view, emptyInline=False))
    bare = build(dict(view=view, empties=[]))
    o0 = llist(own.empties)
    check(f"free slots ({view}): not in a row with items - a row of its own on top, at the right end; "
          "the window grows by that row",
          own.emptyAt == "top" and o0[-1].x + own.g.cell == own.g.width and o0[0].y == own.top
          and own.height > bare.height and boxes_ok(own)[0] and (view == "shelves" or own.emptyName))
    ob = build(dict(view=view, emptyInline=False, emptyCorner="BOTTOMLEFT"))
    b0 = llist(ob.empties)
    check(f"free slots ({view}): not in a row with items, bottom left - a row of its own under everything",
          ob.emptyAt == "bottom" and b0[0].y + ob.g.cell == ob.height and b0[0].x == ob.g.pinX
          and boxes_ok(ob)[0] and (view == "shelves" or (ob.emptyName and ob.emptyLineY)))

# bottom corners: the row of icons of collapsed shelves, or the last row of the last shelf
two = {ssecs[1].id: True, ssecs[2].id: True}
for corner, x0 in (("BOTTOMRIGHT", None), ("BOTTOMLEFT", 3)):
    bi = build(dict(view="shelves", emptyCorner=corner, collapsed=two))
    icon = next(s for s in llist(bi.sections) if s.collapsed)
    x = (x0 or (bi.g.cols + 1 - 2)) * bi.g.step
    check(f"free slots (shelves, {corner}): the block ends the bottom row of icons"
          + (" one empty column after them" if x0 else ", at the right end"),
          bi.emptyAt == "icons" and in_row(bi, x) and llist(bi.empties)[0].y == icon.y
          and bi.height == icon.y + bi.g.cell and boxes_ok(bi)[0], f"{bi.emptyAt}")
bl = build(dict(view="shelves", emptyCorner="BOTTOMRIGHT"))
lsec = llist(bl.sections)[-1]
ly, lused = shelf_rows(bl, lsec)[-1]
fits = start_after(bl, lused, 1) + 2 <= bl.g.cols + 1
check("free slots (shelves, BOTTOMRIGHT): with nothing collapsed the block ends the last row of the last shelf "
      "if it fits whole there, else a row of its own under it",
      (bl.emptyAt == "line" and llist(bl.empties)[0].y == ly) if fits else
      (bl.emptyAt == "bottom" and llist(bl.empties)[0].y == ly + bl.g.cell + bl.q.shelfGap), f"{fits} {bl.emptyAt}")

# the free slots change while the window is open: the block stays in its row, nothing else moves
pe = build(dict(view="shelves"))
before, h = positions(pe), pe.height
Lay.PlaceEmpties(pe, ltable(lua, [dict(kind="normal", free=5)] + bag_kinds(2)), False)
check("free slots: a new kind of bag with free slots - the block grows to the left in «Pinned», nothing else moves",
      pin_ok(pe, False) and len(llist(pe.empties)) == 3 and positions(pe) == before and pe.height == h)


def spares_ok(layout):
    """L.Spares: each place stands right after the last cell of a drawn group that has no reserve cell, inside
    the width and on nothing that is drawn; a group with nothing right of it in its row has one; the layout
    is left as it was."""
    cell, step, width = layout.g.cell, layout.g.step, layout.g.width
    state = lambda: (positions(layout), [(b.x, b.y, b.w, b.h) for b in llist(layout.blocks)])
    was = state()
    sp = llist(Lay.Spares(layout))
    if state() != was:
        return False, "the layout changed"
    cs = [c for c in llist(layout.cells) if Lay.IsDrawn(c)]
    boxes = drawn_boxes(layout)
    bad = []
    for s in sp:
        own = [c for c in cs if same(c.block, s.block)]
        if not own or any(c.kind == "reserve" for c in own) or (s.x, s.y) != (own[-1].x + step, own[-1].y):
            bad.append((s.group, "not after the last cell of a group without a reserve"))
        # the free slots in «Pinned» stand in another frame
        grid_empties = llist(layout.empties) if layout.emptyIn != "pins" else []
        if s.x + cell > width or any(Lay.Overlaps(layout, s, c) for c in cs + grid_empties):
            bad.append((s.group, "outside the width or on a cell"))
        if any(g != s.group and s.x < x + w and x < s.x + cell and s.y < y + h and y < s.y + cell
               for x, y, w, h, g in boxes):
            bad.append((s.group, "on another group, a header or «Empty»"))
    for b in llist(layout.blocks):
        own = [c for c in cs if same(c.block, b)]
        if own and not any(c.kind == "reserve" for c in own):
            x, y = own[-1].x + step, own[-1].y
            alone = not any(g != b.group and x < bx + bw and bx < x + cell and y < by + bh and by < y + cell
                            for bx, by, bw, bh, g in boxes)
            if x + cell <= width and alone and not any(s.group == b.group for s in sp):
                bad.append((b.group, "has room and no place"))
    blocks = sum(1 for b in llist(layout.blocks) if any(same(c.block, b) for c in cs))
    return not bad and 0 < len(sp) < blocks, str(bad[:3]) if bad else f"{len(sp)} places for {blocks} groups"


ok, why = spares_ok(build(dict(reserve=False)))
check("spares: reserve off - a place for «+» after a group only where a whole cell is free, nothing moves", ok, why)
shr = build(dict(reserve=False, view="shelves"))
ok, why = spares_ok(shr)
Lay.Reflow(shr, ltable(lua, {llist(shr.sections)[0].id: True}))
ok2, why2 = spares_ok(shr)
check("spares: the same in «Shelves», also with a collapsed section", ok and ok2, why if not ok else why2)

check("swap: by default (the bank closed) no swap cell", not any(c.kind == "swap" for c in llist(build().cells)))


def swap_ok(layout):
    """ctx.swap: every group that holds an item has one swap cell, the last of the group, right after its
    reserve (if it has one); an empty group has none; nothing overlaps or leaves the width."""
    cs = llist(layout.cells)
    bad = []
    for b in llist(layout.blocks):
        own = [c for c in cs if same(c.block, b)]
        held = any(c.kind == "slot" for c in own)
        sw = [c for c in own if c.kind == "swap"]
        if len(sw) != (1 if held else 0):
            bad.append((b.group, f"{len(sw)} swap cells"))
        elif held and own[-1].kind != "swap":
            bad.append((b.group, "the swap cell is not the last"))
        elif held and any(c.kind == "reserve" for c in own) and own[-2].kind != "reserve":
            bad.append((b.group, "the reserve is not right before the swap cell"))
    if any(c.x + layout.g.cell > layout.g.width for c in cs):
        bad.append("outside the width")
    if any(Lay.Overlaps(layout, a, c) for i, a in enumerate(cs) for c in cs[i + 1:]):
        bad.append("cells overlap")
    return not bad and layout.swap, str(bad[:3])


ok, why = swap_ok(build(dict(swap=True)))
check("swap: the bank open - one swap cell after the reserve of each group that holds something, none in an empty one", ok, why)
ok, why = swap_ok(build(dict(swap=True, view="shelves")))
ok2, why2 = swap_ok(build(dict(swap=True, reserve=False)))
check("swap: the same in «Shelves» and with the reserve cells off", ok and ok2, why if not ok else why2)
layfs = build(dict(cols=big_n, swap=True))
bigc = [c for c in llist(layfs.cells) if c.group == big]
bigb = next(b for b in llist(layfs.blocks) if b.group == big)
bigb0 = next(b for b in llist(layf.blocks) if b.group == big)
check("swap: a group that fills its rows gets its reserve at the start of a row of its own, the swap cell right after it",
      bigc[-2].kind == "reserve" and bigc[-2].x == bigb.x and bigc[-2].y > max(c.y for c in bigc[:-2])
      and bigc[-1].kind == "swap" and bigc[-1].y == bigc[-2].y and bigc[-1].x == bigc[-2].x + layfs.g.step
      and bigb.h == bigb0.h, f"{bigb.h} {bigb0.h}")
before = positions(layfs)
extra = [dict(key=f"9:{i}", bag=9, slot=i, itemID=118, count=1, name="Minor Healing Potion", ilvl=5, group=big, order=2000 + i)
         for i in (1, 2)]
unpl = Lay.Reconcile(layfs, ltable(lua, stacks + extra), rctx())[0]
check("swap: a new item never takes the swap cell: the first takes the reserve, the second waits in «New»",
      sorted(u.key for u in llist(unpl)) == ["9:2"]
      and [c for c in llist(layfs.cells) if c.group == big][-1].kind == "swap")
check("swap: no «+» spare beside a swap cell (the reserve cells off)", len(llist(Lay.Spares(build(dict(swap=True, reserve=False))))) == 0)

# ------------------------------------------------------------------ 3. store (pure)
cdb = ltable(lua, dict(pins={}))
check("pins: by default only the hearthstone is pinned", llist(S.Pins(cdb, "bag")) == [6948])
check("pins: the bank starts with none", llist(S.Pins(cdb, "bank")) == [])
p = S.Pins(cdb, "bag")
S.Pin(p, 2459)
S.Pin(p, 6948)
check("pins: a new pin goes to the end; pinning again moves it to the end", llist(p) == [2459, 6948])
S.Unpin(p, 2459)
check("pins: unpin removes it", llist(p) == [6948])

free = ltable(lua, [dict(bag=5, slot=1, family=32), dict(bag=1, slot=4, family=0)])
check("move: a herb goes into the herb bag", S.FreeSlotFor(32, free).bag == 5)
check("move: an ordinary item never goes into a profession bag", S.FreeSlotFor(0, free).bag == 1)
check("move: no place for an ordinary item when only the herb bag is free",
      S.FreeSlotFor(0, ltable(lua, [dict(bag=5, slot=1, family=32)])) is None)

# the bag made for an item that lies in an ordinary bag (S.HomeSlotFor)
herb, reag = dict(bag=5, slot=1, family=32), dict(bag=5, slot=2, family=0, reagent=True)
home = lambda family, reagent, *slots: S.HomeSlotFor(family, reagent, ltable(lua, list(slots)))
check("home: a herb goes to the herb bag before the reagent bag", home(32, True, reag, herb).slot == 1)
check("home: a reagent goes to the reagent bag", home(0, True, reag).slot == 2)
check("home: what is no reagent does not", home(0, False, reag) is None)
check("home: a reagent that is no herb stays out of the herb bag", home(64, True, herb) is None)
check("home: an ordinary bag is no home", home(32, True, dict(bag=1, slot=1, family=0)) is None)

# a part split off a stack keeps its own cell (S.MarkFresh): only the new slots of that item
before = ltable(lua, {"0:1": dict(key="0:1", itemID=2589), "0:2": dict(key="0:2", itemID=118)})
now = ltable(lua, [dict(key="0:1", itemID=2589), dict(key="0:2", itemID=118), dict(key="0:3", itemID=2589),
                   dict(key="0:4", itemID=118)])
fresh = ltable(lua, {})
check("split: the slot the part landed in is fresh, the stack it came from and other items are not",
      S.MarkFresh(fresh, before, now, 2589) is True and dict(fresh.items()) == {"0:3": 2589})
fresh = ltable(lua, {})
check("split: the part went back onto its stack: nothing is fresh",
      S.MarkFresh(fresh, before, ltable(lua, [dict(key="0:1", itemID=2589)]), 2589) is False and len(dict(fresh.items())) == 0)
check("split: no read before (the window just opened): nothing is fresh", S.MarkFresh(ltable(lua, {}), None, now, 2589) is False)

# one cell for several slots (S.MergeKey): stacks by id; ticked kinds of single items, exact copies only
CHEST = "|cffffffff|Hitem:6351::::::::60:::::|h[Dented Crate]|h|r"
ALL = ltable(lua, {k: True for k in llist(S.SINGLE_KINDS)})
def mk(kinds=ALL, **kw):
    st = dict(itemID=6351, stackable=False, cls=15, sub=0, link=CHEST, bound=False)
    st.update(kw)
    return S.MergeKey(ltable(lua, st), kinds)
def kind(**kw):
    st = dict(itemID=1, cls=0, sub=0)
    st.update(kw)
    return S.SingleKind(ltable(lua, st))
check("merge: stacks go together by item id whatever is ticked",
      mk(None, stackable=True, link="x") == 6351 and mk(stackable=True, link="x") == 6351)
check("merge: nothing ticked leaves a single item in its own cell", mk(None) is None and mk(ltable(lua, {})) is None)
check("merge: two copies of one chest go together", mk() is not None and mk() == mk())
check("merge: an unticked kind stays apart", mk(ltable(lua, {"recipes": True})) is None
      and mk(ltable(lua, {"chests": True})) is not None)
check("merge: another suffix or enchant is another cell", mk() != mk(link=CHEST.replace("::::::::60", ":1:::::::60")))
check("merge: bound and not bound are two cells", mk() != mk(bound=True))
check("merge: weapons and armor never", mk(cls=2) is None and mk(cls=4) is None)
check("merge: an item not described yet waits alone", mk(cls=None) is None and mk(link=None) is None)
check("merge: kinds of single items",
      kind(loot=True, cls=0) == "chests" and kind(cls=15, sub=0) == "chests" and kind(cls=9, sub=2) == "recipes"
      and kind(cls=1) == "bags" and kind(cls=11) == "bags" and kind(itemID=6265, cls=15) == "shards"
      and kind(cls=12) == "other" and kind(cls=15, sub=2) == "other")

# ------------------------------------------------------------------ 4. bag types (pure)
# The bag families are the ones the bags have in the game's own item table (ItemSparse, WoW Forever 1.60.1).
BagType = ns.Scan.BagType
FAMILY = {1: "ammo", 2: "ammo", 4: "soul", 8: "leather", 32: "herb", 64: "enchant", 1024: "mining", 33554432: "leather"}
got = {f: BagType(f, False) for f in FAMILY}
check("bag types: quiver, ammo pouch, soul, herb, enchanting, mining and leatherworking bags by their family", got == FAMILY, str(got))
check("bag types: a bag that takes anything has no type, in the fifth slot it is the reagent bag",
      BagType(0, False) is None and BagType(None, False) is None and BagType(0, True) == "reagent")
check("bag types: a herb bag in the fifth slot is a herb bag", BagType(32, True) == "herb")
check("bag types: the skinner's satchel (families 8 and 33554432 together) is a leatherworking bag",
      BagType(8 + 33554432, False) == "leather")
check("bag types: a family this add-on does not know is «other», never an ordinary bag",
      BagType(128, False) == "other" and BagType(2048, True) == "other")

# ------------------------------------------------------------------ 5. saved data and settings (pure)
g = lua.globals()
g.ShelfControlDB = ltable(lua, dict(version=1, pos=dict(bag=dict(point="CENTER", x=1, y=2)), unlocked=dict(bag=True),
                                  settings=dict(profTint=False, cols=99, cell=5)))
g.ShelfControlCharDB = None
ns.InitDB()
db = g.ShelfControlDB
check("saved data: what 0.2.0 kept under «profTint» is the tint switch now",
      db.settings.profTint is None and db.settings.bagTint is False and ns.Opt("bagTint") is False)
check("saved data: a window place kept by 0.2.0 is dropped, with its list of unlocked windows",
      db.version == 9 and list(db.pos.items()) == [] and db.unlocked is None)
check("settings: a number outside its limits is brought inside", ns.Opt("cols") == 20 and ns.Opt("cell") == 28)
g.ShelfControlDB = ltable(lua, dict(version=5, chars={"Ann-R": dict(name="Ann", money=5), "Bad-R": 7,
                                                     "Odd-R": dict(money=1)}))
ns.InitDB()
chars = g.ShelfControlDB.chars
check("saved data: a kept character record that is not one is dropped, a good one stays (the character comes back "
      "at its next login)",
      chars["Ann-R"].money == 5 and chars["Bad-R"] is None and chars["Odd-R"] is None)
g.ShelfControlDB = ltable(lua, dict(version=3, settings=dict(collapse=False), collapsed=dict(bag=dict(quest=True)),
                                  folded=dict(bag=dict(potions=True))))
ns.InitDB()
off = g.ShelfControlDB
g.ShelfControlDB = ltable(lua, dict(version=3, settings=dict(collapse=True), collapsed=dict(bag=dict(quest=True))))
ns.InitDB()
on = g.ShelfControlDB
check("saved data: 0.3.0's switch «collapse» is gone - what was kept folded under a switch that was off is dropped "
      "(the bag looks as it did), under one that was on it stays",
      off.settings.collapse is None and list(off.collapsed.items()) == [] and list(off.folded.items()) == []
      and on.settings.collapse is None and on.collapsed.bag.quest is True)
g.ShelfControlDB = ltable(lua, dict(version=3, settings=dict(
    customGroups=[dict(id="u1", name="A", section="other", types={"0:4": True, "0:7": True}, words=["x"])],
    groupFilters=dict(potions=dict(types={"0:7": True, "0:8": True}), food=dict(types={"0:9": True}, words=["y"])))))
ns.InitDB()
was = g.ShelfControlDB.settings
check("saved data: until 0.5.0 a group kept the item types ticked in it - each type has one group now, the first "
      "that had it, the player's own first; the words stay",
      dict(was.groupTypes.items()) == {"0:4": "u1", "0:7": "u1", "0:8": "potions", "0:9": "food"}
      and was.customGroups[1].types is None and llist(was.customGroups[1].words) == ["x"]
      and was.groupFilters.potions is None and was.groupFilters.food.types is None
      and llist(was.groupFilters.food.words) == ["y"]
      and G.TypeGroup("0:7") == "u1" and G.TypeGroup("0:8") == "potions")
g.ShelfControlDB = ltable(lua, dict(version=4, settings=dict(compact=True),
                                  profiles=dict(p1=dict(name="A", settings=dict(compact=True)),
                                                p2=dict(name="B", settings=dict(compact=False)))))
ns.InitDB()
was = g.ShelfControlDB
check("saved data: until 0.10.0 the second view was the switch «compact» - one that was on is the view «Shelves» now, "
      "in a profile too; one that was off stays «Sections»",
      was.settings.compact is None and was.settings.view == "shelves" and ns.Opt("view") == "shelves"
      and was.profiles.p1.settings.compact is None and was.profiles.p1.settings.view == "shelves"
      and was.profiles.p2.settings.compact is None and was.profiles.p2.settings.view == "headers")
g.ShelfControlDB = ltable(lua, dict(version=6, settings=dict(cols=12),
                                  profiles=dict(p1=dict(name="A", settings=dict(view="shelves")),
                                                p2=dict(name="B", settings=dict()))))
ns.InitDB()
was = g.ShelfControlDB
check("saved data: until 0.18.0 a bag nobody chose a view for was «Sections» - whoever played before keeps it, in a "
      "profile too; a chosen «Shelves» stays",
      was.version == 9 and was.settings.view == "headers" and ns.Opt("view") == "headers"
      and was.profiles.p1.settings.view == "shelves" and was.profiles.p2.settings.view == "headers")
g.ShelfControlDB = ltable(lua, dict(version=7, settings=dict(hideVendor=True),
                                  profiles=dict(p1=dict(name="A", settings=dict(hideVendor=False)),
                                                p2=dict(name="B", settings=dict(hideVendor=True, groupsAlways=dict(vendor=True))))))
ns.InitDB()
was = g.ShelfControlDB
check("saved data: until 0.19.0 «For the vendor» had its own switch for being drawn empty - it is in the one list "
      "of groups drawn empty now, in a profile too; a choice made in that list stays",
      was.settings.hideVendor is None and was.settings.groupsAlways.vendor is False and not G.IsAlways("vendor")
      and was.profiles.p1.settings.hideVendor is None and was.profiles.p1.settings.groupsAlways is None
      and was.profiles.p2.settings.hideVendor is None and was.profiles.p2.settings.groupsAlways.vendor is True)
g.ShelfControlDB = ltable(lua, dict(version=7, settings=dict(cols=12)))
ns.InitDB()
check("saved data: a player who started on 0.18.0 or later and chose no view has «Shelves»",
      g.ShelfControlDB.settings.view is None and ns.Opt("view") == "shelves")
g.ShelfControlDB = ltable(lua, dict(version=4, settings=dict(cols=14, language="ruRU"), rules={5: "vendor"}, pos=dict(bag=dict(x=1)),
                                  profiles=dict(p1=dict(name="Raid", settings=dict(cols=8, conditionGroups=dict(junk="misc")),
                                                        rules={5: "gear"}),
                                                p2="broken", p3=dict(settings={}))))
g.ShelfControlCharDB = ltable(lua, dict(profile="p1"))
ns.InitDB()
check("profiles: a character on a profile has that profile's settings and moves; the windows' places and the "
      "language are the account's",
      ns.profile == "p1" and ns.Opt("cols") == 8 and ns.db.rules[5] == "gear" and G.ConditionGroup("junk") == "misc"
      and ns.db.pos.bag.x == 1 and ns.language == "ruRU" and ns.Opt("language") == "ruRU"
      and g.ShelfControlDB.settings.cols == 14 and g.ShelfControlDB.rules[5] == "vendor")
ns.SetOpt("cols", 9)
ns.SetOpt("language", "enUS")
ns.SetOpt("theme", "Other")
check("profiles: a setting changed on a profile is kept in it, the language and the theme in the account",
      g.ShelfControlDB.profiles.p1.settings.cols == 9 and g.ShelfControlDB.settings.cols == 14
      and g.ShelfControlDB.settings.language == "enUS" and g.ShelfControlDB.profiles.p1.settings.language is None
      and g.ShelfControlDB.settings.theme == "Other" and g.ShelfControlDB.profiles.p1.settings.theme is None
      and ns.Opt("theme") == "Other")
check("profiles: a profile saved without a name or as something else is dropped",
      g.ShelfControlDB.profiles.p2 is None and g.ShelfControlDB.profiles.p3 is None)
ns.UseProfile("standard")
check("profiles: the standard profile is the account's own settings and moves",
      ns.profile == "standard" and g.ShelfControlCharDB.profile is None and ns.Opt("cols") == 14
      and ns.db.rules[5] == "vendor" and G.ConditionGroup("junk") == "vendor")
g.ShelfControlCharDB = ltable(lua, dict(profile="p7"))
ns.InitDB()
check("profiles: a character whose profile is gone is on the standard one",
      ns.profile == "standard" and g.ShelfControlCharDB.profile is None and ns.Opt("cols") == 14)
g.ShelfControlDB = ltable(lua, dict(version=8,
    settings=dict(sectionOrder=["s1", "other", "sell"], customSections=[dict(id="s1", name="Mine")]),
    rules={278030: "misc"},
    profiles=dict(p1=dict(name="Raid", settings=dict(groupSections=dict(tools="crafting", sets="other"),
        groupNames=dict(camp="Outdoors"), groupsAlways=dict(camp=True), groupsOff=dict(tools=True),
        groupOrder=["sets", "camp", "tools"], sectionOrder=["other", "quest", "personal", "removed"],
        groupTypes={"2:20": "gear"}, conditionGroups=dict(camp="misc"), pinsAt="bottom"), rules={288185: "bags"}),
        p2=dict(name="Manual", settings=dict(sectionOrder=["quest", "personal", "s2", "sell"],
            customSections=[dict(id="s2", name="Manual shelf")])),
        p3=dict(name="Default", settings={}))))
g.ShelfControlCharDB = ltable(lua, dict(profile="p1", pins=dict(bag=[6256, 211527], bank=[278030])))
ns.InitDB()
check("migration: an existing custom profile keeps manual locations, group settings, sorting and pins",
      ns.profile == "p1" and G.SectionOf("camp") == "personal"
      and G.SectionOf("tools") == "crafting" and G.SectionOf("sets") == "other"
      and G.GroupName("camp") == "Outdoors" and G.IsAlways("camp") and not G.IsOn("tools")
      and llist(ns.db.settings.groupOrder) == ["sets", "camp", "tools"]
      and llist(G.Order(ns.db.settings.sectionOrder, G.AllSections()))[:3] == ["personal", "other", "quest"]
      and G.ConditionGroup("camp") == "misc" and G.TypeGroup("2:20") == "gear" and ns.db.rules[288185] == "bags"
      and ns.Opt("pinsAt") == "bottom"
      and llist(S.Pins(ns.cdb, "bag")) == [6256, 211527] and llist(S.Pins(ns.cdb, "bank")) == [278030])
ns.UseProfile("p2")
check("migration: an old manual position before an existing custom section is kept",
      llist(G.Order(ns.db.settings.sectionOrder, G.AllSections()))[:4] == ["quest", "personal", "s2", "sell"])
ns.UseProfile("p3")
check("migration: an untouched old profile uses the new default without saving an order",
      ns.db.settings.sectionOrder is None and llist(G.AllSections())[0] == "personal")
ns.UseProfile("standard")
section_order = llist(G.Order(ns.db.settings.sectionOrder, G.AllSections()))
check("migration: Personal precedes the saved sections in Standard and takes the three default groups",
      section_order[:4] == ["personal", "s1", "other", "sell"]
      and [g for g in llist(G.Listed()) if G.SectionOf(g) == "personal"] == ["camp", "tools", "sets"]
      and ns.db.rules[278030] == "misc" and llist(S.Pins(ns.cdb, "bag")) == [6256, 211527])
g.ShelfControlDB.settings.sectionOrder = ltable(lua, ["other", "quest", "personal"])
ns.InitDB()
check("migration: a manually saved bottom position after the migration survives reload",
      llist(ns.db.settings.sectionOrder) == ["other", "quest", "personal"])
g.ShelfControlDB = None
g.ShelfControlCharDB = None
ns.InitDB()
check("settings: a new player has the defaults", ns.Opt("bagTint") is True and ns.Opt("cols") == 11 and ns.Opt("cell") == 37
      and ns.Opt("scale") == 1 and ns.Opt("anchor") == "auto")
check("settings: a new player has the view «Shelves», and nothing saved about it",
      ns.Opt("view") == "shelves" and g.ShelfControlDB.settings.view is None)
check("settings: a new profile shows Personal first and hides its empty groups",
      llist(G.AllSections())[0] == "personal" and G.SectionName("personal") == "Personal"
      and all(G.SectionOf(g) == "personal" and not G.IsAlways(g) for g in ("camp", "tools", "sets")))
ns.SetOpt("cols", 14)
ns.SetOpt("cols", 9, "bank")
check("settings: the bank has the bag's settings while «same as the bag» is on",
      ns.Opt("cols") == 14 and ns.Opt("cols", "bank") == 14 and ns.SettingsOf("bank") == "bag")
ns.SetOpt("bankSame", False)
check("settings: with it off the bank may have its own columns, else it has the bag's",
      ns.Opt("cols") == 14 and ns.Opt("cols", "bank") == 9 and ns.Opt("cell", "bank") == 37
      and ns.SettingsOf("bank") == "bank")
ns.SetOpt("bankSame", True)
ns.SetOpt("cols", 11)
check("settings: a value equal to the default is not kept", g.ShelfControlDB.settings.cols is None)

ns.SetOpt("language", "ruRU")
ns.InitDB()                                        # the language is taken when the saved data is loaded
check("language: the player's choice wins over the game's language", ns.L.BAG_TITLE == ns.LOCALES.ruRU.BAG_TITLE
      and ns.language == "ruRU" and G.GroupName("potions") == ns.LOCALES.ruRU["grp.potions"])
ns.SetOpt("language", "auto")
ns.InitDB()
check("language: «auto» is the game's language", ns.L.BAG_TITLE == ns.LOCALES.enUS.BAG_TITLE and ns.language == "enUS")

# ------------------------------------------------------------------ 6. speed (pure)
# Opening the bag must cost nothing a player notices. What can be measured without the game: sorting the
# items into groups (with the player's filters, the slow path) and laying them out. Measured 2026-12:
# about 1 ms for 150 stacks; the limit is far above that so that a busy machine does not fail the check
# and far below a frame of the game (16 ms).
G.Configure(ltable(lua, dict(custom=[dict(id="u1", name="A", section="other", words=["scroll", "bandage"]),
                                     dict(id="u2", name="B", section="other", words=["zzz", "yyy", "xxx"])],
                             filters=dict(potions=dict(words=["qqq"]), food=dict(words=["www"])),
                             types={"0:4": "u1", "0:9": "food"}, conditions=dict(junk="u2"))))
many = [dict(s, key=f'{n}:{s["key"]}', bag=s["bag"] + 10 * n, id=s["itemID"]) for n in range(4) for s in stacks][:150]
run = lua.eval("""function(G, Lay, list, ctx, n)
  local t = os.clock()
  for _ = 1, n do
    for i = 1, #list do
      local it = list[i]
      it.lower = nil
      G.GroupOf(nil, it, G.BaseGroup(it))
    end
    Lay.Build(list, ctx)
  end
  return (os.clock() - t) / n * 1000
end""")
ctx = ltable(lua, dict(pins=PINS, empties=[dict(kind="normal", free=23)]))
ctx.measure = MEASURE
ms = run(G, Lay, ltable(lua, many), ctx, 30)
G.Configure(None)
check("speed: 150 stacks are sorted into groups through four groups with words and laid out in under 8 ms", len(many) == 150 and ms < 8,
      f"{ms:.2f} ms")

# ------------------------------------------------------------------ 7. strings: every one the code shows exists, none is left over
# (the files the .toc lists, without the strings themselves and the generated data)
listed = [line.strip() for line in (Path(addon) / TOC).read_text(encoding="utf-8-sig").splitlines()
          if line.strip().endswith(".lua") and not line.startswith("#")]
code = {f: (Path(addon) / f.replace("\\", "/")).read_text(encoding="utf-8") for f in listed
        if not f.startswith(("Locales\\", "Data\\"))}
used = set()
for text in code.values():
    # the name this file gives the strings: «local L = ns.L», «local G, St, T = ns.Groups, ns.Style, ns.L»
    names = set()
    for left, right in re.findall(r"^local ([\w, ]+?) = (.+)$", text, re.M):
        for name, value in zip(left.split(","), right.split(",")):
            if value.strip() == "ns.L":
                names.add(name.strip())
    for name in names:
        used.update(re.findall(r"\b%s\.([A-Z][A-Z0-9_]+)\b" % name, text))
    used.update(re.findall(r"\bns\.L\.([A-Z][A-Z0-9_]+)\b", text))
    # a key picked among several: T.F(on and "GROUP_LINE" or "GROUP_ONLY", ...)
    used.update(k for k in re.findall(r'"([A-Z][A-Z0-9_]+)"', text) if en[k] is not None)
used.discard("F")
# strings whose key is put together in the code: T["BAGTYPE_" .. type], T["OPT_ANCHOR_" .. corner]
BAG_TYPES = re.search(r"St\.BAG_TYPES = \{([^}]*)\}", code["UI\\Style.lua"]).group(1)
built = ["BAGTYPE_" + t.upper() for t in re.findall(r'"(\w+)"', BAG_TYPES)]
built += ["OPT_ANCHOR_" + a for a in ("AUTO", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT")]
# the catalog of the settings window: Choices("OPT_X_", { "a", "b" }), a colour per type of bag, «Открывать вместе с»
for label, keys in re.findall(r'Choices\("(\w+)", \{([^}]*)\}', code["Settings\\Catalog.lua"]):
    built += [label + k.upper() for k in re.findall(r'"(\w+)"', keys)]
built += ["SET_BAG_" + t.upper() for t in re.findall(r'"(\w+)"', BAG_TYPES)]
OPEN_WITH = re.search(r"ns\.OPEN_WITH = \{([^}]*)\}", (Path(addon) / "Core" / "DB.lua").read_text(encoding="utf-8")).group(1)
built += ["OPT_OPEN_" + k[4:].upper() for k in re.findall(r'"(\w+)"', OPEN_WITH)]
check("strings: the settings name eight types of bags", len([b for b in built if b.startswith("BAGTYPE_")]) == 8, str(built))
unknown = sorted(k for k in list(used) + built if en[k] is None)
check("strings: every string the code shows is written", not unknown, str(unknown[:8]))
plain = {k for k, _ in en.items() if re.fullmatch(r"[A-Z][A-Z0-9_]+", k)}
unused = sorted(plain - used - set(built) - {"TITLE"})
check("strings: no string is left that the code does not show", not unused, str(unused[:12]))

# ---- the settings window: where it stands (Settings\Dock.lua)
place = lua.eval("""function(bag, bank, w, h)
  local p = addonNS.SetupDock.Place(bag, bank, w, h)
  return p.x, p.top, p.width, p.narrow, p.over
end""")
T = lua.table_from
check("dock: wide at the left of the bag when there is room, level with the bag's top",
      place(T([830, 100, 1350, 760]), None, 1366, 768) == (6, 760, 816, False, False))
check("dock: no room at the left - wide at the right of the bag",
      place(T([20, 100, 540, 760]), None, 1366, 768) == (548, 760, 816, False, False))
check("dock: the bank is open - narrow, between the bank and the bag",
      place(T([840, 100, 1360, 760]), T([6, 100, 480, 760]), 1366, 768) == (486, 760, 348, True, False))
check("dock: no room at either side - narrow, over the bag's far edge",
      place(T([300, 100, 1000, 760]), None, 1200, 768) == (652, 760, 348, True, True)
      and place(T([50, 100, 850, 760]), None, 1000, 768) == (50, 760, 348, True, True))
check("dock: never above the screen or below it",
      place(T([830, 0, 1350, 300]), None, 1366, 768)[1] == 740 and place(T([830, 0, 1350, 900]), None, 1366, 768)[1] == 768)

print()
if failures:
    print(f"FAILED {len(failures)}")
    sys.exit(1)
print("all passed")


