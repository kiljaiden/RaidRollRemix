--[[
    Raid Roll Remix - Registro de botín de la banda
      * Lista de lo que cae en cada jefe de las bandas de WotLK (RaidRoll_LootData.lua, sacada de AtlasLoot): el addon
        sabe de qué jefe es cada objeto sin tener que mirar la ventana de botín de nadie.
      * Registra lo que se recoge ("X recibe botín: [objeto]"), lo que se anuncia en el chat de banda con enlaces,
        lo que ven los que abren la ventana de botín y lo que mandan los demás RaidRoll (Remix y el antiguo).
      * Para cada objeto: jefe, quién lo tiene, la hora y el tiempo que queda para comerciarlo (2 h en 3.3.5),
        es decir, el tiempo que hay para tirarlo. Botón "Tirar" para sortearlo en el Centro de botín.
      * Compatible con el RaidRoll antiguo: lo que recoges se manda también con su mensaje "RRL" (formato Beta_2),
        así su ventana de botín lo muestra; y se leen sus mensajes RRL (Alpha y Beta_2).
    Creado por Crok y Don Arequipa.
]]
local _, ns = ...
local R = {}
ns.Registro = R
RaidRollRemixRegistro = R
local format, floor, max, min = string.format, math.floor, math.max, math.min

local PREFIX_REMIX = "RRWL1"   -- entre Raid Roll Remix
local PREFIX_OLD = "RRL"       -- el del RaidRoll antiguo (Rastreador de botín)
local SEP = "\a"

local DEFAULTS = {
    enabled = true, onlyInstance = true, minQuality = 3, tradeTime = 7200, sendSync = true, sendOld = true,
    readChat = true, announceMine = false, maxEntries = 300, mergeWindow = 1800,
}

local function db()
    RaidRollRemixDB = RaidRollRemixDB or {}
    RaidRollRemixDB.registro = RaidRollRemixDB.registro or {}
    local d = RaidRollRemixDB.registro
    d.cfg = d.cfg or {}
    for k, v in pairs(DEFAULTS) do if d.cfg[k] == nil then d.cfg[k] = v end end
    d.list = d.list or {}
    return d
end
function R:Cfg() return db().cfg end
function R:List() return db().list end

local function Print(m) DEFAULT_CHAT_FRAME:AddMessage("|cffd4a017Raid Roll Remix|r: " .. tostring(m)) end
local function Me() return UnitName("player") end
local function InRaid() return GetNumRaidMembers() > 0 end

