--[[ Raid Roll Remix 7 - Motor/Extras.lua
     · Repartir todo: tira en cadena por cada objeto pendiente
     · Lista de deseos: lo que quieres, para que la tarjeta te avise
     · Salón de los dados: medias, cienes y unos de cada jugador
     · Acta de la noche: lo repartido, para pegar en Discord
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local E = {}
ns.Extras = E
local format = string.format

-- ---------------------------------------------------------------- repartir todo

local cola
function E:EnCola() return cola end
function E:RepartirTodo()
	if cola then cola = nil; ns.Decir("Se para el reparto en cadena.", "RAID"); ns.Refrescar() return end
	if not ns.Mando() then ns.Print("solo puede hacerlo quien reparte.") return end
	local n = 0
	for _, it in ipairs(ns.Tiradas.objetos) do if it.estado == "pendiente" then n = n + 1 end end
	if n == 0 then ns.Print("no hay objetos pendientes.") return end
	cola = { hechos = {}, espera = 0 }
	ns.Decir(format(ns.Reparto:Modo() == "consejo" and "Van %d objetos al consejo. Estad atentos." or "Se reparten %d objetos seguidos. Estad atentos.", n), "RAID")
	ns.Refrescar()
end
local tic, acum = CreateFrame("Frame"), 0
tic:SetScript("OnUpdate", function(_, el)
	if not cola then return end
	acum = acum + el
	if acum < 0.5 then return end
	acum = 0
	local T = ns.Tiradas
	if (T:Activa() and not T:Activa().pasivo) or ns.GDKP:Subasta() then cola.espera = GetTime() + 4 return end
	if GetTime() < cola.espera then return end
	for _, it in ipairs(T.objetos) do
		-- cada objeto una sola vez: si nadie lo quiso o se anuló, no se repite
		if it.estado == "pendiente" and not cola.hechos[it.uid] then
			cola.hechos[it.uid], cola.espera = true, GetTime() + (ns.Reparto:Modo() == "consejo" and 1 or 4)
			ns.Reparto:Lanzar(it)
			return
		end
	end
	cola = nil
	ns.Decir(ns.Consejo:Mias() > 0 and "Todo está ya en manos del consejo." or "Reparto terminado.", "RAID")
	ns.Refrescar()
end)

-- ---------------------------------------------------------------- lista de deseos (de cada personaje)

function E:Deseos()
	local d = ns.db.deseos
	if not d then d = {}; ns.db.deseos = d end
	local k = ns.Me() .. "-" .. (GetRealmName() or "")
	d[k] = d[k] or {}
	return d[k]
end
function E:Quiero(link, v)
	local id = ns.IdDe(link)
	if not id then return end
	if v == nil then v = not self:Deseos()[id] end
	self:Deseos()[id] = v and link or nil
	ns.Print(v and (link .. " está en tu lista de deseos.") or (link .. " fuera de tu lista de deseos."))
	ns.Refrescar()
end
function E:LoQuiero(link) local id = ns.IdDe(link); return id and self:Deseos()[id] and true or false end

local HUECOS = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
	INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
	INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
	INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 } }
-- Lo peor que llevas en ese hueco y cuánto nivel ganarías: enlace, nivel, diferencia
function E:Llevas(link)
	local _, _, _, nivel, _, _, _, _, lugar = GetItemInfo(link or "")
	local h = lugar and HUECOS[lugar]
	if not h then return end
	local peor, pn
	for _, s in ipairs(h) do
		local l = GetInventoryItemLink("player", s)
		local n = l and select(4, GetItemInfo(l))
		if n and (not pn or n < pn) then peor, pn = l, n end
	end
	if peor then return peor, pn, (nivel or 0) - pn end
end

-- ---------------------------------------------------------------- salón de los dados

function E:Apuntar(h)
	if h.apuntada or h.tipo or h.libre or h.anulada then return end
	h.apuntada = true
	local s = ns.db.salon or {}
	ns.db.salon = s
	for n, r in pairs(h.tiradas) do
		if r.low == 1 and r.high >= 90 and r.high <= 100 and not r.tarde then
			local p = s[n] or { n = 0, suma = 0, cien = 0, uno = 0, gana = 0 }
			s[n] = p
			p.n, p.suma, p.clase = p.n + 1, p.suma + r.roll * 100 / r.high, r.clase or p.clase
			if r.roll == r.high then p.cien = p.cien + 1 end
			if r.roll == 1 then p.uno = p.uno + 1 end
		end
	end
	for _, g in ipairs(h.ganadores) do if s[g.nombre] then s[g.nombre].gana = s[g.nombre].gana + 1 end end
end
function E:Salon()
	local l = {}
	for n, p in pairs(ns.db.salon or {}) do l[#l + 1] = { nombre = n, clase = p.clase, n = p.n, media = p.suma / math.max(1, p.n), cien = p.cien, uno = p.uno, gana = p.gana } end
	table.sort(l, function(a, b) if a.media ~= b.media then return a.media > b.media end return a.nombre < b.nombre end)
	return l
end
function E:DecirSalon()
	local banda, l = ns.Plantilla(), {}
	for _, p in ipairs(self:Salon()) do if p.n >= 5 and banda[p.nombre] then l[#l + 1] = p end end
	if #l < 2 then ns.Print("aún hay pocos dados: hacen falta dos jugadores de la banda con cinco tiradas.") return end
	local a, z = l[1], l[#l]
	ns.Decir(format("Salón de los dados: el más afortunado es %s (media %.0f en %d dados, %d objetos) y el más gafado, %s (media %.0f en %d dados).",
		a.nombre, a.media, a.n, a.gana, z.nombre, z.media, z.n), "RAID")
end

-- ---------------------------------------------------------------- acta de la noche

function E:Acta(horas)
	local desde, l, por = time() - (horas or 12) * 3600, {}, {}
	for i = #ns.db.historial, 1, -1 do
		local h = ns.db.historial[i]
		if h.t >= desde then
			if h.fuente ~= por.ultima then por.ultima = h.fuente; l[#l + 1] = ""; l[#l + 1] = "**" .. (h.fuente or "?") .. "**" end
			l[#l + 1] = format("%s · %s -> %s (%s%s)%s", date("%H:%M", h.t), ns.NombreDe(h.link), h.ganador or "?", h.catNombre or "",
				(h.tirada or 0) > 0 and (" " .. h.tirada) or "", h.acta and ("\n    dados: " .. h.acta) or "")
		end
	end
	if #l == 0 then return "Nada repartido en las últimas " .. (horas or 12) .. " horas." end
	return "Reparto del " .. date("%d/%m/%Y") .. table.concat(l, "\n")
end
