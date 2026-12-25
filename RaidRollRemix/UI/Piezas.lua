--[[ Raid Roll Remix 7 - UI/Piezas.lua
     Las piezas con las que se montan todas las ventanas: tapete, madera, latón y marfil.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = { Paginas = {} }
ns.UI = UI
local W = {}
UI.W = W
local format, max, min, floor = string.format, math.max, math.min, math.floor

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE
local FONT, FONT2, FONT3 = "Fonts\\FRIZQT__.TTF", "Fonts\\ARIALN.TTF", "Fonts\\MORPHEUS.TTF"
local C = {
	fondo = { 0.040, 0.075, 0.060 }, tapete = { 0.060, 0.125, 0.098 }, hondo = { 0.025, 0.050, 0.040 },
	madera = { 0.190, 0.118, 0.066 }, borde = { 0.350, 0.250, 0.130 }, laton = { 0.900, 0.700, 0.300 },
	marfil = { 0.925, 0.898, 0.824 }, tenue = { 0.580, 0.640, 0.570 }, rojo = { 0.930, 0.340, 0.300 },
	verde = { 0.470, 0.840, 0.450 }, naranja = { 1.000, 0.600, 0.220 }, azul = { 0.450, 0.700, 1.000 },
}
UI.C = C
UI.LETRA = { texto = C.marfil, tenue = C.tenue, acento = C.laton, fondo = C.hondo, panel = C.fondo }
UI.H = { tenue = "|cff94a391", rojo = "|cffed574d", verde = "|cff78d673", naranja = "|cffff9938", laton = "|cffe6b34d", azul = "|cff73b3ff" }

function UI.Tip(f, titulo, texto, ancla)
	GameTooltip:SetOwner(f, ancla or "ANCHOR_RIGHT")
	GameTooltip:AddLine(titulo or " ", C.laton[1], C.laton[2], C.laton[3])
	if texto then GameTooltip:AddLine(texto, 1, 1, 1, true) end
	GameTooltip:Show()
end
function UI.TipObjeto(f, link, ancla)
	local item = tostring(link):match("(item:[%-%d:]+)")
	if not item then return end
	GameTooltip:SetOwner(f, ancla or "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(item); GameTooltip:Show()
end
local function Fuera() GameTooltip:Hide() end

-- Todo control con .Update se apunta en su padre; UI.Actualizar(padre) los pone al día
local function Apuntar(p, c) p.ctl = p.ctl or {}; p.ctl[#p.ctl + 1] = c; return c end
function UI.Actualizar(p) for _, c in ipairs(p.ctl or {}) do if c.Update then c.Update() end if c.ctl then UI.Actualizar(c) end end end

function W.Plano(f, bg, bd, a)
	f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	bg, bd = bg or C.tapete, bd or C.borde
	f:SetBackdropColor(bg[1], bg[2], bg[3], a or 1); f:SetBackdropBorderColor(bd[1], bd[2], bd[3], 1)
end
function W.Texto(p, size, col, font, capa)
	local t = p:CreateFontString(nil, capa or "OVERLAY")
	t:SetFont(font == 2 and FONT2 or font == 3 and FONT3 or FONT, size or 12, "")
	t:SetShadowOffset(1, -1); t:SetShadowColor(0, 0, 0, 0.85)
	local c = col or C.marfil; t:SetTextColor(c[1], c[2], c[3]); t:SetJustifyH("LEFT")
	return t
end
function W.Tex(p, capa, col, a)
	local t = p:CreateTexture(nil, capa or "ARTWORK"); t:SetTexture(WHITE)
	if col then t:SetVertexColor(col[1], col[2], col[3], a or 1) end
	return t
end
function W.Icono(p, s)
	local t = p:CreateTexture(nil, "ARTWORK"); t:SetWidth(s); t:SetHeight(s); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return t
end
-- Un dado: Cara(1-6), 7 = de oro (ganador), 8 = de rubí (no vale)
function W.Dado(p, s, capa)
	local t = p:CreateTexture(nil, capa or "ARTWORK"); t:SetTexture(ns.MEDIA .. "dados"); t:SetWidth(s); t:SetHeight(s)
	t.Cara = function(self, n) self:SetTexCoord((n - 1) / 8, n / 8, 0, 1) end
	t:Cara(6)
	return t
end
-- La cara que le toca a un resultado: 1-100 repartido en las seis caras
function UI.CaraDe(roll, tope) return max(1, min(6, math.ceil((roll or 1) * 6 / max(1, tope or 100)))) end

function W.Caja(p, x, y, w, h, bg)
	local f = CreateFrame("Frame", nil, p)
	f:SetPoint("TOPLEFT", x, y); f:SetWidth(w); f:SetHeight(h)
	W.Plano(f, bg or C.hondo, C.borde)
	return f
end
function W.Rotulo(p, x, y, texto)
	local t = W.Texto(p, 11, C.laton); t:SetPoint("TOPLEFT", x, y); t:SetText(texto)
	return t
end

local TONO = { oro = { 0.46, 0.31, 0.08 }, verde = { 0.13, 0.33, 0.16 }, rojo = { 0.40, 0.11, 0.09 } }
local FILO = { oro = C.laton, verde = C.verde, rojo = C.rojo }
function W.Boton(p, texto, w, h, fn, tono, tip)
	local b = CreateFrame("Button", nil, p)
	b:SetWidth(w); b:SetHeight(h or 24)
	local filo = FILO[tono] or C.borde
	W.Plano(b, TONO[tono] or C.madera, filo)
	local brillo = W.Tex(b, "ARTWORK", { 1, 1, 1 }); brillo:SetPoint("TOPLEFT", 1, -1); brillo:SetPoint("BOTTOMRIGHT", b, "RIGHT", -1, 0)
	brillo:SetGradientAlpha("VERTICAL", 1, 1, 1, 0.02, 1, 1, 1, 0.11)
	local hl = W.Tex(b, "HIGHLIGHT", C.laton, 0.14); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
	b.t = W.Texto(b, 11); b.t:SetPoint("CENTER"); b.t:SetJustifyH("CENTER"); b.t:SetText(texto)
	b.Pon = function(self, s) self.t:SetText(s) end
	b.tip = tip
	b:SetScript("OnClick", fn)
	b:SetScript("OnMouseDown", function(self) if self:IsEnabled() == 1 then self.t:SetPoint("CENTER", 1, -1) end end)
	b:SetScript("OnMouseUp", function(self) self.t:SetPoint("CENTER", 0, 0) end)
	b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.9, 0.6, 1); if self.tip then UI.Tip(self, self.t:GetText(), self.tip, "ANCHOR_TOP") end end)
	b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(filo[1], filo[2], filo[3], 1); Fuera() end)
	b:SetScript("OnDisable", function(self) self:SetAlpha(0.45) end)
	b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
	return b
end
function UI.Si(b, v) if v then b:Enable() else b:Disable() end end
function UI.Ver(f, v) if v then f:Show() else f:Hide() end end
-- Coloca en fila, de izquierda a derecha, solo los botones que tocan
function UI.EnFila(p, x, y, lista, sep)
	for _, b in ipairs(lista) do b:ClearAllPoints(); b:SetPoint("TOPLEFT", p, "TOPLEFT", x, y); x = x + b:GetWidth() + (sep or 6); b:Show() end
end

function W.Casilla(p, x, y, texto, get, set, tip, ancho)
	local b = CreateFrame("Button", nil, p)
	b:SetPoint("TOPLEFT", x, y); b:SetHeight(18); b:SetWidth(ancho or 250)
	local caja = CreateFrame("Frame", nil, b); caja:SetWidth(14); caja:SetHeight(14); caja:SetPoint("LEFT")
	W.Plano(caja, C.hondo, C.borde)
	local m = W.Tex(caja, "ARTWORK", C.laton); m:SetPoint("TOPLEFT", 3, -3); m:SetPoint("BOTTOMRIGHT", -3, 3)
	b.t = W.Texto(b, 12, nil, 2); b.t:SetPoint("LEFT", caja, "RIGHT", 7, 0); b.t:SetPoint("RIGHT"); b.t:SetHeight(14); b.t:SetText(texto)
	b.Update = function() UI.Ver(m, get()) end
	b:SetScript("OnClick", function() set(not get()); b.Update(); ns.Refrescar() end)
	b:SetScript("OnEnter", function() caja:SetBackdropBorderColor(C.laton[1], C.laton[2], C.laton[3]); if tip then UI.Tip(b, texto, tip) end end)
	b:SetScript("OnLeave", function() caja:SetBackdropBorderColor(C.borde[1], C.borde[2], C.borde[3]); Fuera() end)
	return Apuntar(p, b)
end
-- Botón que pasa por varios valores: clic siguiente, clic derecho anterior. valores = { { valor, texto }, ... }
function W.Giro(p, x, y, w, valores, get, set, fmt, tip)
	local b = W.Boton(p, "", w, 22, nil, nil, tip)
	b:SetPoint("TOPLEFT", x, y)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.Update = function()
		local s = tostring(get())
		for _, v in ipairs(valores) do if v[1] == get() then s = v[2] end end
		b.t:SetText(format(fmt or "%s", s))
	end
	b:SetScript("OnClick", function(_, boton)
		local i = 1
		for k, v in ipairs(valores) do if v[1] == get() then i = k end end
		i = (i - 1 + (boton == "RightButton" and -1 or 1)) % #valores + 1
		set(valores[i][1]); b.Update(); ns.Refrescar()
	end)
	return Apuntar(p, b)
end
function W.Edit(p, x, y, w, h, pista)
	local e = CreateFrame("EditBox", nil, p)
	e:SetPoint("TOPLEFT", x, y); e:SetWidth(w); e:SetHeight(h or 22)
	W.Plano(e, C.hondo, C.borde)
	e:SetFont(FONT2, 12, ""); e:SetTextColor(C.marfil[1], C.marfil[2], C.marfil[3]); e:SetTextInsets(7, 7, 0, 0); e:SetAutoFocus(false)
	local ph = W.Texto(e, 11, C.tenue, 2); ph:SetPoint("LEFT", 8, 0); ph:SetText(pista or "")
	local function Ph() UI.Ver(ph, e:GetText() == "" and not e.foco) end
	e:SetScript("OnTextChanged", Ph)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusGained", function(s) s.foco = true; UI.foco = s; s:SetBackdropBorderColor(C.laton[1], C.laton[2], C.laton[3]); s:HighlightText(); Ph() end)
	e:SetScript("OnEditFocusLost", function(s) s.foco = nil; s:SetBackdropBorderColor(C.borde[1], C.borde[2], C.borde[3]); s:HighlightText(0, 0); Ph(); if s.Guardar then s:Guardar() end end)
	e:SetScript("OnEnterPressed", function(s) s:ClearFocus(); if s.Intro then s:Intro() end end)
	return e
end
-- Etiqueta con un campo a la derecha. num: { mínimo, máximo }
function W.Campo(p, x, y, w, texto, anchoCaja, get, set, num, tip)
	local f = CreateFrame("Frame", nil, p); f:SetPoint("TOPLEFT", x, y); f:SetWidth(w); f:SetHeight(22)
	local t = W.Texto(f, 12, nil, 2); t:SetPoint("LEFT"); t:SetWidth(w - anchoCaja - 6); t:SetHeight(14); t:SetText(texto)
	local e = W.Edit(f, w - anchoCaja, 0, anchoCaja, 20)
	if num then e:SetJustifyH("CENTER") end
	f.Update = function() if not e.foco then e:SetText(tostring(get() or "")) end end
	e.Guardar = function()
		local v = ns.Trim(e:GetText())
		if num then v = tonumber((v:gsub(",", "."))); if v then set(max(num[1], min(num[2], v))) end else set(v) end
		f.Update(); ns.Refrescar()
	end
	if tip then f:EnableMouse(true); f:SetScript("OnEnter", function() UI.Tip(f, texto, tip) end); f:SetScript("OnLeave", Fuera) end
	f.e = e
	return Apuntar(p, f)
end

-- Barra de desplazamiento fina
local function Barra(p, alMover)
	local s = CreateFrame("Slider", nil, p)
	s:SetWidth(8); s:SetOrientation("VERTICAL"); s:SetMinMaxValues(0, 0); s:SetValueStep(1)
	local f = W.Tex(s, "BACKGROUND", C.hondo); f:SetAllPoints()
	local g = W.Tex(s, "ARTWORK", C.borde); g:SetWidth(8); g:SetHeight(34); s:SetThumbTexture(g)
	s:SetValue(0)
	s:SetScript("OnValueChanged", function(_, v) alMover(floor(v + 0.5)) end)
	return s
end

--[[ Tabla con desplazamiento.
     cols: { t = título, w = ancho (nil = lo que sobre), f = function(d, i) -> texto, j = "RIGHT", s = tamaño }
     o: { alto, clic(fila, d, botón), tip(fila, d), icono(d) -> textura, pinta(fila, d, i), vacio, sinTitulos } ]]
function W.Tabla(p, x, y, w, h, cols, o)
	o = o or {}
	local t = W.Caja(p, x, y, w, h)
	local alto, cab = o.alto or 22, o.sinTitulos and 2 or 22
	local n = floor((h - cab - 2) / alto)
	local libre, sx = w - 14 - (o.icono and alto + 2 or 0), 6 + (o.icono and alto + 2 or 0)
	for _, c in ipairs(cols) do libre = libre - (c.w or 0) end
	for _, c in ipairs(cols) do
		c.ancho = c.w or libre; c.x = sx; sx = sx + c.ancho
		if not o.sinTitulos then
			local s = W.Texto(t, 10, C.tenue); s:SetPoint("TOPLEFT", c.x, -6); s:SetWidth(c.ancho - 6); s:SetJustifyH(c.j or "LEFT"); s:SetText(c.t or "")
		end
	end
	if not o.sinTitulos then local l = W.Tex(t, "ARTWORK", C.borde); l:SetHeight(1); l:SetPoint("TOPLEFT", 1, -21); l:SetPoint("TOPRIGHT", -1, -21) end
	t.filas, t.off, t.datos = {}, 0, {}
	for i = 1, n do
		local r = CreateFrame("Button", nil, t)
		r:SetPoint("TOPLEFT", 1, -cab - (i - 1) * alto); r:SetWidth(w - 11); r:SetHeight(alto)
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		r.bg = W.Tex(r, "BACKGROUND", { 1, 1, 1 }, 0); r.bg:SetAllPoints()
		local hl = W.Tex(r, "HIGHLIGHT", C.laton, 0.09); hl:SetAllPoints()
		if o.icono then r.ic = W.Icono(r, alto - 4); r.ic:SetPoint("LEFT", 3, 0) end
		r.c = {}
		for k, c in ipairs(cols) do
			local s = W.Texto(r, c.s or 12, nil, 2); s:SetPoint("LEFT", c.x - 1, 0); s:SetWidth(c.ancho - 6); s:SetHeight(alto > 26 and alto - 4 or 14); s:SetJustifyH(c.j or "LEFT")
			r.c[k] = s
		end
		r:SetScript("OnClick", function(self, b) if self.d and o.clic then o.clic(self, self.d, b) end end)
		r:SetScript("OnEnter", function(self) if self.d and o.tip then o.tip(self, self.d) end end)
		r:SetScript("OnLeave", Fuera)
		t.filas[i] = r
	end
	local nada = W.Texto(t, 12, C.tenue, 2); nada:SetPoint("CENTER", 0, -6); nada:SetWidth(w - 40); nada:SetJustifyH("CENTER")
	local barra = Barra(t, function(v) if v ~= t.off then t.off = v; t:Pintar() end end)
	barra:SetPoint("TOPRIGHT", -1, -cab); barra:SetPoint("BOTTOMRIGHT", -1, 1)
	t:EnableMouseWheel(true)
	t:SetScript("OnMouseWheel", function(_, d) barra:SetValue(max(0, min(max(0, #t.datos - n), t.off - d * 3))) end)
	function t:Pintar()
		for i, r in ipairs(self.filas) do
			local d = self.datos[i + self.off]
			r.d = d
			if d then
				r.bg:SetVertexColor(1, 1, 1, (i + self.off) % 2 == 0 and 0.03 or 0)
				r:SetAlpha(1)
				if r.ic then r.ic:SetTexture(o.icono(d)) end
				for k, c in ipairs(cols) do r.c[k]:SetText(c.f(d, i + self.off) or "") end
				if o.pinta then o.pinta(r, d, i + self.off) end
				r:Show()
			else r:Hide() end
		end
		nada:SetText(#self.datos == 0 and (o.vacio or "Nada todavía.") or "")
	end
	function t:Datos(l)
		self.datos = l
		local tope = max(0, #l - n)
		self.off = min(self.off, tope)
		barra:SetMinMaxValues(0, tope); barra:SetValue(self.off)
		UI.Ver(barra, tope > 0)
		self:Pintar()
	end
	return t
end
function UI.Marca(r, c, a) r.bg:SetVertexColor(c[1], c[2], c[3], a or 0.15) end

local nEd = 0
function W.Editor(p, x, y, w, h)
	nEd = nEd + 1
	local m = W.Caja(p, x, y, w, h)
	local sf = CreateFrame("ScrollFrame", "RaidRollRemixEditor" .. nEd, m, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 6, -6); sf:SetPoint("BOTTOMRIGHT", -28, 6)
	local e = CreateFrame("EditBox", nil, sf)
	e:SetMultiLine(true); e:SetAutoFocus(false); e:SetMaxLetters(0); e:SetFont(FONT2, 12, ""); e:SetTextColor(C.marfil[1], C.marfil[2], C.marfil[3])
	e:SetWidth(w - 40); e:SetHeight(h - 12)
	sf:SetScrollChild(e)
	e:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
	e:SetScript("OnUpdate", function(s, el) ScrollingEdit_OnUpdate(s, el, sf) end)
	e:SetScript("OnTextChanged", function(s) ScrollingEdit_OnTextChanged(s, sf) end)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusGained", function(s) s.foco = true; UI.foco = s end)
	e:SetScript("OnEditFocusLost", function(s) s.foco = nil end)
	m:EnableMouse(true); m:SetScript("OnMouseDown", function() e:SetFocus() end)
	m.e = e
	return m
end
-- Ventana para copiar un texto largo (exportar)
local copia
function UI.Copiar(titulo, texto)
	if not copia then
		copia = UI.Ventana("RaidRollRemixCopia", 520, 380, "")
		copia.ed = W.Editor(copia, 12, -44, 496, 324)
	end
	copia.titulo:SetText(titulo .. "  |cff94a391Ctrl+C para copiar|r")
	copia.ed.e:SetText(texto); copia:Show(); copia:Raise(); copia.ed.e:SetFocus(); copia.ed.e:HighlightText()
end

-- Mayús+clic en un objeto lo escribe en la caja donde esté el cursor
hooksecurefunc("ChatEdit_InsertLink", function(link) if link and UI.foco and UI.foco.foco and UI.foco:IsVisible() then UI.foco:Insert(link) end end)

-- Marco con cabecera de madera que se arrastra y recuerda su sitio en db[clave]
function UI.Ventana(nombre, w, h, titulo, clave, px, py)
	local f = CreateFrame("Frame", nombre, UIParent)
	f:SetWidth(w); f:SetHeight(h); f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
	W.Plano(f, C.fondo, C.laton, 0.98)
	local tap = f:CreateTexture(nil, "BORDER"); tap:SetTexture(ns.MEDIA .. "tapete", true); tap:SetPoint("TOPLEFT", 1, -34); tap:SetPoint("BOTTOMRIGHT", -1, 1)
	tap:SetTexCoord(0, w / 256, 0, h / 256)
	local cab = CreateFrame("Frame", nil, f); cab:SetPoint("TOPLEFT", 1, -1); cab:SetPoint("TOPRIGHT", -1, -1); cab:SetHeight(33)
	local mad = cab:CreateTexture(nil, "BACKGROUND"); mad:SetTexture(ns.MEDIA .. "madera", true); mad:SetAllPoints(); mad:SetTexCoord(0, w / 256, 0, 0.9)
	local l = W.Tex(cab, "ARTWORK", C.laton, 0.8); l:SetHeight(1); l:SetPoint("BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT")
	f.titulo = W.Texto(cab, 13, C.laton); f.titulo:SetPoint("LEFT", 12, 0); f.titulo:SetText(titulo or "")
	f.cab = cab
	f:EnableMouse(true); f:SetMovable(true); cab:EnableMouse(true); cab:RegisterForDrag("LeftButton")
	cab:SetScript("OnDragStart", function() f:StartMoving() end)
	cab:SetScript("OnDragStop", function() f:StopMovingOrSizing(); if clave then local a, _, b, x, y = f:GetPoint(); ns.db[clave] = { a, b, x, y } end end)
	local p = clave and ns.db[clave]
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER", px or 0, py or 0) end
	f.x = W.Boton(cab, "x", 22, 20, function() f:Hide() end, "rojo"); f.x:SetPoint("RIGHT", -6, 0)
	f:Hide()
	if nombre then tinsert(UISpecialFrames, nombre) end
	return f
end

-- ---------------------------------------------------------------- preguntas

function UI.Pide(texto, valor, fn)
	StaticPopupDialogs["RAIDROLLREMIX_PIDE"] = {
		text = texto, button1 = "Aceptar", button2 = "Cancelar", hasEditBox = 1, maxLetters = 60, timeout = 0, whileDead = true, hideOnEscape = true,
		OnShow = function(s) local e = _G[s:GetName() .. "EditBox"]; e:SetText(tostring(valor or "")); e:HighlightText(); e:SetFocus() end,
		OnAccept = function(s) fn(ns.Trim(_G[s:GetName() .. "EditBox"]:GetText())); ns.Refrescar() end,
		EditBoxOnEnterPressed = function(s) fn(ns.Trim(s:GetText())); s:GetParent():Hide(); ns.Refrescar() end,
		EditBoxOnEscapePressed = function(s) s:GetParent():Hide() end,
	}
	StaticPopup_Show("RAIDROLLREMIX_PIDE")
end
function UI.Confirma(texto, fn)
	StaticPopupDialogs["RAIDROLLREMIX_SI"] = { text = texto, button1 = "Sí", button2 = "No", timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function() fn(); ns.Refrescar() end }
	StaticPopup_Show("RAIDROLLREMIX_SI")
end

-- ---------------------------------------------------------------- menú: lista de { texto, fn, tip = , titulo = true, marca = bool }

local FILAS, ALTO = 20, 19
local menu
local function PintaMenu()
	for i, r in ipairs(menu.filas) do
		local d = menu.lista[i + menu.off]
		r.d = d
		if d then
			r.t:SetText((d.marca ~= nil and (d.marca and "|cffe6b34d>|r " or "   ") or "") .. d[1])
			local c = d.titulo and C.laton or C.marfil
			r.t:SetTextColor(c[1], c[2], c[3]); r:EnableMouse(not d.titulo); r:Show()
		else r:Hide() end
	end
	menu.mas:SetText(#menu.lista > FILAS and "rueda: más" or "")
end
function UI.Menu(ancla, lista, ancho)
	if not menu then
		menu = CreateFrame("Frame", "RaidRollRemixMenuDados", UIParent)
		menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetClampedToScreen(true); menu:EnableMouse(true); menu:EnableMouseWheel(true)
		W.Plano(menu, C.fondo, C.laton)
		tinsert(UISpecialFrames, "RaidRollRemixMenuDados")
		menu.filas = {}
		for i = 1, FILAS do
			local r = CreateFrame("Button", nil, menu)
			r:SetHeight(ALTO); r:SetPoint("TOPLEFT", 1, -3 - (i - 1) * ALTO); r:SetPoint("TOPRIGHT", -1, -3 - (i - 1) * ALTO)
			local hl = W.Tex(r, "HIGHLIGHT", C.laton, 0.2); hl:SetAllPoints()
			r.t = W.Texto(r, 12, nil, 2); r.t:SetPoint("LEFT", 10, 0); r.t:SetPoint("RIGHT", -8, 0); r.t:SetHeight(14)
			r:SetScript("OnClick", function(s) menu:Hide(); if s.d and s.d[2] then s.d[2](); ns.Refrescar() end end)
			r:SetScript("OnEnter", function(s) if s.d and s.d.tip then UI.Tip(s, s.d[1], s.d.tip) end end)
			r:SetScript("OnLeave", Fuera)
			menu.filas[i] = r
		end
		menu.mas = W.Texto(menu, 10, C.tenue, 2); menu.mas:SetPoint("BOTTOMRIGHT", -6, 3)
		menu:SetScript("OnMouseWheel", function(_, d) menu.off = max(0, min(max(0, #menu.lista - FILAS), menu.off - d * 3)); PintaMenu() end)
		-- se cierra solo al alejar el ratón
		menu:SetScript("OnUpdate", function(s, el)
			if s:IsMouseOver(12, -12, -12, 12) or (s.ancla and s.ancla:IsVisible() and s.ancla:IsMouseOver(4, -4, -4, 4)) then s.lejos = 0
			else s.lejos = (s.lejos or 0) + el; if s.lejos > 1.2 then s:Hide() end end
		end)
	elseif menu:IsShown() and menu.ancla == ancla then menu:Hide() return end
	menu.ancla, menu.lista, menu.off, menu.lejos = ancla, lista, 0, 0
	menu:SetWidth(max(ancho or 200, 140)); menu:SetHeight(min(#lista, FILAS) * ALTO + 6 + (#lista > FILAS and 12 or 0))
	menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", ancla, "BOTTOMLEFT", 0, -2)
	PintaMenu(); menu:Show(); menu:Raise()
end

-- Menú de jugadores de la banda, por clase
function UI.MenuJugadores(ancla, titulo, fn, clase)
	local l = {}
	for n, b in pairs(ns.Plantilla()) do if not clase or b.clase == clase then l[#l + 1] = { n = n, c = b.clase or "" } end end
	table.sort(l, function(a, b) if a.c ~= b.c then return a.c < b.c end return a.n < b.n end)
	local m = { { titulo, titulo = true } }
	for _, x in ipairs(l) do m[#m + 1] = { ns.Color(x.n, x.c), function() fn(x.n) end } end
	if #l == 0 then m[#m + 1] = { UI.H.tenue .. "no hay nadie de esa clase|r" } end
	if clase then m[#m + 1] = { UI.H.tenue .. "nadie|r", function() fn(nil) end } end
	UI.Menu(ancla, m, 190)
end

-- Clic derecho en un dado, en la ventanita y en el panel
function UI.MenuDado(ancla, h, e)
	local T, m = ns.Tiradas, { { e.nombre, titulo = true } }
	local gana = false
	for _, g in ipairs(h.ganadores) do if g.nombre == e.nombre then gana = true end end
	if not h.pasivo then
		m[#m + 1] = { h.fuera[e.nombre] and "Volver a contar su dado" or "No contar su dado", function() T:Apartar(h, e.nombre) end }
		if h.it and h.estado == "terminada" then
			if gana then
				m[#m + 1] = { "Lo rechaza: pasar al siguiente", function() T:Renuncia(h, e.nombre) end, tip = "Se quita del historial y gana el siguiente de la lista." }
				m[#m + 1] = { "Entregárselo del cadáver", function() T:Entregar(h.it, e.nombre) end }
				m[#m + 1] = { "Marcar entregado", function() T:Entregado(h.it, e.nombre) end }
			elseif #h.ganadores == 0 then m[#m + 1] = { "Dárselo a " .. e.nombre, function() T:DarA(h.it, e.nombre) end } end
		end
	end
	m[#m + 1] = { "Susurrarle", function() ChatFrame_SendTell(e.nombre) end }
	m[#m + 1] = { "Apuntarle un fallo...", function() ns.UI.FalloA(e.nombre) end }
	UI.Menu(ancla, m, 230)
end
function UI.TipDado(f, h, e)
	GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
	local c = RAID_CLASS_COLORS[e.clase or ""] or { r = 1, g = 1, b = 1 }
	GameTooltip:AddLine(e.nombre, c.r, c.g, c.b)
	GameTooltip:AddDoubleLine("Dado", e.roll .. " (" .. e.low .. "-" .. e.high .. ")", 0.6, 0.65, 0.6, 1, 1, 1)
	if e.desc > 0 then GameTooltip:AddDoubleLine("Fallos", "-" .. e.desc, 0.6, 0.65, 0.6, 1, 0.4, 0.35) end
	if e.racha > 0 then GameTooltip:AddDoubleLine("Racha", "+" .. e.racha, 0.6, 0.65, 0.6, 0.5, 0.9, 0.5) end
	if e.desc > 0 or e.racha > 0 then GameTooltip:AddDoubleLine("Final", e.final, 0.6, 0.65, 0.6, 1, 0.8, 0.3) end
	if e.veces > 1 then GameTooltip:AddLine("Ha tirado " .. e.veces .. " veces: cuenta la primera.", 1, 0.6, 0.2) end
	if e.yaGano then GameTooltip:AddLine("Ya ganó algo de Principal esta noche.", 1, 0.6, 0.2) end
	if e.motivo then GameTooltip:AddLine("No cuenta: " .. e.motivo, 1, 0.35, 0.3) elseif e.aviso then GameTooltip:AddLine("Ojo: " .. e.aviso, 1, 0.6, 0.2) end
	GameTooltip:AddLine(h.pasivo and "Clic derecho: opciones" or "Clic: contar o no su dado · Clic derecho: opciones", 0.5, 0.65, 0.55)
	GameTooltip:Show()
end
