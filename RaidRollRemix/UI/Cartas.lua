--[[ Raid Roll Remix 7 - UI/Cartas.lua
     Las tarjetas que ve cada jugador:
       · tirada: el objeto, cuánto mejora lo que llevas, un botón por categoría que tira el rango correcto, «Paso», y tu dado con
         el puesto en el que vas
       · puja GDKP
       · petición de un ayudante a quien reparte
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local K = {}
ns.Cartas = K
local format, max = string.format, math.max

local function Cabeza(f, dato)
	f.ic = W.Icono(f, 42); f.ic:SetPoint("TOPLEFT", 12, -44)
	local z = CreateFrame("Button", nil, f); z:SetAllPoints(f.ic)
	z:SetScript("OnEnter", function(s) local d = dato(); if d then UI.TipObjeto(s, d.link, "ANCHOR_LEFT") end end)
	z:SetScript("OnLeave", function() GameTooltip:Hide() end)
	z:SetScript("OnClick", function() local d = dato(); if d then HandleModifiedItemClick(d.link) end end)
	f.n = W.Texto(f, 13); f.n:SetPoint("TOPLEFT", 62, -45); f.n:SetWidth(f:GetWidth() - 74); f.n:SetHeight(15)
	f.s = W.Texto(f, 11, C.tenue, 2); f.s:SetPoint("TOPLEFT", 62, -62); f.s:SetWidth(f:GetWidth() - 74); f.s:SetHeight(26); f.s:SetJustifyV("TOP")
	local b = CreateFrame("StatusBar", nil, f); b:SetPoint("TOPLEFT", 12, -94); b:SetWidth(f:GetWidth() - 24); b:SetHeight(12)
	b:SetStatusBarTexture(UI.WHITE); b:SetMinMaxValues(0, 1)
	local bf = W.Tex(b, "BACKGROUND", C.hondo); bf:SetAllPoints()
	b.t = W.Texto(b, 10, nil, 2); b.t:SetPoint("CENTER")
	f.barra = b
end
local function PonObjeto(f, link)
	local nombre, _, cal, nivel, _, _, _, _, _, icono = GetItemInfo(link)
	local col = ITEM_QUALITY_COLORS[cal or 4] or ITEM_QUALITY_COLORS[4]
	f.ic:SetTexture(icono or "Interface\\Icons\\INV_Misc_QuestionMark")
	f.n:SetText(col.hex .. (nombre or ns.NombreDe(link)) .. "|r" .. (nivel and nivel > 1 and (" " .. H.tenue .. nivel .. "|r") or ""))
end
local function Barra(b, resta, total)
	local v = max(0, resta / max(1, total))
	b:SetValue(v); b.t:SetText(format("%d s", max(0, math.ceil(resta))))
	b:SetStatusBarColor(1 - v * 0.6, 0.25 + v * 0.45, 0.2)
end

K.Cabeza, K.PonObjeto, K.Barra = Cabeza, PonObjeto, Barra      -- también las usa la tarjeta del consejo

-- ================================================================= la tirada

local F, a
local function Crear()
	F = UI.Ventana("RaidRollRemixCarta", 380, 176, "Toca tirar", "posCarta", 0, 220)
	F:SetFrameStrata("DIALOG")
	Cabeza(F, function() return a end)
	F.d = W.Dado(F, 34); F.d:SetPoint("BOTTOMLEFT", 12, 10); F.d:Hide()
	F.pie = W.Texto(F, 11, nil, 2); F.pie:SetPoint("BOTTOMLEFT", 12, 42); F.pie:SetWidth(356); F.pie:SetHeight(13)
	F.b = {}
	F.paso = W.Boton(F, "Paso", 58, 26, function()
		if a.prueba then ns.Print("(prueba) pasarías.") else ns.Red:Pasar(a.sid, a.de) end
		F:Hide()
	end, nil, "Avisa a quien reparte de que no lo quieres: así no espera por ti.")
	F.paso:SetPoint("BOTTOMRIGHT", -12, 10)
	F:SetScript("OnUpdate", function(_, el)
		if not a then return end
		if a.rueda then      -- el dado da vueltas un momento antes de pararse
			a.rueda = a.rueda - el
			if a.rueda <= 0 then a.rueda = nil; F.d:Cara(UI.CaraDe(a.mio, a.tope)); K:Pintar() else F.d:Cara(math.random(6)) end
		end
		if a.acabada then return end
		local r = a.fin - GetTime()
		Barra(F.barra, r, a.duracion)
		if r < -4 then a.acabada = true; K:Pintar(); K:Irse() end
		a.tic = (a.tic or 0) + el
		if a.tic > 0.5 and a.mio then a.tic = 0; K:Pintar() end
	end)
end
function K:Irse() local mia = a; ns.Despues(6, function() if a == mia and F:IsShown() then F:Hide() end end) end

function K:Pintar()
	if not F or not a then return end
	PonObjeto(F, a.link)
	local yo = ns.Me()
	local puedo = not a.solo or a.solo[yo]
	local clases = ns.Tiradas:ClasesDe(a.link)
	local mia = select(2, UnitClass("player"))
	local s = "Reparte " .. (a.de or "?") .. ((a.copias or 1) > 1 and (" · hay " .. a.copias) or "")
	local lleva, nivel, dif = ns.Extras:Llevas(a.link)
	if clases and not clases[mia] then s = s .. "\n" .. H.rojo .. "Tu clase no lo usa|r"
	elseif lleva then s = s .. "\nLlevas " .. lleva .. " " .. nivel .. (dif > 0 and (H.verde .. " +" .. dif) or dif < 0 and (H.rojo .. " " .. dif) or (H.tenue .. " igual")) .. "|r" end
	F.s:SetText(s)
	F.titulo:SetText(ns.Extras:LoQuiero(a.link) and "|cffffd100* Está en tus deseos|r" or "Toca tirar")
	for _, b in ipairs(F.b) do b:Hide() end
	local tirado = a.mio ~= nil
	UI.Ver(F.d, tirado); UI.Ver(F.paso, not tirado and not a.acabada)
	if not tirado and not a.acabada then
		local x = 12
		for i, c in ipairs(a.cats) do
			local b = F.b[i]
			if not b then b = W.Boton(F, "", 80, 26, nil, i == 1 and "oro" or i == 2 and "verde" or nil); F.b[i] = b end
			b:Pon(c.nombre); b:SetWidth(max(70, b.t:GetStringWidth() + 18)); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", x, 10); x = x + b:GetWidth() + 4
			b.tip = "/roll " .. c.max
			b:SetScript("OnClick", function()
				if a.prueba then K:MiDado(nil, math.random(c.max), c.max) else RandomRoll(1, c.max) end
			end)
			UI.Si(b, puedo); b:Show()
		end
	end
	local desc, pie = ns.Tiradas:Descuento(yo), nil
	F.pie:ClearAllPoints(); F.pie:SetPoint("BOTTOMLEFT", tirado and 54 or 12, tirado and 20 or 42)
	if a.gana then pie = (a.gana:find(yo, 1, true) and (H.laton .. "¡Es para ti!|r ") or "") .. H.verde .. "Gana " .. a.gana .. "|r" .. (a.mio and (H.tenue .. " · sacaste " .. a.mio .. "|r") or "")
	elseif a.acabada then pie = "Tirada cerrada." .. (a.mio and (" Sacaste " .. a.mio .. ".") or "")
	elseif a.rueda then pie = "Rueda el dado..."
	elseif a.mio then
		pie = "Has sacado " .. H.laton .. a.mio .. "|r"
		if a.hoja then
			for i, e in ipairs((ns.Tiradas:Resultados(a.hoja))) do if e.nombre == yo and e.valida then pie = pie .. (i <= (a.copias or 1) and (H.verde .. " · vas ganando|r") or (" · vas " .. i .. ".º")) break end end
		end
	elseif not puedo then pie = H.tenue .. "Por este solo tiran " .. table.concat(a.soloL or {}, ", ") .. "|r"
	else pie = "¿Qué pides?" .. (desc > 0 and (H.rojo .. "  Llevas -" .. desc .. " por fallos|r") or "") end
	F.pie:SetText(pie)
end

function K:Mostrar(d)
	if not F then Crear() end
	d.fin = GetTime() + d.duracion
	if a and a.sid == d.sid and not a.acabada then a.fin, a.duracion = d.fin, d.duracion; self:Pintar() return end      -- alargada
	a = d
	F:Show(); self:Pintar()
	PlaySound(ns.Extras:LoQuiero(d.link) and "RaidWarning" or "ReadyCheck")
end
function K:MiDado(h, roll, tope)
	if not a or a.acabada or a.mio or (h and a.hoja and h ~= a.hoja) then return end
	a.mio, a.tope, a.rueda = roll, tope or 100, 0.7
	self:Pintar()
end
function K:Solo(sid, solo)
	if not a or a.sid ~= sid then return end
	a.solo, a.soloL = solo, {}
	for n in pairs(solo) do a.soloL[#a.soloL + 1] = n end
	table.sort(a.soloL); self:Pintar()
end
function K:Copias(sid, n) if a and a.sid == sid then a.copias = n; self:Pintar() end end
function K:Fin(sid, gana)
	if not a or a.sid ~= sid or not F then return end
	a.acabada, a.rueda = true, nil
	a.gana = gana and gana ~= "" and gana or nil
	if a.mio then F.d:Cara(a.gana and a.gana:find(ns.Me(), 1, true) and 7 or UI.CaraDe(a.mio, a.tope)) end
	if a.gana and a.gana:find(ns.Me(), 1, true) then PlaySound("LEVELUPSOUND") end
	F.barra:SetValue(0); F.barra.t:SetText("")
	self:Pintar(); self:Irse()
end
function K:Prueba()
	self:Mostrar({ sid = "prueba" .. GetTime(), de = ns.Me(), duracion = 15, cats = ns.Tiradas:Categorias(), prueba = true,
		link = GetInventoryItemLink("player", 16) or "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Fragmento de alma sombría]|h|r" })
end

-- ================================================================= puja GDKP

local S, p
local function Oro(n) return ns.GDKP.Oro(n) end
local function PintarPuja()
	PonObjeto(S, p.link)
	S.s:SetText("Subasta de " .. (p.de or "?") .. " · sube de " .. Oro(p.subida))
	local mia = p.mejor == ns.Me()
	if p.acabada then S.pie:SetText(p.gana and p.gana ~= "" and (H.verde .. "Gana " .. p.gana .. " por " .. Oro(p.oro or 0) .. "|r") or "Sin pujas.")
	else S.pie:SetText(p.mejor and ((mia and (H.verde .. "Vas ganando: ") or "Más alta: " .. p.mejor .. " ") .. H.laton .. Oro(p.oro) .. "|r") or ("Mínimo " .. Oro(p.min))) end
	S.b1:Pon(Oro(p.sig)); S.b2:Pon(Oro(p.sig + p.subida * 4))
	for _, b in ipairs({ S.b1, S.b2, S.ok }) do UI.Si(b, not p.acabada and not mia) end
end
local function CrearPuja()
	S = UI.Ventana("RaidRollRemixPuja", 380, 176, "Subasta GDKP", "posPuja", 0, 20)
	S:SetFrameStrata("DIALOG")
	Cabeza(S, function() return p end)
	S.pie = W.Texto(S, 13); S.pie:SetPoint("BOTTOMLEFT", 12, 42); S.pie:SetWidth(356); S.pie:SetHeight(15)
	local function Pujar(n) if p and not p.acabada and n then SendChatMessage(tostring(n), ns.EnBanda() and "RAID" or "PARTY") end end
	S.b1 = W.Boton(S, "", 92, 26, function() Pujar(p.sig) end, "oro"); S.b1:SetPoint("BOTTOMLEFT", 12, 10)
	S.b2 = W.Boton(S, "", 92, 26, function() Pujar(p.sig + p.subida * 4) end, "oro"); S.b2:SetPoint("LEFT", S.b1, "RIGHT", 4, 0)
	S.caja = W.Edit(S, 0, 0, 90, 26, "Tu puja"); S.caja:ClearAllPoints(); S.caja:SetPoint("LEFT", S.b2, "RIGHT", 4, 0); S.caja:SetNumeric(true)
	S.ok = W.Boton(S, "Pujar", 66, 26, function() local v = tonumber(S.caja:GetText()); if v then Pujar(v); S.caja:SetText("") end end); S.ok:SetPoint("LEFT", S.caja, "RIGHT", 4, 0)
	S.caja.Intro = function() S.ok:Click() end
	S:SetScript("OnUpdate", function() if p and not p.acabada then Barra(S.barra, p.fin - GetTime(), p.duracion) end end)
end
function K:Subasta(d)
	if not S then CrearPuja() end
	d.fin, d.sig, p = GetTime() + d.duracion, d.min, d
	S:Show(); PintarPuja(); PlaySound("ReadyCheck")
end
function K:SubastaPuja(sid, oro, nombre, sig, resta)
	if not S or not p or p.sid ~= sid then return end
	p.oro, p.mejor, p.sig = oro, nombre, sig or (oro + p.subida)
	if resta then p.fin = GetTime() + resta; p.duracion = max(p.duracion, resta) end
	PintarPuja()
end
function K:SubastaFin(sid, gana, oro)
	if not S or not p or p.sid ~= sid then return end
	p.acabada, p.gana, p.oro = true, gana, oro
	S.barra:SetValue(0); S.barra.t:SetText(""); PintarPuja()
	local mia = p
	ns.Despues(6, function() if p == mia then S:Hide() end end)
end

-- ================================================================= petición de un ayudante

function K:Peticion(de, modo, link)
	UI.Confirma(de .. " pide " .. (modo == "raid" and "un Raid Roll" or "una tirada") .. " por " .. link .. ". ¿La lanzas?", function()
		local it
		for _, x in ipairs(ns.Tiradas.objetos) do if x.estado == "pendiente" and x.link == link then it = x break end end
		it = it or ns.Tiradas:Anadir(link, "Pedido por " .. de)
		if modo == "raid" then ns.Tiradas:RaidRoll(it) else ns.Reparto:Lanzar(it, (modo == "MS" or modo == "OS" or modo == "CO") and modo or nil) end
	end)
end
