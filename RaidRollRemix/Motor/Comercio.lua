--[[ Raid Roll Remix 7 - Motor/Comercio.lua
     Lo que has recogido y aún se puede intercambiar (2 horas):
       · lee el tiempo que queda del propio objeto y avisa antes de que caduque
       · sabe quién ganó cada cosa; al abrir comercio con esa persona, pone solo lo que le toca (tú aceptas)
       · al completarse el comercio lo apunta como entregado y, si quieres, lo dice en la banda
     Los avisos de tiempo y el comercio anunciado vienen de RaidRoll Remix 6.6, de Crok y Don Arequipa.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local X = { lista = {} }
ns.Comercio = X
local format, floor = string.format, math.floor

local function cfg() return ns.db.comercio end
local lector
local patron = "^" .. ((BIND_TRADE_TIME_REMAINING or "You may trade this item with players that were also eligible to loot this item for the next %s.")
	:gsub("%%s", "\1"):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("\1", "(.+)"))

-- «1 hora 52 min» -> segundos
local function Segundos(texto)
	local total
	for n, u in texto:lower():gmatch("(%d+)%s*(%a*)") do
		local k = 60
		if u:find("^h") then k = 3600 elseif u:find("^s") then k = 1 end
		total = (total or 0) + tonumber(n) * k
	end
	return total
end
local function Queda(bolsa, hueco)
	if not lector then lector = CreateFrame("GameTooltip", "RaidRollRemixLectorBolsa", nil, "GameTooltipTemplate") end
	lector:SetOwner(WorldFrame, "ANCHOR_NONE")
	lector:ClearLines()
	lector:SetBagItem(bolsa, hueco)
	local s
	for i = 2, lector:NumLines() do
		local fs = _G["RaidRollRemixLectorBolsaTextLeft" .. i]
		local t = fs and (fs:GetText() or ""):match(patron)
		if t then s = Segundos(t) break end
	end
	lector:Hide()
	return s
end

-- Quién ganó un objeto: historial de las últimas 3 horas sin entregar. usados: para repartir varias copias
local function Dueno(id, usados)
	for _, h in ipairs(ns.db.historial) do
		if time() - h.t > 10800 then break end
		if not h.entregado and not usados[h] and h.ganador ~= ns.Me() and ns.IdDe(h.link) == id then usados[h] = true; return h.ganador, h end
	end
end

function X:Leer()
	if not ns.db then return end
	local viejos, nuevos, ahora, usados = self.lista, {}, GetTime(), {}
	for bolsa = 0, NUM_BAG_SLOTS do
		for hueco = 1, GetContainerNumSlots(bolsa) do
			local link = GetContainerItemLink(bolsa, hueco)
			local s = link and Queda(bolsa, hueco)
			if s and s > 0 then
				local e
				-- el juego solo dice minutos enteros: si es el mismo de antes, sigue su cuenta con segundos
				for i, v in ipairs(viejos) do
					local r = v.fin - ahora
					if v.link == link and r >= s - 5 and r <= s + 65 then e = table.remove(viejos, i) break end
				end
				if not e then
					e = { link = link, id = ns.IdDe(link), fin = ahora + s, avisado = {} }
					for _, m in ipairs({ 60, 30, 15, 10 }) do if s <= m * 60 then e.avisado[m] = true end end
				end
				e.bolsa, e.hueco, e.icono = bolsa, hueco, (GetContainerItemInfo(bolsa, hueco))
				nuevos[#nuevos + 1] = e
			end
		end
	end
	table.sort(nuevos, function(a, b) return a.fin < b.fin end)
	for _, e in ipairs(nuevos) do e.para, e.h = Dueno(e.id, usados) end
	self.lista = nuevos
	if ns.Trato then ns.Trato:Pintar() end
	if ns.Reloj then ns.Reloj:Cambio() end
	if ns.VistaActual and ns.VistaActual() == "comercio" then ns.Refrescar() end
end

local cuando
function X:Mirar(seg) cuando = math.min(cuando or 1e9, GetTime() + (seg or 0.5)) end

function X:Decir(e)
	local r = e.fin - GetTime()
	if r <= 0 then return end
	ns.Decir(e.para and format("%s es de %s: ven a comerciar, quedan %s.", e.link, e.para, ns.Tiempo(r)) or format("%s se puede intercambiar aún %s.", e.link, ns.Tiempo(r)), "RAID")
end

local function Aviso(e, m)
	local texto = format("%d min para intercambiar %s%s", m, e.link, e.para and (" · es de " .. e.para) or "")
	if cfg().avisarYo then
		ns.Print("|cffff5a4c" .. texto .. "|r")
		RaidNotice_AddMessage(RaidWarningFrame, texto, ChatTypeInfo["RAID_WARNING"])
		PlaySound("RaidWarning")
		if cfg().destello and ns.Reloj then ns.Reloj:Destello() end
	end
	if cfg().avisarBanda and ns.EnGrupo() then ns.Decir(texto, "RAID") end
end

local tic = CreateFrame("Frame")
local acum = 0
tic:SetScript("OnUpdate", function(_, el)
	acum = acum + el
	if acum < 0.25 or not ns.db then return end
	acum = 0
	local ahora = GetTime()
	if cuando and ahora >= cuando then cuando = nil; X:Leer() end
	for _, e in ipairs(X.lista) do
		local r, m = e.fin - ahora, nil
		for _, k in ipairs({ 60, 30, 15, 10 }) do
			if r > 0 and r <= k * 60 and not e.avisado[k] then e.avisado[k] = true; if cfg()["m" .. k] then m = k end end
		end
		if m then Aviso(e, m) end
		if r <= -60 then X:Mirar(0) end
	end
end)
ns.On("BAG_UPDATE", function() X:Mirar(0.6) end)
ns.On("PLAYER_ENTERING_WORLD", function() X:Mirar(4) end)

-- ---------------------------------------------------------------- la ventana de comercio

local trato = {}
local function PonerUno(e)
	if not TradeFrame or not TradeFrame:IsShown() or CursorHasItem() then return end
	local link = GetContainerItemLink(e.bolsa, e.hueco)
	if link ~= e.link then return end
	for i = 1, 6 do
		if not GetTradePlayerItemLink(i) then
			PickupContainerItem(e.bolsa, e.hueco)
			ClickTradeButton(i)
			return true
		end
	end
end
function X:Poner(e)
	if not TradeFrame or not TradeFrame:IsShown() then ns.Print("abre comercio primero.") return end
	PonerUno(e)
end
function X:De(nombre)
	local l = {}
	for _, e in ipairs(self.lista) do if e.para == nombre and e.fin > GetTime() then l[#l + 1] = e end end
	return l
end

-- Todo lo que le debes y llevas encima: lo de arriba y, sin tiempo límite, lo que ganó y no se liga al recogerlo
function X:Debe(nombre)
	local l, cuenta, visto = self:De(nombre), {}, {}
	for _, e in ipairs(l) do cuenta[e.id] = (cuenta[e.id] or 0) + 1 end
	for _, e in ipairs(self.lista) do visto[e.bolsa .. ":" .. e.hueco] = true end
	for _, h in ipairs(ns.db.historial) do
		if time() - h.t > 10800 then break end
		local id = ns.IdDe(h.link)
		if id and h.ganador == nombre and not h.entregado then
			if (cuenta[id] or 0) > 0 then cuenta[id] = cuenta[id] - 1
			else
				local e
				for bolsa = 0, NUM_BAG_SLOTS do
					for hueco = 1, GetContainerNumSlots(bolsa) do
						local link = not e and not visto[bolsa .. ":" .. hueco] and GetContainerItemLink(bolsa, hueco)
						if link and ns.IdDe(link) == id then
							visto[bolsa .. ":" .. hueco] = true
							e = { link = link, id = id, bolsa = bolsa, hueco = hueco, para = nombre }
						end
					end
				end
				l[#l + 1] = e
			end
		end
	end
	return l
end
-- De eso, lo que aún no está puesto en el comercio
function X:PorPoner(nombre)
	local puesto, l = {}, {}
	for i = 1, 6 do local id = ns.IdDe(GetTradePlayerItemLink(i)); if id then puesto[id] = (puesto[id] or 0) + 1 end end
	for _, e in ipairs(self:Debe(nombre)) do
		if (puesto[e.id] or 0) > 0 then puesto[e.id] = puesto[e.id] - 1 else l[#l + 1] = e end
	end
	return l
end

ns.On("TRADE_SHOW", function()
	wipe(trato)
	trato.con = UnitName("NPC")
	X:Leer()
	local l = trato.con and X:De(trato.con) or {}
	if #l > 0 and cfg().autoPoner then
		ns.Print("pongo lo que ganó " .. trato.con .. ". Revísalo y acepta.")
		for i, e in ipairs(l) do ns.Despues(0.2 + (i - 1) * 0.4, function() if trato.con then PonerUno(e) end end) end
	end
	if ns.Reloj then ns.Reloj:Trato(trato.con, #l) end
end)
local function Foto()
	if not trato.con then return end
	trato.doy, trato.recibo = {}, {}
	for i = 1, 6 do
		local a, b = GetTradePlayerItemLink(i), GetTradeTargetItemLink(i)
		if a then local _, _, n = GetTradePlayerItemInfo(i); trato.doy[#trato.doy + 1] = { link = a, n = n or 1 } end
		if b then local _, _, n = GetTradeTargetItemInfo(i); trato.recibo[#trato.recibo + 1] = { link = b, n = n or 1 } end
	end
	trato.oroDoy, trato.oroRecibo = floor((GetPlayerTradeMoney() or 0) / 10000), floor((GetTargetTradeMoney() or 0) / 10000)
end
for _, e in ipairs({ "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_MONEY_CHANGED", "PLAYER_TRADE_MONEY" }) do ns.On(e, Foto) end

local function Texto(l, oro)
	local t = {}
	for _, x in ipairs(l or {}) do t[#t + 1] = x.link .. (x.n > 1 and (" x" .. x.n) or "") end
	if (oro or 0) > 0 then t[#t + 1] = oro .. " g" end
	return #t > 0 and table.concat(t, ", ") or nil
end
ns.On("UI_INFO_MESSAGE", function(_, msg)
	if msg ~= ERR_TRADE_COMPLETE or not trato.con then return end
	local con = trato.con
	for _, x in ipairs(trato.doy or {}) do
		local id, hecho = ns.IdDe(x.link), nil
		for _, it in ipairs(ns.Tiradas.objetos) do
			for _, g in ipairs(it.ganadores or {}) do
				if not hecho and it.id == id and g.nombre == con and not it.entregados[con] then ns.Tiradas:Entregado(it, con); hecho = true end
			end
		end
		if not hecho then
			for _, h in ipairs(ns.db.historial) do
				if time() - h.t > 10800 then break end
				if h.ganador == con and not h.entregado and ns.IdDe(h.link) == id then
					h.entregado = time()
					ns.Avisar("ENTREGADO", { link = h.link, id = id, ganador = con, fuente = h.fuente, reservado = h.reservado })
					break
				end
			end
		end
	end
	local doy, recibo = Texto(trato.doy, trato.oroDoy), Texto(trato.recibo, trato.oroRecibo)
	if cfg().anunciar and ns.EnGrupo() and (doy or recibo) then
		if doy then ns.Decir("Entregado a " .. con .. ": " .. doy, "RAID") end
		if recibo then ns.Decir("Recibido de " .. con .. ": " .. recibo, "RAID") end
	end
	trato.con = nil
	X:Mirar(1)
	ns.Refrescar()
end)
ns.On("TRADE_CLOSED", function() ns.Despues(1.5, function() if not (TradeFrame and TradeFrame:IsShown()) then trato.con = nil end end) end)
