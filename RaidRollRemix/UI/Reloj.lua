--[[ Raid Roll Remix 7 - UI/Reloj.lua
     El reloj de comercio (ventana flotante con lo que aún se puede intercambiar), la página Comercio y el botón del minimapa.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local R = {}
ns.Reloj = R
local format, max, min = string.format, math.max, math.min

local function Tono(s) if s <= 600 then return 0.75, 0.16, 0.12 elseif s <= 1800 then return 0.80, 0.55, 0.12 end return 0.16, 0.50, 0.24 end
local AYUDA = "Clic: decirlo en la banda. Clic derecho: meterlo en el comercio abierto. Mayús+clic: enlazar."
local function Clic(e, boton)
	if not e or HandleModifiedItemClick(e.link) then return end
	if boton == "RightButton" then ns.Comercio:Poner(e) else ns.Comercio:Decir(e) end
end

-- ---------------------------------------------------------------- ventana flotante

local F
local MAX = 10
local function Crear()
	F = UI.Ventana("RaidRollRemixReloj", 290, 60, "Para intercambiar", "posReloj", 380, -120)
	F:SetFrameStrata("MEDIUM")
	for i = #UISpecialFrames, 1, -1 do if UISpecialFrames[i] == "RaidRollRemixReloj" then table.remove(UISpecialFrames, i) end end      -- Escape no la cierra
	F.x:SetScript("OnClick", function() ns.db.comercio.ventana = false; F:Hide(); ns.Print("reloj de comercio oculto. /rrt lo vuelve a enseñar.") end)
	F.f = {}
	for i = 1, MAX do
		local b = CreateFrame("Button", nil, F); b:SetPoint("TOPLEFT", 6, -38 - (i - 1) * 22); b:SetWidth(278); b:SetHeight(20)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b.s = CreateFrame("StatusBar", nil, b); b.s:SetAllPoints(); b.s:SetStatusBarTexture(UI.WHITE); b.s:SetMinMaxValues(0, 7200)
		local bg = W.Tex(b.s, "BACKGROUND", C.hondo); bg:SetAllPoints()
		b.ic = b.s:CreateTexture(nil, "OVERLAY"); b.ic:SetWidth(18); b.ic:SetHeight(18); b.ic:SetPoint("LEFT", 1, 0); b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.q = W.Texto(b.s, 11, nil, 2); b.q:SetPoint("RIGHT", -5, 0); b.q:SetJustifyH("RIGHT")
		b.t = W.Texto(b.s, 11, nil, 2); b.t:SetPoint("LEFT", 23, 0); b.t:SetPoint("RIGHT", b.q, "LEFT", -4, 0); b.t:SetHeight(13)
		b:SetScript("OnClick", function(s, boton) Clic(s.e, boton) end)
		b:SetScript("OnEnter", function(s) if s.e then UI.TipObjeto(s, s.e.link, "ANCHOR_LEFT"); GameTooltip:AddLine(AYUDA, 0.5, 0.65, 0.55, true); GameTooltip:Show() end end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		F.f[i] = b
	end
	local ac = 1
	F:SetScript("OnUpdate", function(_, el)
		ac = ac + el
		if ac < 0.5 then return end
		ac = 0
		for _, b in ipairs(F.f) do
			if b.e then
				local s = max(0, b.e.fin - GetTime())
				b.s:SetValue(s); b.s:SetStatusBarColor(Tono(s)); b.q:SetText(ns.Tiempo(s))
			end
		end
	end)
end
function R:Cambio()
	local l = ns.Comercio.lista
	if (#l == 0 or not ns.db.comercio.ventana) and not (F and F.fijo) then if F then F:Hide() end return end
	if not F then Crear() end
	for i, b in ipairs(F.f) do
		local e = l[i]
		b.e = e
		if e then b.ic:SetTexture(e.icono); b.t:SetText(e.link .. (e.para and (" " .. H.laton .. "> " .. e.para .. "|r") or "")); b:Show() else b:Hide() end
	end
	F.titulo:SetText("Para intercambiar" .. (#l > MAX and (" (" .. #l .. ")") or "") .. (#l == 0 and (H.tenue .. " · nada|r") or ""))
	F:SetHeight(42 + min(MAX, #l) * 22)
	F:Show()
end
function R:Alternar()
	if F and F:IsShown() then F.fijo = nil; ns.db.comercio.ventana = false; F:Hide() return end
	if not F then Crear() end
	ns.db.comercio.ventana, F.fijo = true, true
	ns.Comercio:Leer()
end
function R:Trato(con, n) if n > 0 and not ns.db.comercio.autoPoner then ns.Print(con .. " tiene " .. n .. " objeto(s) por recoger: clic derecho en el reloj de comercio (/rrt).") end end

-- Resplandor rojo en los bordes, sin tapar ni bloquear nada
local G
function R:Destello()
	if not G then
		G = CreateFrame("Frame", nil, UIParent); G:SetAllPoints(); G:SetFrameStrata("FULLSCREEN"); G:EnableMouse(false)
		for _, x in ipairs({ { "TOPLEFT", "TOPRIGHT", "VERTICAL", 0, 0.6 }, { "BOTTOMLEFT", "BOTTOMRIGHT", "VERTICAL", 0.6, 0 }, { "TOPLEFT", "BOTTOMLEFT", "HORIZONTAL", 0.6, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", "HORIZONTAL", 0, 0.6 } }) do
			local t = W.Tex(G, "ARTWORK"); t:SetPoint(x[1]); t:SetPoint(x[2])
			if x[3] == "VERTICAL" then t:SetHeight(110) else t:SetWidth(110) end
			t:SetGradientAlpha(x[3], 1, 0.1, 0, x[4], 1, 0.1, 0, x[5])
		end
		G:SetScript("OnUpdate", function(s, el) s.t = s.t + el; s:SetAlpha(0.5 + 0.5 * math.sin(s.t * 7)); if s.t > 4 then s:Hide() end end)
	end
	G.t = 0; G:Show()
end

-- ---------------------------------------------------------------- página Comercio

local T
UI.Paginas.comercio = { titulo = "Comercio", sub = "Lo que tienes y aún se puede intercambiar, y de quién es",
	crear = function(p)
		T = W.Tabla(p, 0, 0, 540, 520, {
			{ t = "Objeto", f = function(e) return e.link end },
			{ t = "Es de", w = 130, f = function(e) return e.para and (H.laton .. e.para .. "|r") or (H.tenue .. "nadie aún|r") end },
			{ t = "Queda", w = 90, j = "RIGHT", f = function(e) return ns.Tiempo(e.fin - GetTime()) end },
		}, { alto = 26, icono = function(e) return e.icono end, clic = function(_, e, b) Clic(e, b) end,
			tip = function(r, e) UI.TipObjeto(r, e.link); GameTooltip:AddLine(AYUDA, 0.5, 0.65, 0.55, true); GameTooltip:Show() end,
			vacio = "No llevas nada que se pueda intercambiar.\nAl recoger un objeto de banda aparece aquí con sus 2 horas.",
			pinta = function(r, e) UI.Marca(r, { Tono(e.fin - GetTime()) }, 0.30) end })
		local d = W.Caja(p, 552, 0, 268, 520, C.tapete)
		local c = function() return ns.db.comercio end
		local y = -12
		local function Ti(t) W.Rotulo(d, 12, y, t); y = y - 20 end
		local function Ch(t, k, tip) W.Casilla(d, 12, y, t, function() return c()[k] end, function(v) c()[k] = v; R:Cambio() end, tip, 244); y = y - 22 end
		Ti("RELOJ")
		Ch("Ventana flotante cuando haya algo", "ventana", "También con /rrt.")
		y = y - 8; Ti("AVISAR CUANDO QUEDEN")
		Ch("60 minutos", "m60"); Ch("30 minutos", "m30"); Ch("15 minutos", "m15"); Ch("10 minutos", "m10")
		y = y - 8; Ti("CÓMO")
		Ch("A mí, con sonido", "avisarYo"); Ch("Con resplandor rojo en la pantalla", "destello"); Ch("También en el chat de la banda", "avisarBanda")
		y = y - 8; Ti("AL COMERCIAR")
		Ch("Ventana de comercio de Raid Roll", "marco", "Cambia la ventana de comercio del juego por la de Raid Roll, con el botín que le debes a esa persona y el botón «Poner botín».")
		Ch("Poner solo lo que ganó esa persona", "autoPoner", "Al abrir comercio con quien ganó algo, el objeto se coloca. Aceptar lo haces tú.")
		Ch("Decir en la banda lo entregado y recibido", "anunciar")
		local b = W.Boton(d, "Avisar a todos los que tienen algo", 244, 26, function()
			local n = 0
			for _, e in ipairs(ns.Comercio.lista) do if e.para then ns.Comercio:Decir(e); n = n + 1 end end
			if n == 0 then ns.Print("no hay nada pendiente de entregar.") end
		end, "oro")
		b:SetPoint("BOTTOMLEFT", 12, 12)
	end,
	pintar = function(p) T:Datos(ns.Comercio.lista) end }

-- ---------------------------------------------------------------- minimapa

local M = {}
ns.Minimapa = M
local function Colocar()
	local a = math.rad(ns.db.minimapa.angulo or 200)
	M.b:ClearAllPoints(); M.b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end
function M:Crear()
	if self.b then return end
	local b = CreateFrame("Button", "RaidRollRemixMinimapa", Minimap)
	self.b = b
	b:SetWidth(33); b:SetHeight(33); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
	local t = b:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.MEDIA .. "emblema"); t:SetAllPoints()
	local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetTexture(ns.MEDIA .. "emblema"); hl:SetAllPoints(); hl:SetBlendMode("ADD"); hl:SetAlpha(0.35)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
	b:SetScript("OnClick", function(_, boton) if boton == "RightButton" then ns.Alternar() else ns.Dados:Alternar() end end)
	b:SetScript("OnDragStart", function(s) s:SetScript("OnUpdate", function()
		local mx, my = Minimap:GetCenter()
		local x, y = GetCursorPosition()
		local e = Minimap:GetEffectiveScale()
		ns.db.minimapa.angulo = math.deg(math.atan2(y / e - my, x / e - mx)); Colocar()
	end) end)
	b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(s)
		UI.Tip(s, "Raid Roll Remix", "Clic: ventanita de dados y botín", "ANCHOR_LEFT")
		GameTooltip:AddLine("Clic derecho: panel grande", 1, 1, 1); GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	self:Actualizar()
end
function M:Actualizar() if self.b then Colocar(); UI.Ver(self.b, not ns.db.minimapa.oculto) end end
