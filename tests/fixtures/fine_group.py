"""Reference rules for the stand: the built-in group rules written a second time, in Python. They began
as fine_group of the design study (build_bagdata.py, 2026-12-04) without its item lists of one player;
since 0.4.0 they go by what an item is for: `use` is the item's entry in Data/ItemUses.lua (generated
from the game's tables), the rest is the game's item class and subclass. Since 0.6.0 what an item is
(for the camp, a tool, a quest item, with loot inside, grey) is asked before its type. Since 0.7.2 only
what the game marks for a quest is a quest item: the type «Quest» alone, and grey without a price, are
«Разное». Since 0.10.2 a consumable the game's spells describe (`rank`, from ns.CONSUMABLE_ORDER) goes by
its use: ranks 1-5 (a fight) «Зелья», 6-8 (before one) «Эликсиры и усиления», 9-12 (provisions) «Еда и
питьё»; bandages are «Зелья»."""
TIER = {**{r: "Зелья" for r in range(1, 6)}, **{r: "Эликсиры и усиления" for r in range(6, 9)},
        **{r: "Еда и питьё" for r in range(9, 13)}}
TRADE = {1: "Детали", 5: "Ткань", 6: "Кожа", 7: "Металл и камень", 8: "Для готовки", 9: "Травы", 10: "Стихии",
         12: "Для наложения чар"}
def fine_group(it, use=None, rank=None):
    c, s, q = it["cls"], it["sub"], it["q"]
    sell, bind = it["sell"] or 0, it["bind"]
    if use == "camp": return ("Личное", "Лагерь")
    if use == "tools": return ("Личное", "Инструменты")
    if bind == "предмет задания" or it["quest"]: return ("Задания", "Задания")
    if use == "open": return ("Прочее", "Сундуки")
    if q == 0 and c != 12:
        if sell > 0: return ("Продать", "Торговцу")
        if c not in (2, 4): return ("Прочее", "Разное")         # grey but unsellable: never junk
    if c == 2 and s in (14, 20): return ("Личное", "Инструменты")
    if (c == 0 or use == "consumables") and rank in TIER: return ("Расходники", TIER[rank])
    if c == 0 and s in (1, 7): return ("Расходники", "Зелья")
    if c == 0 and (s in (2, 3)): return ("Расходники", "Эликсиры и усиления")
    if c == 0 and s == 5: return ("Расходники", "Еда и питьё")
    if c == 0 or use == "consumables" or (c == 7 and s == 2): return ("Расходники", "Прочие расходники")
    if c == 15 and s == 1 or c in (5, 6): return ("Классовое", "Шаманское")
    if c == 7: return ("Ремесло", TRADE.get(s, "Прочие материалы"))
    if c == 9: return ("Ремесло", "Рецепты")
    if c in (2, 4): return ("Продать", "На аукцион") if bind == "при надевании" and q >= 2 else ("Прочее", "Снаряжение")
    if c in (1, 11): return ("Прочее", "Сумки")
    return ("Прочее", "Разное")