-------------------------------------------------------------------------------
-- Índice: objeto -> jefes que lo sueltan
-------------------------------------------------------------------------------
R.byItem, R.raids, R.bossByName = {}, {}, {}
local DIFF_KEYS = { "n10", "h10", "n25", "h25" }
R.DIFF_KEYS = DIFF_KEYS
R.DIFF_TEXT = { n10 = "10 normal", h10 = "10 heroico", n25 = "25 normal", h25 = "25 heroico" }
do
    for ri, raid in ipairs(RaidRollRemixBotin or {}) do
        R.raids[ri] = raid
        for bi, boss in ipairs(raid.bosses) do
            boss.raid = raid
            R.bossByName[boss.name] = boss
            R.bossByName[boss.en] = boss
            for _, dk in ipairs(DIFF_KEYS) do
                for _, id in ipairs(boss[dk] or {}) do
                    local list = R.byItem[id]
                    if not list then list = {}; R.byItem[id] = list end
                    list[#list + 1] = { raid = raid, boss = boss, diff = dk, ri = ri, bi = bi }
                end
            end
        end
    end
end

local function ItemId(link) return tonumber(tostring(link or ""):match("item:(%d+)")) end

-- Dificultad de la banda actual: n10, h10, n25 o h25
function R:CurrentDiff()
    local _, itype, diff, _, maxPlayers, playerDiff = GetInstanceInfo()
    if itype ~= "raid" then return nil end
    local heroic = (diff == 3 or diff == 4) or playerDiff == 1
    local big = (maxPlayers or 10) > 10 or diff == 2 or diff == 4
    return (heroic and "h" or "n") .. (big and "25" or "10")
end

-- Banda actual (por el nombre de la zona)
function R:CurrentRaid()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    for _, raid in ipairs(R.raids) do if raid.name == zone then return raid end end
    return nil
end

-- Jefe del que viene un objeto: el de esta banda; si varios lo sueltan, el último que ha muerto
R.lastKill = nil
function R:BossOf(id, hint)
    local list = R.byItem[id]
    if not list then return nil end
    if hint and R.bossByName[hint] then
        for _, c in ipairs(list) do if c.boss == R.bossByName[hint] then return c.boss end end
    end
    local raid = R:CurrentRaid()
    local best
    for _, c in ipairs(list) do
        if not raid or c.raid == raid then
            if R.lastKill and c.boss == R.lastKill.boss and time() - R.lastKill.t < 1800 then return c.boss end
            best = best or c.boss
        end
    end
    return best or list[1].boss
end

-------------------------------------------------------------------------------
-- Registro
-------------------------------------------------------------------------------
local function Quality(link)
    local _, _, q = GetItemInfo(link or "")
    if q then return q end
    local col = tostring(link):match("|c(%x%x%x%x%x%x%x%x)")
    local map = { ff9d9d9d = 0, ffffffff = 1, ff1eff00 = 2, ff0070dd = 3, ffa335ee = 4, ffff8000 = 5 }
    return col and map[col:lower()] or 4
end

local function Changed() if R.OnChange then R.OnChange() end end

-- Añade o completa una entrada.
--   src: "loot" (alguien lo recogió), "window" (ventana de botín abierta), "chat" (anunciado), "sync" (otro Raid Roll Remix),
--        "old" (RaidRoll antiguo)
function R:Record(link, looter, src, by, bossHint, at)
    local cfg = R:Cfg()
    if not cfg.enabled then return end
    local id = ItemId(link)
    if not id or not R.byItem[id] then return end
    if Quality(link) < (cfg.minQuality or 3) then return end
    if cfg.onlyInstance and src ~= "sync" and src ~= "old" then
        local inInst, itype = IsInInstance()
        if not inInst or itype ~= "raid" then return end
    end
    at = at or time()
    local list = R:List()
    -- ¿ya lo tenemos? (mismo objeto hace poco)
    for _, e in ipairs(list) do
        if e.id == id and math.abs(at - e.t) < (cfg.mergeWindow or 1800) then
            if looter and e.looter == looter then return e end            -- el mismo aviso otra vez
            if looter and not e.looter then                                -- sabíamos que cayó: ahora sabemos quién lo tiene
                e.looter, e.lootT = looter, at
                e.tradeUntil = at + (cfg.tradeTime or 7200)
                Changed()
                return e
            end
            if not looter then return e end                                -- otro aviso del mismo objeto
        end
    end
    local boss = R:BossOf(id, bossHint)
    local e = { id = id, link = link, looter = looter, src = src, by = by, t = at,
                boss = boss and boss.name or bossHint or "?", raid = boss and boss.raid.name or "?",
                diff = R:CurrentDiff() }
    if looter then e.lootT = at; e.tradeUntil = at + (cfg.tradeTime or 7200) end
    table.insert(list, 1, e)
    while #list > (cfg.maxEntries or 300) do table.remove(list) end
    Changed()
    return e
end

-- Segundos que quedan para comerciarlo (nil si no se sabe quién lo tiene)
function R:TradeLeft(e)
    if not e.tradeUntil then return nil end
    return e.tradeUntil - time()
end

function R:Clear() wipe(db().list); Changed() end

-------------------------------------------------------------------------------
-- Avisos y sincronización (Raid Roll Remix y RaidRoll antiguo)
-------------------------------------------------------------------------------
local function Channel() return InRaid() and "RAID" or (GetNumPartyMembers() > 0 and "PARTY" or nil) end

local function SendSync(e)
    local cfg = R:Cfg()
    local ch = Channel()
    if not ch then return end
    if cfg.sendSync then
        SendAddonMessage(PREFIX_REMIX, table.concat({ "L", e.id, e.looter or "", e.boss or "", e.t }, SEP), ch)
    end
    if cfg.sendOld and ch == "RAID" then
        -- formato Beta_2 del RaidRoll antiguo: version, jugador, criatura, id, nombre, nivel de objeto
        local name, _, _, ilvl = GetItemInfo(e.id)
        SendAddonMessage(PREFIX_OLD, table.concat({ "Beta_2", e.looter or Me(), e.boss or "?", e.id,
            name or (e.link:match("%[(.-)%]") or "?"), ilvl or 0 }, SEP), "RAID")
    end
end

-- Lo que he recogido yo: lo comparto (cada uno manda solo lo suyo, sin inundar el canal)
local function OnMine(e)
    if not e then return end
    SendSync(e)
    if R:Cfg().announceMine and Channel() then
        local left = R:TradeLeft(e)
        SendChatMessage(format("[RaidRoll] Tengo %s (%s) - se puede tirar durante %d min", e.link, e.boss,
            floor((left or 7200) / 60)), Channel())
    end
end

-- Avisa en la banda de lo que cayó del último jefe (o de un jefe concreto)
function R:Announce(bossName)
    local ch = Channel()
    if not ch then Print("Tienes que estar en grupo o banda.") return end
    local list = R:List()
    if #list == 0 then Print("No hay nada registrado.") return end
    bossName = bossName or list[1].boss
    local parts, n = {}, 0
    for _, e in ipairs(list) do
        if e.boss == bossName and time() - e.t < 3 * 3600 then
            n = n + 1
            local left = R:TradeLeft(e)
            local who = e.looter and (" (" .. e.looter .. (left and left > 0 and format(", %d min", floor(left / 60)) or "") .. ")") or ""
            parts[#parts + 1] = e.link .. who
        end
    end
    if n == 0 then Print("Nada de " .. bossName .. ".") return end
    -- líneas de menos de 255 letras
    local line = "[RaidRoll] Botín de " .. bossName .. ": "
    local first = true
    for _, p in ipairs(parts) do
        local add = (first and "" or ", ") .. p
        if #line + #add > 250 then SendChatMessage(line, ch); line = "[RaidRoll] " .. p; first = false
        else line = line .. add; first = false end
    end
    SendChatMessage(line, ch)
end

-------------------------------------------------------------------------------
-- Eventos
-------------------------------------------------------------------------------
-- patrones de "recibe botín" a partir de los textos del juego (valen en cualquier idioma)
local function Pattern(s)
    if not s then return nil end
    s = s:gsub("([%(%)%.%-%+%[%]%^%$%?%*])", "%%%1")
    s = s:gsub("%%%d%%%$s", "(.+)"):gsub("%%%d%%%$d", "(%%d+)"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. s .. "$"
end
local function Patterns(...)
    local t = {}
    for i = 1, select("#", ...) do local p = Pattern((select(i, ...))); if p then t[#t + 1] = p end end
    return t
end
local P_OTHER = Patterns(LOOT_ITEM_MULTIPLE, LOOT_ITEM)
local P_SELF = Patterns(LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF_MULTIPLE, LOOT_ITEM_PUSHED_SELF)
local LINK = "|c%x+|Hitem:.-|h.-|h|r"

local function OnLootMsg(msg)
    for _, p in ipairs(P_SELF) do
        local link = p and msg:match(p)
        if link then
            link = link:match(LINK) or link
            local e = R:Record(link, Me(), "loot", Me())
            if e and e.looter == Me() and not e.shared then e.shared = true; OnMine(e) end
            return
        end
    end
    for _, p in ipairs(P_OTHER) do
        if p then
            local who, link = msg:match(p)
            if who and link then
                link = link:match(LINK) or link
                R:Record(link, who, "loot", who)
                return
            end
        end
    end
end

local function OnAddon(prefix, msg, channel, sender)
    if sender == Me() then return end
    if prefix == PREFIX_REMIX then
        local kind, id, looter, boss, t = strsplit(SEP, msg)
        if kind ~= "L" then return end
        id = tonumber(id)
        if not id then return end
        local _, link = GetItemInfo(id)
        link = link or format("|cffa335ee|Hitem:%d:0:0:0:0:0:0:0:0|h[%s]|h|r", id, "objeto " .. id)
        R:Record(link, (looter ~= "" and looter) or nil, "sync", sender, boss ~= "" and boss or nil, tonumber(t))
    elseif prefix == PREFIX_OLD then
        local version = strsplit(SEP, msg)
        if version == "Beta_2" then
            local _, who, mob, id, name = strsplit(SEP, msg)
            id = tonumber(id)
            if not id then return end
            local _, link = GetItemInfo(id)
            link = link or format("|cffa335ee|Hitem:%d:0:0:0:0:0:0:0:0|h[%s]|h|r", id, name or ("objeto " .. id))
            -- el antiguo lo manda quien abre la ventana de botín: cayó, pero no sabemos quién se lo queda
            R:Record(link, nil, "old", who or sender, mob)
        elseif version == "Alpha" then
            local _, _, who, mob, _, link = strsplit(SEP, msg)
            if link then R:Record(link, nil, "old", who or sender, mob) end
        end
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_LOOT")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("CHAT_MSG_RAID")
ev:RegisterEvent("CHAT_MSG_RAID_LEADER")
ev:RegisterEvent("CHAT_MSG_RAID_WARNING")
ev:RegisterEvent("LOOT_OPENED")
ev:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5, a6, a7)
    if event == "CHAT_MSG_LOOT" then
        OnLootMsg(a1)
    elseif event == "CHAT_MSG_ADDON" then
        OnAddon(a1, a2, a3, a4)
    elseif event == "LOOT_OPENED" then
        local source = UnitExists("target") and UnitName("target") or nil
        for slot = 1, GetNumLootItems() do
            if LootSlotIsItem(slot) then
                local link = GetLootSlotLink(slot)
                if link then R:Record(link, nil, "window", Me(), source) end
            end
        end
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        -- último jefe muerto (para los objetos que sueltan varios)
        if a2 == "UNIT_DIED" then
            local boss = a7 and R.bossByName[a7]
            if boss then R.lastKill = { boss = boss, t = time() } end
        end
    else
        -- avisos en el chat de banda con enlaces: "cayó [objeto]", "tirad por [objeto]"...
        if not R:Cfg().readChat then return end
        local msg, sender = a1, a2
        if sender == Me() then return end
        for link in msg:gmatch(LINK) do R:Record(link, nil, "chat", sender) end
    end
end)

-- Cuando se reparte en el Centro de botín, se apunta el ganador en el registro
function R:OnWin(link, winner)
    local id = ItemId(link)
    if not id then return end
    for _, e in ipairs(R:List()) do
        if e.id == id and not e.winner and time() - e.t < 4 * 3600 then e.winner = winner; Changed() return end
    end
end
