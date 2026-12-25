--[[ Raid Roll Remix 7 - UI/Consejo.lua
     · la tarjeta con la que cada jugador dice qué pide (una detrás de otra si hay varios objetos)
     · la página «Consejo» del panel: candidatos, lo que llevan, sus fallos, votos y adjudicar
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H, K = UI.W, UI.C, UI.H, ns.Cartas
local L = ns.Consejo
local format, max = string.format, math.max

-- ================================================================= la tarjeta de respuesta

local P = {}
ns.Respuesta = P
local F, s
local function Pendiente()
	for _, x in ipairs(L.sesiones) do if x.abierta and not x.cerrada and not x.resp[ns.Me()] and not x.oculta then return x end end
end
local function Crear()
	F = UI.Ventana("RaidRollRemixRespuesta", 430, 210, "Consejo de botín", "posRespuesta", 0, 220)
	F:SetFrameStrata("DIALOG")
	K.Cabeza(F, function() return s end)
	F.nota = W.Edit(F, 12, -114, 406, 24, "Nota para el consejo (opcional): «4 piezas», «última mejora»...")
	F.nota:SetMaxLetters(60)
	F.pie = W.Texto(F, 11, nil, 2); F.pie:SetPoint("TOPLEFT", 12, -146); F.pie:SetWidth(406); F.pie:SetHeight(13)
	local x = 12
	for i, r in ipairs(L.RESP) do
		local b = W.Boton(F, r.nombre, 78, 28, function()
			if not s then return end
			local cual = s
			F.nota:ClearFocus()
			L:Responder(cual, r.clave, F.nota:GetText())
			F.nota:SetText("")
			P:Mirar()
		end, i <= 2 and "oro" or i == 3 and "verde" or nil)
		b:SetPoint("BOTTOMLEFT", x, 10); x = x + 82
	end
	F.x:SetScript("OnClick", function() if s then s.oculta = true end; F:Hide(); P:Mirar() end)
	F:SetScript("OnUpdate", function() if s then K.Barra(F.barra, s.fin - GetTime(), s.duracion) end end)
end
-- Enseña el siguiente objeto que me falte por contestar, o se cierra
function P:Mirar()
	local x, cuantos = Pendiente(), 0
	if not x then s = nil; if F then F:Hide() end return end
	if not F then Crear() end
	for _, y in ipairs(L.sesiones) do if y.abierta and not y.cerrada and not y.resp[ns.Me()] and not y.oculta then cuantos = cuantos + 1 end end
	if x ~= s then PlaySound(ns.Extras:LoQuiero(x.link) and "RaidWarning" or "ReadyCheck") end
	s = x
	K.PonObjeto(F, s.link)
	F.titulo:SetText("Consejo de botín" .. (cuantos > 1 and ("  " .. H.tenue .. "quedan " .. cuantos .. "|r") or ""))
	local t = "Reparte " .. (s.de or "?")
	local clases = ns.Tiradas:ClasesDe(s.link)
	local lleva, nivel, dif = ns.Extras:Llevas(s.link)
	if clases and not clases[select(2, UnitClass("player"))] then t = t .. "\n" .. H.rojo .. "Tu clase no lo usa|r"
	elseif lleva then t = t .. "\nLlevas " .. lleva .. " " .. nivel .. (dif > 0 and (H.verde .. " +" .. dif) or dif < 0 and (H.rojo .. " " .. dif) or (H.tenue .. " igual")) .. "|r" end
	F.s:SetText(t)
	local desc = ns.Tiradas:Descuento(ns.Me())
	F.pie:SetText((ns.Extras:LoQuiero(s.link) and "|cffffd100* Está en tus deseos.|r " or "") .. "¿Qué pides?" .. (desc > 0 and (H.rojo .. "  El consejo verá tus fallos: -" .. desc .. "|r") or ""))
	F:Show()
end

-- ================================================================= la página del panel

local V = {}
local COL = { BIS = H.laton, MS = H.verde, OS = H.azul, CO = H.naranja, PASA = H.tenue }
local function Vista()
	local v = L.vista
	if not v or not L:Buscar(v.sid) then v = L.sesiones[#L.sesiones]; L.vista = v end
	return v
end
local function Estado(x)
	if x.cerrada then return x.ganador and (H.verde .. "para " .. x.ganador .. "|r") or (H.tenue .. "sin repartir|r") end
	local nr = 0
	for _ in pairs(x.resp) do nr = nr + 1 end
	return x.abierta and (H.naranja .. "contestando · " .. nr .. "|r") or (H.laton .. "a votar · " .. nr .. "|r")
end
local function Dar(x, nombre) UI.Confirma("¿Darle " .. x.link .. " a " .. nombre .. "?", function() L:Dar(x, nombre) end) end

UI.Paginas.consejo = { titulo = "Consejo", sub = "Loot Council: qué pide cada uno, qué lleva, qué ha fallado y a quién vota el consejo",
	crear = function(p)
		V.ses = W.Tabla(p, 0, 0, 236, 240, { { f = function(x)
			local col = ITEM_QUALITY_COLORS[x.calidad] or ITEM_QUALITY_COLORS[4]
			return col.hex .. x.nombre .. "|r\n" .. Estado(x)
		end } }, { alto = 36, sinTitulos = true, icono = function(x) return x.icono end, vacio = "Nada en el consejo.\nPon el modo «Consejo» y pulsa\n«Al consejo» en un objeto.",
			clic = function(_, x) if not HandleModifiedItemClick(x.link) then L.vista = x end ns.Refrescar() end, tip = function(f, x) UI.TipObjeto(f, x.link) end,
			pinta = function(r, x) if x == Vista() then UI.Marca(r, C.laton, 0.18) end end })
		-- quién vota
		local cfg = function() return L:Cfg() end
		local c = W.Caja(p, 0, -248, 236, 272, C.tapete); V.c = c
		W.Rotulo(c, 10, -8, "QUIÉN VOTA (cuando repartes tú)")
		W.Casilla(c, 10, -26, "El líder y los ayudantes", function() return cfg().oficiales end, function(v) cfg().oficiales = v end, "Además de los que añadas abajo.", 214)
		V.mi = W.Tabla(c, 8, -48, 220, 124, { { f = function(x) return ns.Color(x.n, x.clase) .. (x.fijo and "" or (H.tenue .. "  por su rango|r")) end } },
			{ sinTitulos = true, alto = 20, vacio = "Solo tú.", clic = function(_, x) if x.fijo then cfg().miembros[x.n] = nil; ns.Refrescar() end end,
				tip = function(f, x) UI.Tip(f, x.n, x.fijo and "Clic: quitarlo del consejo." or "Vota por ser líder, ayudante o quien reparte.") end })
		local a = W.Boton(c, "Añadir a alguien...", 220, 22, function(b) UI.MenuJugadores(b, "Al consejo", function(x) if x then cfg().miembros[x] = true end end) end); a:SetPoint("TOPLEFT", 8, -178)
		W.Campo(c, 10, -206, 216, "Segundos para contestar", 52, function() return cfg().duracion end, function(v) cfg().duracion = math.floor(v) end, { 15, 600 })
		W.Casilla(c, 10, -232, "Abrir esta página si voto yo", function() return cfg().abrir end, function(v) cfg().abrir = v end, nil, 214)
		-- ficha
		local f = W.Caja(p, 246, 0, 574, 70, C.tapete)
		V.ic = W.Icono(f, 46); V.ic:SetPoint("TOPLEFT", 10, -10)
		local z = CreateFrame("Button", nil, f); z:SetAllPoints(V.ic)
		z:SetScript("OnEnter", function(b) if V.s then UI.TipObjeto(b, V.s.link) end end); z:SetScript("OnLeave", function() GameTooltip:Hide() end)
		z:SetScript("OnClick", function() if V.s then HandleModifiedItemClick(V.s.link) end end)
		V.n = W.Texto(f, 15); V.n:SetPoint("TOPLEFT", 66, -10); V.n:SetWidth(496); V.n:SetHeight(18)
		V.t = W.Texto(f, 11, C.tenue, 2); V.t:SetPoint("TOPLEFT", 66, -31); V.t:SetWidth(496); V.t:SetHeight(13)
		V.b = CreateFrame("StatusBar", nil, f); V.b:SetPoint("BOTTOMLEFT", 66, 8); V.b:SetWidth(498); V.b:SetHeight(12); V.b:SetStatusBarTexture(UI.WHITE); V.b:SetMinMaxValues(0, 1)
		local bg = W.Tex(V.b, "BACKGROUND", C.hondo); bg:SetAllPoints()
		V.b.t = W.Texto(V.b, 10, nil, 2); V.b.t:SetPoint("CENTER")
		-- candidatos
		V.l = W.Tabla(p, 246, -78, 574, 376, {
			{ t = "Jugador", w = 104, f = function(e) return ns.Color(e.nombre, e.clase) end },
			{ t = "Pide", w = 76, f = function(e) return COL[e.r.clave] .. L.POR[e.r.clave].nombre .. "|r" end },
			{ t = "Lleva", w = 84, f = function(e) local d = e.r.dif; return e.r.nivel and (e.r.nivel .. (d and ((d > 0 and H.verde .. " +" .. d or d < 0 and H.rojo .. " " .. d or H.tenue .. " =") .. "|r") or "")) or (H.tenue .. "?|r") end },
			{ t = "Hoy", w = 36, j = "RIGHT", f = function(e) return e.ganados > 0 and (H.naranja .. e.ganados .. "|r") or (H.tenue .. "0|r") end },
			{ t = "Fallos", w = 48, j = "RIGHT", f = function(e) return e.fallos > 0 and (H.rojo .. "-" .. e.fallos .. "|r") or (H.tenue .. "0|r") end },
			{ t = "Votos", w = 44, j = "RIGHT", s = 13, f = function(e) return e.votos > 0 and (H.laton .. e.votos .. "|r") or "" end },
			{ t = "  Nota", f = function(e) return e.r.nota and ("  " .. e.r.nota) or "" end },
		}, { vacio = "Aquí saldrá lo que pide cada uno.",
			clic = function(r, e, b)
				local x = V.s
				if IsModifiedClick() and e.r.equipo then HandleModifiedItemClick(e.r.equipo) return end
				if b ~= "RightButton" then if not x.cerrada then L:Votar(x, e.nombre) end return end
				local m = { { e.nombre, titulo = true } }
				if not x.cerrada and L:EsConsejo(ns.Me(), x) then m[#m + 1] = { x.votos[ns.Me()] == e.nombre and "Quitarle mi voto" or "Votarle", function() L:Votar(x, e.nombre) end } end
				if not x.cerrada and not x.pasivo then m[#m + 1] = { "Dárselo", function() Dar(x, e.nombre) end } end
				m[#m + 1] = { "Susurrarle", function() ChatFrame_SendTell(e.nombre) end }
				UI.Menu(r, m, 180)
			end,
			tip = function(f2, e)
				if e.r.equipo then UI.TipObjeto(f2, e.r.equipo) else UI.Tip(f2, e.nombre, "No se sabe lo que lleva en ese hueco.") end
				GameTooltip:AddLine(" ")
				if #e.quien > 0 then GameTooltip:AddLine("Le votan: " .. table.concat(e.quien, ", "), 0.9, 0.7, 0.3, true) end
				if e.r.nota then GameTooltip:AddLine("Nota: " .. e.r.nota, 0.9, 0.9, 0.8, true) end
				GameTooltip:AddLine("Clic: votar o quitar el voto · Clic derecho: más", 0.5, 0.65, 0.55); GameTooltip:Show()
			end,
			pinta = function(r, e)
				if V.s.votos[ns.Me()] == e.nombre then UI.Marca(r, C.laton, 0.22) end
				if V.s.ganador == e.nombre then UI.Marca(r, C.verde, 0.22) end
				r:SetAlpha(e.r.clave == "PASA" and 0.5 or 1)
			end })
		V.pie = W.Texto(p, 11, C.tenue, 2); V.pie:SetPoint("TOPLEFT", 248, -462); V.pie:SetWidth(570); V.pie:SetHeight(13)
		V.dar = W.Boton(p, "Dar al más votado", 150, 26, function() local e = L:Lista(V.s)[1]; if e then Dar(V.s, e.nombre) end end, "oro", "A igualdad de votos gana quien pide con más prioridad, tiene menos fallos y mejora más.")
		V.otro = W.Boton(p, "Dárselo a...", 100, 26, function(b) local x = V.s; UI.MenuJugadores(b, "Dárselo a", function(q) Dar(x, q) end) end)
		V.cie = W.Boton(p, "Cerrar respuestas", 130, 26, function() L:CerrarRespuestas(V.s) end)
		V.mas = W.Boton(p, "+30 s", 60, 26, function() L:Alargar(V.s, 30) end)
		V.anu = W.Boton(p, "Anular", 74, 26, function() L:Anular(V.s) end, "rojo", "El objeto vuelve a quedar pendiente.")
		V.todos = { V.dar, V.otro, V.cie, V.mas, V.anu }
	end,
	pintar = function(p)
		local l = {}
		for i = #L.sesiones, 1, -1 do l[#l + 1] = L.sesiones[i] end
		V.ses:Datos(l)
		local mi, banda = {}, ns.Plantilla()
		local fijos = L:Cfg().miembros
		for x in pairs(L:Miembros()) do mi[#mi + 1] = { n = x, clase = banda[x] and banda[x].clase, fijo = fijos[x] } end
		for x in pairs(fijos) do if not banda[x] then mi[#mi + 1] = { n = x, fijo = true } end end
		table.sort(mi, function(a, b) return a.n < b.n end)
		V.mi:Datos(mi)
		local x = Vista()
		V.s = x
		V.ic:SetTexture(x and x.icono or "Interface\\Icons\\INV_Misc_GroupNeedMore")
		V.n:SetText(x and x.link or "Consejo de botín")
		local yo = x and L:EsConsejo(ns.Me(), x)
		local quien = {}
		if x then for m in pairs(x.miembros) do quien[#quien + 1] = m end table.sort(quien) end
		V.t:SetText(x and ("Reparte " .. x.de .. " · votan " .. table.concat(quien, ", ")) or "En este modo cada uno dice qué pide y el consejo decide.")
		for _, b in ipairs(V.todos) do b:Hide() end
		if not x then V.l:Datos({}); V.pie:SetText(""); V.b:SetValue(0); V.b.t:SetText("") return end
		local lista = yo and L:Lista(x) or {}
		V.l:Datos(lista)
		if not x.abierta then V.b:SetValue(0); V.b.t:SetText(x.cerrada and "decidido" or "a votar") end
		if x.cerrada then V.pie:SetText(x.ganador and (H.verde .. "Fue para " .. x.ganador .. ".|r") or "Quedó sin repartir.")
		elseif not yo then V.pie:SetText("Solo el consejo ve lo que pide cada uno.")
		else
			local f = L:Faltan(x)
			V.pie:SetText(#f > 0 and ("Faltan por contestar: " .. table.concat(f, ", ")) or "Han contestado todos.")
		end
		if not x.pasivo and not x.cerrada then
			UI.EnFila(p, 246, -484, x.abierta and { V.dar, V.otro, V.cie, V.mas, V.anu } or { V.dar, V.otro, V.mas, V.anu })
			UI.Si(V.dar, lista[1] and lista[1].r.clave ~= "PASA")
		end
	end }

function ns.RelojConsejo()
	local x = V.s
	if x and x.abierta and V.b and V.b:IsVisible() then K.Barra(V.b, x.fin - GetTime(), x.duracion) end
end
