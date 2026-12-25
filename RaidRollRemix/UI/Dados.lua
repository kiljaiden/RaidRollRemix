--[[ Raid Roll Remix 7 - UI/Dados.lua
     LA VENTANITA: la ventana principal del addon. Recupera cómo se usaba la de Raid Roll de toda la vida —nombre del objeto en su
     pestaña con los segundos delante, lista «# Jugador Dado Gr.», Anterior / Siguiente y las dos casillas— con código propio.
     Debajo se le pega la ventana del botín (UI/Botin.lua) y «Panel» abre la ventana grande.
     Dos aspectos: «clásica» (marco de Blizzard) y «taberna» (madera y tapete).
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local D = {}
ns.Dados = D
local format, max, min = string.format, math.max, math.min

local ALTO = 16
local hechas, F = {}, nil          -- una ventana por aspecto
local function cfg() return ns.db.dados end

local function Boton(p, clasica, texto, w, h, fn, tip, tono)
	if not clasica then return W.Boton(p, texto, w, h, fn, tono, tip) end
	local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	b:SetWidth(w); b:SetHeight(h); b:SetText(texto)
	b:GetFontString():SetFont("Fonts\\FRIZQT__.TTF", 10, "")
	b.Pon = b.SetText
	b:SetScript("OnClick", fn)
	b:SetScript("OnEnter", function(s) if tip then UI.Tip(s, s:GetText(), tip, "ANCHOR_TOP") end end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end
local function Casilla(p, clasica, texto, clave, tip)
	local function get() return cfg()[clave] end
	local function set(v) cfg()[clave] = v end
	if not clasica then return W.Casilla(p, 0, 0, texto, get, set, tip, 190) end
	local c = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
	c:SetWidth(20); c:SetHeight(20); c:SetHitRectInsets(0, -160, 0, 0)
	c.t = W.Texto(c, 10, { 1, 0.82, 0 }); c.t:SetPoint("LEFT", c, "RIGHT", 1, 0); c.t:SetText(texto)
	c.Update = function() c:SetChecked(get()) end
	c:SetScript("OnClick", function() set(c:GetChecked() and true or false); ns.Refrescar() end)
	c:SetScript("OnEnter", function() UI.Tip(c, texto, tip) end)
	c:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return c
end
local function Marco(f, clasica)
	if clasica then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 20, insets = { left = 5, right = 5, top = 5, bottom = 5 } })
	else W.Plano(f, C.fondo, C.laton, 0.97) end
end

D.Boton, D.Marco = Boton, Marco

-- Selector de modo: cuatro botones seguidos; el encendido es como se reparte ahora. s:Pintar() lo pone al día
function D.Selector(p, clasica, ancho, alto)
	local s = CreateFrame("Frame", nil, p)
	local n = #ns.Reparto.MODOS
	local w = math.floor((ancho - (n - 1) * 2) / n)
	s:SetWidth(ancho); s:SetHeight(alto)
	s.b = {}
	for i, m in ipairs(ns.Reparto.MODOS) do
		local b = Boton(s, clasica, m.nombre, w, alto, function() ns.Reparto:Poner(m.clave) end, m.tip)
		b:SetPoint("LEFT", (i - 1) * (w + 2), 0)
		s.b[i] = b
	end
	function s:Pintar()
		local modo, mando = ns.Reparto:Modo(), ns.Mando()
		for i, m in ipairs(ns.Reparto.MODOS) do
			local b, on = s.b[i], m.clave == modo
			b:Pon(on and ("|cffffd100" .. m.nombre .. "|r") or ("|cffa8a8a0" .. m.nombre .. "|r"))
			if on then b:LockHighlight() else b:UnlockHighlight() end
			UI.Si(b, mando or on)
		end
	end
	return s
end

local function Mover(f, asa)
	asa:EnableMouse(true); asa:RegisterForDrag("LeftButton")
	asa:SetScript("OnDragStart", function() f:StartMoving() end)
	asa:SetScript("OnDragStop", function() f:StopMovingOrSizing(); local a, _, b, x, y = f:GetPoint(); cfg().pos = { a, b, x, y } end)
end

local function Opciones(ancla)
	local c, m = cfg(), {}
	local function Si(t, k, tip) m[#m + 1] = { t, function() c[k] = not c[k] end, marca = c[k] and true or false, tip = tip } end
	m[1] = { "Ventanita", titulo = true }
	Si("Abrirla al empezar una tirada", "abrirAlTirar")
	Si("Abrirla con los dados sueltos", "abrirSueltas", "Cuando alguien tira sin que se haya anunciado nada.")
	Si("Ver el grupo", "grupo")
	Si("Ver lo que pide cada uno", "categoria")
	m[#m + 1] = { "Filas: " .. c.filas, titulo = true }
	for _, n in ipairs({ 5, 8, 10, 15 }) do m[#m + 1] = { n .. " filas", function() c.filas = n end, marca = c.filas == n } end
	m[#m + 1] = { "Aspecto", titulo = true }
	for _, x in ipairs({ { "clasica", "Clásica" }, { "taberna", "Taberna" } }) do
		m[#m + 1] = { x[2], function() local v = F and F:IsShown(); if F then F:Hide() end c.piel = x[1]; if v then D:Abrir() end end, marca = c.piel == x[1] }
	end
	m[#m + 1] = { "Dados en blanco (empezar lista nueva)", function() ns.Tiradas:HojaLibre() end }
	UI.Menu(ancla, m, 260)
end

local function Crear(piel)
	local clasica = piel == "clasica"
	local f = CreateFrame("Frame", "RaidRollRemixDados" .. (clasica and "" or "Taberna"), UIParent)
	f:SetFrameStrata("MEDIUM"); f:SetToplevel(true); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
	Marco(f, clasica); Mover(f, f)
	f.clasica = clasica
	-- pestaña con el nombre del objeto
	local n = CreateFrame("Button", nil, f)
	n:SetHeight(30); n:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 36, clasica and -7 or -1); Marco(n, clasica); Mover(f, n)
	n:SetFrameLevel(f:GetFrameLevel() + 3)
	n.t = W.Texto(n, 12); n.t:SetPoint("CENTER")
	n:SetScript("OnEnter", function(s) local h = ns.Tiradas:Vista(); if h and h.link then UI.TipObjeto(s, h.link, "ANCHOR_TOP") end end)
	n:SetScript("OnLeave", function() GameTooltip:Hide() end)
	n:SetScript("OnClick", function() local h = ns.Tiradas:Vista(); if h and h.link then HandleModifiedItemClick(h.link) end end)
	f.nombre = n
	-- el logo, asomando por la esquina
	local lg = CreateFrame("Button", nil, f)
	lg:SetWidth(72); lg:SetHeight(72); lg:SetPoint("TOPLEFT", -36, 44); lg:SetFrameLevel(n:GetFrameLevel() + 2)
	local lt = lg:CreateTexture(nil, "ARTWORK"); lt:SetTexture(ns.MEDIA .. "logo"); lt:SetAllPoints()
	Mover(f, lg)
	lg:SetScript("OnClick", function() ns.Alternar() end)
	lg:SetScript("OnEnter", function(s) UI.Tip(s, "Raid Roll Remix", "Clic: el panel grande. Arrastra para mover la ventanita.\n" .. ns.DEDICATORIA .. ".") end)
	lg:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f:SetClampRectInsets(-36, 0, 44, 0)
	local x
	if clasica then x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetWidth(24); x:SetHeight(24); x:SetPoint("TOPRIGHT", -3, -3)
	else x = W.Boton(f, "x", 18, 16, nil, "rojo"); x:SetPoint("TOPRIGHT", -5, -5) end
	x:SetScript("OnClick", function() f:Hide() end)
	x:SetFrameLevel(n:GetFrameLevel() + 1)
	-- cabecera
	f.cab = {}
	for i, s in ipairs({ "", "Jugador", "Dado", "Pide", "Gr." }) do
		local t = W.Texto(f, 11, clasica and { 1, 0.82, 0 } or C.laton); t:SetText(s); f.cab[i] = t
	end
	f.filas = {}
	for i = 1, 15 do
		local r = CreateFrame("Button", nil, f)
		r:SetHeight(ALTO); r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		r.bg = W.Tex(r, "BACKGROUND", C.laton, 0); r.bg:SetAllPoints()
		local hl = W.Tex(r, "HIGHLIGHT", { 1, 1, 1 }, 0.08); hl:SetAllPoints()
		r.c = {}
		for k = 1, 5 do r.c[k] = W.Texto(r, 12); r.c[k]:SetHeight(13) end
		r:SetScript("OnClick", function(s, b)
			if not s.e then return end
			if b == "RightButton" or s.h.pasivo then UI.MenuDado(s, s.h, s.e) else ns.Tiradas:Apartar(s.h, s.e.nombre) end
		end)
		r:SetScript("OnEnter", function(s) if s.e then UI.TipDado(s, s.h, s.e) end end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.filas[i] = r
	end
	f:EnableMouseWheel(true); f.off = 0
	f:SetScript("OnMouseWheel", function(_, d) f.off = max(0, f.off - d); D:Pintar() end)
	f.linea = W.Texto(f, 10, C.tenue, 2); f.linea:SetHeight(12); f.linea:SetJustifyH("CENTER")
	-- botones de siempre
	f.ant = Boton(f, clasica, "Anterior", 62, 20, function() f.off = 0; ns.Tiradas:Mover(-1) end, "La tirada anterior.")
	f.sig = Boton(f, clasica, "Siguiente", 66, 20, function() f.off = 0; ns.Tiradas:Mover(1) end, "La tirada siguiente.")
	f.med = Boton(f, clasica, "", 84, 20, function() if f.accion then f.accion() end end, nil, "oro")
	f.todas = Casilla(f, clasica, "Ver todos los dados (p. ej. 1-50)", "todas", "También los que no cuentan: otro rango, fuera de la banda, tarde...")
	f.sueltas = Casilla(f, clasica, "Recoger dados sin anunciar", "sueltas", "Apunta los /roll aunque nadie haya anunciado un objeto.")
	f.rep = Boton(f, clasica, "", 100, 20, function(s) ns.Reparto:Menu(s) end, "Dados normales, reservas (SoftReserve), GDKP o consejo (Loot Council). Lo elige quien reparte.")
	f.panel = Boton(f, clasica, "Panel", 62, 20, function() ns.Alternar() end, "Abre el panel grande: reservas, fallos, comercio, GDKP, historial y ajustes.")
	f.ops = Boton(f, clasica, "Opciones", 66, 20, function(s) Opciones(s) end)
	f.ver = Boton(f, clasica, "Botín", 84, 20, function() ns.Botin:Alternar() end, "Enseña u oculta la ventana del botín.")
	f:SetScript("OnShow", function() if cfg().botin and not cfg().suelto then ns.Botin:Abrir() end end)
	f:SetScript("OnHide", function() if not cfg().suelto then ns.Botin:Cerrar() end end)
	f:Hide()
	return f
end

-- Lanza la tirada si reparto yo; si no, se la pide a quien reparte
function D.Tirar(it, cat)
	if ns.Mando() then ns.Reparto:Lanzar(it, cat) else ns.Red:Pedir(it.link) end
end
function UI.MenuObjeto(ancla, it)
	local T = ns.Tiradas
	local m = { { it.nombre, titulo = true } }
	if T:Libre(it) then
		if ns.Mando() then
			for _, c in ipairs(T:Categorias()) do m[#m + 1] = { "Tirar de " .. c.nombre, function() T:Empezar(it, c.clave) end } end
			if ns.db.modo ~= "rondas" then m[#m + 1] = { "Tirar de todo a la vez", function() T:Empezar(it) end, tip = T:TextoCategorias() } end
			m[#m + 1] = { "Llevar al consejo", function() ns.Consejo:Empezar(it) end }
		else m[#m + 1] = { "Pedir que se tire", function() D.Tirar(it) end } end
		m[#m + 1] = { ns.Extras:LoQuiero(it.link) and "Quitar de mis deseos" or "Lo quiero (lista de deseos)", function() ns.Extras:Quiero(it.link) end }
		m[#m + 1] = { "Raid Roll entre toda la banda", function() T:RaidRoll(it) end }
		m[#m + 1] = { "Sorteo solo en mi grupo", function() T:RaidRoll(it, true) end }
		m[#m + 1] = { "Subastar (GDKP)", function() ns.GDKP:Empezar(it) end }
		m[#m + 1] = { "Hay una copia más (x" .. it.cantidad + 1 .. ")", function() it.cantidad = it.cantidad + 1 end }
		if it.cantidad > 1 then m[#m + 1] = { "Hay una copia menos", function() it.cantidad = it.cantidad - 1 end } end
	end
	local p = T:Pendiente(it)
	if p then
		m[#m + 1] = { "Entregar a " .. p, function() T:Entregar(it) end }
		m[#m + 1] = { "Marcar entregado a " .. p, function() T:Entregado(it, p) end }
	end
	if it.estado == "pendiente" or it.estado == "terminado" then
		m[#m + 1] = { "Dárselo a...", function() UI.MenuJugadores(ancla, "Dárselo a", function(n) T:DarA(it, n) end) end }
		for _, x in ipairs({ { "desencantador", "Para desencantar", "desencantar" }, { "banco", "Al banco", "banco" } }) do
			local q = ns.Trim(ns.db[x[1]])
			if q ~= "" then m[#m + 1] = { x[2] .. " (" .. q .. ")", function() T:DarA(it, q, x[3]); if GetNumLootItems() > 0 then T:Entregar(it, q) end end } end
		end
	end
	if it.consejo then m[#m + 1] = { "Ver en el consejo", function() ns.Consejo.vista = ns.Consejo:DeObjeto(it); ns.Abrir("consejo") end } end
	m[#m + 1] = { H.rojo .. "Quitar de la mesa|r", function() T:Quitar(it) end }
	UI.Menu(ancla, m, 240)
end

local function Titulo(h, resta)
	if not h then return H.tenue .. "Raid Roll|r" end
	local s = (h.link or h.nombre) .. ((h.plazas or 1) > 1 and (" x" .. h.plazas) or "")
	if resta then s = "(" .. math.ceil(max(0, resta)) .. ") " .. s end
	return s
end
local function PonNombre(h)
	F.nombre.t:SetText(Titulo(h, h and h.estado == "tirando" and h.fin and h.fin - GetTime()))
	F.nombre:SetWidth(max(90, F.nombre.t:GetStringWidth() + 26))
end
function D:Reloj(h) if F and F:IsShown() and ns.Tiradas:Vista() == h then PonNombre(h) end end

function D:Pintar()
	if not F or not F:IsShown() then return end
	local c, T = cfg(), ns.Tiradas
	local h = T:Vista()
	-- columnas
	local x, xs, ws = 11, {}, { 20, 92, 40, c.categoria and 62 or 0, c.grupo and 24 or 0 }
	for k = 1, 5 do xs[k] = x; x = x + ws[k] end
	local ancho = max(238, x + 14)
	F:SetWidth(ancho)
	for k = 1, 5 do F.cab[k]:ClearAllPoints(); F.cab[k]:SetPoint("TOPLEFT", xs[k], -12); UI.Ver(F.cab[k], ws[k] > 0) end
	PonNombre(h)
	-- dados
	local lista, vis, gana = {}, {}, {}
	if h then
		lista = T:Resultados(h)
		for _, g in ipairs(h.ganadores) do gana[g.nombre] = true end
		if h.desempate and h.estado == "terminada" then
			-- tras el desempate se ven delante los empatados y detrás el resto de la primera ronda
			local ya = {}
			for _, e in ipairs(lista) do ya[e.nombre] = true end
			local d = h.desempate
			h.desempate = nil
			for _, e in ipairs((T:Resultados(h))) do if not ya[e.nombre] then lista[#lista + 1] = e end end
			h.desempate = d
		end
		for _, e in ipairs(lista) do if e.valida or c.todas or h.fuera[e.nombre] then vis[#vis + 1] = e end end
	end
	F.off = min(F.off, max(0, #vis - c.filas))
	for i, r in ipairs(F.filas) do
		if i > c.filas then r:Hide() else
			local e = vis[i + F.off]
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -27 - (i - 1) * ALTO); r:SetWidth(ancho - 12)
			for k = 1, 5 do r.c[k]:ClearAllPoints(); r.c[k]:SetPoint("LEFT", xs[k] - 6, 0); r.c[k]:SetWidth(max(1, ws[k] - 3)); UI.Ver(r.c[k], ws[k] > 0) end
			r.e, r.h = e, h
			r.c[1]:SetText(H.tenue .. (i + F.off) .. ":|r")
			if e then
				r.c[2]:SetText(ns.Color(e.nombre, e.clase))
				local ajuste = e.desc > 0 or e.racha > 0
				r.c[3]:SetText((not e.valida and H.rojo or ajuste and H.naranja or "|cffffffff") .. e.final .. (e.valida and "" or "*") .. "|r" .. (e.veces > 1 and H.tenue .. " (" .. e.veces .. ")|r" or ""))
				r.c[4]:SetText((e.aviso and H.naranja or H.tenue) .. (e.cat and e.cat.nombre or (e.low .. "-" .. e.high)) .. "|r")
				r.c[5]:SetText(H.tenue .. (e.grupo or "") .. "|r")
				r:SetAlpha(h.fuera[e.nombre] and 0.4 or 1)
				r.bg:SetVertexColor(C.laton[1], C.laton[2], C.laton[3], gana[e.nombre] and 0.30 or 0)
			else for k = 2, 5 do r.c[k]:SetText("") end; r:SetAlpha(1); r.bg:SetVertexColor(1, 1, 1, 0) end
			r:Show()
		end
	end
	local y = -27 - c.filas * ALTO - 3
	-- una línea con lo importante
	local pos, total = T:Posicion()
	local txt
	if not h then txt = "Esperando dados"
	elseif h.estado == "tirando" then
		local f, tot = T:Faltan(h)
		txt = h.solo and ("Solo tiran " .. table.concat(h.solo, ", ")) or ns.EnGrupo() and (tot - #f .. " de " .. tot .. " han contestado") or "Tirando"
	elseif #h.ganadores > 0 then
		local l = {}
		for _, g in ipairs(h.ganadores) do l[#l + 1] = g.nombre end
		txt = H.verde .. "Gana " .. table.concat(l, ", ") .. "|r"
	elseif h.empate then txt = H.naranja .. "Empate: " .. table.concat(h.empate, ", ") .. "|r"
	elseif h.anulada then txt = "Tirada anulada" else txt = h.libre and "Dados sin anunciar" or "Nadie ha ganado" end
	F.linea:ClearAllPoints(); F.linea:SetPoint("TOPLEFT", 10, y); F.linea:SetWidth(ancho - 20)
	F.linea:SetText((total > 0 and (H.tenue .. pos .. "/" .. total .. "|r  ") or "") .. txt)
	y = y - 16
	-- fila de siempre: Anterior · acción · Siguiente
	F.ant:ClearAllPoints(); F.ant:SetPoint("TOPLEFT", 9, y); F.sig:ClearAllPoints(); F.sig:SetPoint("TOPRIGHT", -9, y)
	F.med:ClearAllPoints(); F.med:SetPoint("LEFT", F.ant, "RIGHT", 2, 0); F.med:SetPoint("RIGHT", F.sig, "LEFT", -2, 0)
	UI.Si(F.ant, pos > 1); UI.Si(F.sig, pos < total)
	local tx, fn = "Lista nueva", function() T:HojaLibre() end
	if h and h.estado == "tirando" then
		if h.pasivo then tx, fn = "Tirando...", nil else tx, fn = "Terminar", function() T:Terminar(h) end end
	elseif h and h.it and not h.pasivo then
		local p = T:Pendiente(h.it)
		if h.empate then tx, fn = "Desempatar", function() T:RepetirEmpate(h) end
		elseif p and h.it.hoja == h then
			if GetNumLootItems() > 0 then tx, fn = "Entregar", function() T:Entregar(h.it, p) end else tx, fn = "Anunciar", function() T:Anunciar(h) end end
		end
	end
	F.med:Pon(tx); F.accion = fn; UI.Si(F.med, fn ~= nil)
	y = y - 23
	F.todas:ClearAllPoints(); F.todas:SetPoint("TOPLEFT", 9, y); F.todas.Update()
	F.sueltas:ClearAllPoints(); F.sueltas:SetPoint("TOPLEFT", 9, y - 18); F.sueltas.Update()
	y = y - 40
	F.rep:ClearAllPoints(); F.rep:SetPoint("TOPLEFT", 9, y); F.rep:SetPoint("TOPRIGHT", -9, y)
	F.rep:Pon("Reparto: " .. ns.Reparto:Datos().largo); UI.Si(F.rep, ns.Mando())
	y = y - 22
	F.panel:ClearAllPoints(); F.panel:SetPoint("TOPLEFT", 9, y); F.ops:ClearAllPoints(); F.ops:SetPoint("TOPRIGHT", -9, y)
	F.ver:ClearAllPoints(); F.ver:SetPoint("LEFT", F.panel, "RIGHT", 2, 0); F.ver:SetPoint("RIGHT", F.ops, "LEFT", -2, 0)
	local hay = 0
	for _, it in ipairs(T.objetos) do if it.estado == "pendiente" then hay = hay + 1 end end
	F.ver:Pon("Botín" .. (hay > 0 and (" (" .. hay .. ")") or ""))
	F:SetHeight(-y + 30)
end

local function c_botin() return cfg().botin and not cfg().suelto end
function D:Abrir()
	local piel = cfg().piel == "taberna" and "taberna" or "clasica"
	if not hechas[piel] then hechas[piel] = Crear(piel) end
	if F and F ~= hechas[piel] then F:Hide() end
	F = hechas[piel]
	D.F = F
	F:SetScale(cfg().escala or 1)
	F:ClearAllPoints()
	local p = cfg().pos
	if p then F:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else F:SetPoint("CENTER", 320, 60) end
	F:Show()
	if c_botin() then ns.Botin:Abrir() end
	self:Pintar()
end
function D:Alternar() if F and F:IsShown() then F:Hide() else self:Abrir() end end
function D:AlEmpezar(h)
	if cfg().activa and cfg().abrirAlTirar and not (F and F:IsShown()) then self:Abrir() end
	if F then F.off = 0 end
end
-- Al abrir el cadáver repartiendo yo: la ventanita con el botín debajo
function D:ConBotin()
	cfg().botin = true
	if F and F:IsShown() then self:Pintar() else self:Abrir() end
	ns.Botin:Abrir(true)
end

-- Sitios de las ventanas flotantes: JaidenUI+ los lee y los reparte para que nada se pise.
-- Cada uno: { id, nombre, ctx = "siempre"|"banda"|"jcj"|"mundo", w, h, marco(), esc(), leer(), poner(pos) }; pos = { punto, relativo, x, y } o nil (de serie)
do
	local E = _G.WargamesEstilo or {}; _G.WargamesEstilo = E; E.sitios = E.sitios or {}
	E.sitios.RaidRollRemix = function()
		if not ns.db then return {} end
		local d = ns.db.dados
		local function ventana(id, nombre, clave, marco, w, h, x, y)
			return { id = id, nombre = nombre, ctx = "banda", w = w, h = h, marco = function() return _G[marco] end, leer = function() return ns.db[clave] end, poner = function(p)
				ns.db[clave] = p; local f = _G[marco]
				if f then f:ClearAllPoints(); if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER", x, y) end end
			end }
		end
		return {
			{ id = "dados", nombre = "Ventanita de dados", ctx = "banda", w = 300, h = 230, cabecera = 44, marco = function() return ns.Dados.F end, esc = function() return d.escala or 1 end,
				leer = function() return d.pos end, poner = function(p)
					d.pos = p; local f = ns.Dados.F
					if f then f:ClearAllPoints(); if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER", 320, 60) end end
				end },
			ventana("carta", "Tarjeta para tirar", "posCarta", "RaidRollRemixCarta", 380, 176, 0, 220),
			ventana("reloj", "Botín para intercambiar", "posReloj", "RaidRollRemixReloj", 290, 60, 380, -120),
		}
	end
end
