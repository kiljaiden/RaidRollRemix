--[[ Raid Roll Remix 7 - UI/Fallos.lua · páginas «Fallos» y «Reglas», y el editor de una regla.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H, FX = UI.W, UI.C, UI.H, ns.Fallos
local format, max = string.format, math.max
local V = {}
local ESTADO = { ok = { "Cuenta", C.verde, H.verde }, pending = { "Por revisar", C.naranja, H.naranja }, void = { "Anulado", C.tenue, H.tenue }, paid = { "Cobrado", C.azul, H.azul } }
local ZONAS = { { "GEN", "General" }, { "ICC", "Ciudadela de la Corona de Hielo" }, { "SR", "Sagrario Rubí" }, { "TOC", "Prueba del Cruzado" } }

local function Puedo()
	if ns.EnGrupo() and not FX:CanEdit() then ns.Print("solo el líder, los ayudantes o quien reparte pueden cambiar los fallos.") return false end
	return true
end
local function Sesion()
	local s = V.sid and FX:FindSession(V.sid)
	if not s then V.sid = nil; s = FX:Current() end
	return s
end

-- Dos menús seguidos: jefe y regla
local function ElegirRegla(ancla, fn)
	local her = select(2, FX.InstanceKind())
	local function Reglas(e)
		local m = { { "« Jefes", function() ElegirRegla(ancla, fn) end }, { e.name, titulo = true } }
		for _, r in ipairs(FX.RULES) do if r.enc == e.key then m[#m + 1] = { r.name .. "  " .. H.rojo .. "-" .. FX:RulePts(r.key, her) .. "|r", function() fn(r.key) end, tip = r.desc } end end
		UI.Menu(ancla, m, 390)
	end
	local m = {}
	local cur = FX:InEncounter() or (FX.lastEncounter and FX.ENC[FX.lastEncounter.key])
	if cur then m[1] = { "Último jefe", titulo = true }; m[2] = { cur.name, function() Reglas(cur) end } end
	for _, z in ipairs(ZONAS) do
		m[#m + 1] = { z[2], titulo = true }
		for _, e in ipairs(FX.ENCOUNTERS) do if e.raid == z[1] then m[#m + 1] = { e.name, function() Reglas(e) end } end end
	end
	UI.Menu(ancla, m, 280)
end
function UI.FalloA(nombre) V.quien = nombre; ns.Abrir("fallos") end

local function MenuFallo(f, e)
	local s, m = Sesion(), { { e.player, titulo = true } }
	local function Pon(t, st) m[#m + 1] = { t, function() if Puedo() then FX:SetState(s, e, st) end end } end
	if e.state ~= "ok" then Pon(H.verde .. "Que cuente|r", "ok") end
	if e.state ~= "void" then Pon("Anular", "void") end
	if e.state ~= "paid" then Pon("Dar por cobrado", "paid") end
	m[#m + 1] = { "Cambiar los puntos (" .. (e.pts or 0) .. ")...", function() if Puedo() then UI.Pide("Puntos de este fallo de " .. e.player .. ":", e.pts or 0, function(t) FX:SetPts(s, e, tonumber(t)) end) end end }
	Pon(H.rojo .. "Borrar|r", "x")
	UI.Menu(f, m, 220)
end
local function MenuJugador(f, t)
	local forz = FX:TankOverride(t.name)
	UI.Menu(f, { { t.name, titulo = true }, { "Apuntarle un fallo", function() V.quien = t.name end }, { "Susurrarle sus fallos", function() FX:WhisperList(t.name, Sesion()) end },
		{ "Tanque: " .. (forz == true and "sí (a mano)" or forz == false and "no (a mano)" or FX:IsTank(t.name) and "sí (detectado)" or "no (detectado)"), function() FX:CycleTank(t.name) end, tip = "Los tanques tienen otras reglas al pullear y con los espíritus de Lady." } }, 230)
end
local function Pendientes(st)
	if not Puedo() then return end
	local s, l = Sesion(), {}
	for _, e in ipairs(s.list) do if e.state == "pending" then l[#l + 1] = e end end
	for _, e in ipairs(l) do FX:SetState(s, e, st) end
end

UI.Paginas.fallos = { titulo = "Fallos", sub = "Lo que falla cada uno en los jefes y lo que descuenta de sus dados",
	crear = function(p)
		V.q = W.Boton(p, "", 150, 26, function(s) UI.MenuJugadores(s, "Jugador", function(n) V.quien = n end) end); V.q:SetPoint("TOPLEFT")
		V.r = W.Boton(p, "", 330, 26, function(s) ElegirRegla(s, function(k) V.regla = k; ns.Refrescar() end) end); V.r:SetPoint("TOPLEFT", 156, 0)
		V.nota = W.Edit(p, 492, 0, 206, 26, "Nota (opcional)")
		local function Mas()
			if not V.quien or not V.regla then ns.Print("elige jugador y fallo.") return end
			if not Puedo() then return end
			V.sid = nil
			local n = ns.Trim(V.nota:GetText())
			FX:Add(V.quien, V.regla, { src = "manual", note = n ~= "" and n or nil }); V.nota:SetText("")
		end
		V.nota.Intro = Mas
		local a = W.Boton(p, "Añadir fallo", 116, 26, Mas, "oro"); a:SetPoint("TOPLEFT", 704, 0)
		V.tot = W.Tabla(p, 0, -36, 230, 448, {
			{ t = "Jugador", f = function(t) return ns.Color(t.name, t.class) end },
			{ t = "Fallos", w = 58, j = "RIGHT", f = function(t) return t.n .. (t.pending > 0 and (H.naranja .. " +" .. t.pending .. "|r") or "") end },
			{ t = "Resta", w = 48, j = "RIGHT", f = function(t) return t.pts > 0 and (H.rojo .. "-" .. t.pts .. "|r") or (H.tenue .. "0|r") end },
		}, { vacio = "Nadie ha fallado.\nQue dure.", clic = function(f, t, b) if b == "RightButton" then MenuJugador(f, t) else V.filtro = V.filtro ~= t.name and t.name or nil; ns.Refrescar() end end,
			tip = function(f, t) UI.Tip(f, t.name, "Clic: ver solo los suyos. Clic derecho: más opciones." .. (t.paid > 0 and ("\nYa cobrado: -" .. t.paid) or "")) end,
			pinta = function(r, t) if t.name == V.filtro then UI.Marca(r, C.laton, 0.2) end end })
		V.t = W.Tabla(p, 240, -36, 580, 448, {
			{ t = "Hora", w = 44, f = function(e) return H.tenue .. date("%H:%M", e.t or 0) .. "|r" end },
			{ t = "Jugador", w = 104, f = function(e) return ns.Color(e.player, e.class) end },
			{ t = "Fallo", f = function(e) local r = FX.RULE[e.rule]; return (r and r.name or e.rule) .. (e.note and (H.tenue .. "  " .. e.note .. "|r") or "") end },
			{ t = "Jefe", w = 96, f = function(e) return H.tenue .. (FX.ENC[e.enc] and FX.ENC[e.enc].name or "-") .. "|r" end },
			{ t = "Resta", w = 40, j = "RIGHT", f = function(e) return "-" .. (e.pts or 0) end },
			{ t = "Estado", w = 72, f = function(e)
				local s = ESTADO[e.state] or ESTADO.ok
				if e.state == "ok" then return e.cumple == "si" and (H.verde .. "Cumplido|r") or e.cumple == "no" and (H.rojo .. "Sin cumplir|r") or (H.naranja .. "Por cumplir|r") end
				return s[3] .. s[1] .. "|r"
			end },
		}, { vacio = "Sin fallos en esta sesión.\nLos de ICC, SR y la Prueba se detectan solos; el resto se añade arriba.",
			clic = function(f, e, b) if b == "RightButton" then MenuFallo(f, e) elseif e.state == "pending" and Puedo() then FX:SetState(Sesion(), e, "ok") end end,
			tip = function(f, e)
				local r = FX.RULE[e.rule]
				UI.Tip(f, r and r.name or e.rule, r and r.desc)
				if e.note then GameTooltip:AddLine("Nota: " .. e.note, 0.9, 0.9, 0.8, true) end
				if e.state == "ok" or e.state == "paid" then
					GameTooltip:AddLine((e.cumple == "si" and "Cumplido: " or e.cumple == "no" and "Sin cumplir: " or "Por cumplir: se le restará en su próxima tirada") .. (e.cumple and (e.cnota or "") or ""), e.cumple == "no" and 1 or 0.6, e.cumple == "no" and 0.4 or 0.85, 0.4, true)
				end
				GameTooltip:AddLine((e.src == "auto" and "Detectado solo" or "Apuntado a mano") .. (e.by and (" · " .. e.by) or ""), 0.6, 0.65, 0.6)
				GameTooltip:AddLine((e.state == "pending" and "Clic: que cuente. " or "") .. "Clic derecho: cambiarlo", 0.5, 0.65, 0.55); GameTooltip:Show()
			end,
			pinta = function(r, e) r:SetAlpha(e.state == "void" and 0.5 or 1); if e.state == "pending" then UI.Marca(r, C.naranja, 0.12) end end })
		V.ses = W.Boton(p, "", 230, 26, function(s)
			local m = { { "Sesiones", titulo = true } }
			for _, x in ipairs(FX:DB().sessions) do m[#m + 1] = { (x.title or "?") .. H.tenue .. "  " .. date("%d/%m %H:%M", x.start or 0) .. " · " .. #x.list .. "|r", function() V.sid = x.id ~= FX:DB().cur and x.id or nil end, marca = x == Sesion() } end
			UI.Menu(s, m, 300)
		end); V.ses:SetPoint("TOPLEFT", 0, -492)
		local n = W.Boton(p, "Sesión nueva", 104, 26, function() if Puedo() then UI.Confirma("¿Empezar una sesión de fallos nueva? Los descuentos vuelven a cero.", function() V.sid = nil; FX:NewSession() end) end end); n:SetPoint("TOPLEFT", 240, -492)
		local an = W.Boton(p, "Anunciar descuentos", 144, 26, function() FX:AnnounceTotals(Sesion()) end); an:SetPoint("TOPLEFT", 350, -492)
		local cu = W.Boton(p, "Cumplimiento", 104, 24, function() ns.Abrir("cumplimiento") end, "oro", "Quién cumple y quién no, jefe por jefe."); cu:SetPoint("TOPRIGHT", p, "TOPLEFT", 820, 46)
		V.si = W.Boton(p, "Aprobar por revisar", 136, 26, function() Pendientes("ok") end, "verde"); V.si:SetPoint("TOPLEFT", 500, -492)
		V.no = W.Boton(p, "Anular por revisar", 130, 26, function() Pendientes("void") end, "rojo"); V.no:SetPoint("TOPLEFT", 642, -492)
	end,
	pintar = function()
		local s = Sesion()
		V.q:Pon(V.quien and ns.Color(V.quien, FX:ClassOf(V.quien)) or "Jugador...")
		local r = V.regla and FX.RULE[V.regla]
		V.r:Pon(r and (r.name .. " " .. H.rojo .. "-" .. FX:RulePts(r.key, select(2, FX.InstanceKind())) .. "|r") or "Elige el fallo...")
		V.tot:Datos(FX:Totals(s))
		local l = {}
		for i = #s.list, 1, -1 do if not V.filtro or s.list[i].player == V.filtro then l[#l + 1] = s.list[i] end end
		V.t:Datos(l)
		V.ses:Pon((s.title or "?") .. H.tenue .. " " .. date("%d/%m", s.start or 0) .. (V.sid and " · antigua" or "") .. "|r")
		local n = FX:PendingCount(s)
		UI.Si(V.si, n > 0); UI.Si(V.no, n > 0)
		local c = FX:Cfg()
		UI.Pie(not c.enabled and (H.rojo .. "Detección apagada (Ajustes)|r") or not FX:CanDetect() and ("Los fallos los apunta " .. (FX:SyncSource() or "el líder") .. " y te llegan solos") or (H.verde .. "Detección automática en marcha|r"))
	end }

-- ================================================================= reglas

local TIPO = { death = "Muerte por hechizo", hit = "Golpes recibidos", count = "Golpes contados", aura = "Aura recibida", multi = "Alcanza a varios", adds = "Adds sueltos",
	noadds = "No pegar a los adds", pull = "Pull", parar = "Orden de parar", afk = "Marca AFK", custom = "Propia del jefe", reparto = "Al repartir" }
local G = { zona = "ALL" }
UI.Paginas.reglas = { titulo = "Reglas", sub = "Qué cuenta como fallo y cuánto resta",
	crear = function(p)
		W.Giro(p, 0, 0, 250, { { "ALL", "Todas las bandas" }, { "GEN", "General" }, { "ICC", "Ciudadela" }, { "SR", "Sagrario Rubí" }, { "TOC", "Prueba del Cruzado" } }, function() return G.zona end, function(v) G.zona = v end)
		G.b = W.Edit(p, 260, 0, 220, 22, "Buscar...")
		G.b:HookScript("OnTextChanged", function() ns.Refrescar() end)
		local r = W.Boton(p, "Valores de siempre", 150, 22, function() UI.Confirma("¿Volver a poner todas las reglas como venían?", function() FX:ResetRules() end) end, "rojo"); r:SetPoint("TOPRIGHT", p, "TOPLEFT", 820, 0)
		G.t = W.Tabla(p, 0, -32, 820, 488, {
			{ t = "", w = 26, f = function(x) return x.r and (FX:RuleOn(x.r.key) and (H.verde .. "sí|r") or (H.rojo .. "no|r")) or "" end },
			{ t = "Regla", f = function(x) return x.e and (H.laton .. x.e.name .. "|r") or x.r.name .. (x.r.doubt and (H.naranja .. "  se revisa|r") or "") end },
			{ t = "Cómo se detecta", w = 140, f = function(x) return x.r and (H.tenue .. (TIPO[x.r.auto or ""] or "automática") .. "|r") or "" end },
			{ t = "Heroico", w = 60, j = "RIGHT", f = function(x) return x.r and (H.rojo .. "-" .. FX:RulePts(x.r.key, true) .. "|r") or "" end },
			{ t = "Normal", w = 60, j = "RIGHT", f = function(x) return x.r and (H.rojo .. "-" .. FX:RulePts(x.r.key, false) .. "|r") or "" end },
		}, { clic = function(_, x, b) if not x.r then return end if b == "RightButton" then FX:SetRuleOn(x.r.key, not FX:RuleOn(x.r.key)); ns.Refrescar() else ns.EditarRegla(x.r.key) end end,
			tip = function(f, x) if x.r then UI.Tip(f, x.r.name, x.r.desc); GameTooltip:AddLine("Clic: ajustarla. Clic derecho: encender o apagar.", 0.5, 0.65, 0.55); GameTooltip:Show() end end,
			pinta = function(r2, x) if x.e then UI.Marca(r2, C.laton, 0.10) else r2:SetAlpha(FX:RuleOn(x.r.key) and 1 or 0.5) end end, vacio = "Ninguna regla con ese texto." })
	end,
	pintar = function()
		local l, q = {}, G.b:GetText():lower()
		for _, z in ipairs(ZONAS) do
			if G.zona == "ALL" or G.zona == z[1] then
				for _, e in ipairs(FX.ENCOUNTERS) do if e.raid == z[1] then
					local sub = {}
					for _, r in ipairs(FX.RULES) do if r.enc == e.key and (q == "" or r.name:lower():find(q, 1, true) or e.name:lower():find(q, 1, true)) then sub[#sub + 1] = { r = r } end end
					if #sub > 0 then l[#l + 1] = { e = e }; for _, x in ipairs(sub) do l[#l + 1] = x end end
				end end
			end
		end
		G.t:Datos(l)
	end }

-- ================================================================= editor de una regla

local E
local function Lista(t) local o = {}; for _, v in ipairs(type(t) == "table" and t or {}) do o[#o + 1] = tostring(v) end return table.concat(o, ", ") end
function ns.EditarRegla(key)
	local r = FX.RULE[key]
	if not r then return end
	if not E then
		E = UI.Ventana("RaidRollRemixRegla", 520, 400, "", "posRegla")
		E:SetFrameStrata("DIALOG")
		E.d = W.Texto(E, 11, C.tenue, 2); E.d:SetPoint("TOPLEFT", 14, -44); E.d:SetWidth(492); E.d:SetJustifyV("TOP")
		E.on = W.Casilla(E, 0, 0, "Regla encendida", function() return E.key and FX:RuleOn(E.key) end, function(v) FX:SetRuleOn(E.key, v) end)
		E.h = W.Campo(E, 0, 0, 492, "Puntos en heroico", 80, function() return E.key and FX:RulePts(E.key, true) end, function(v) FX:SetRulePts(E.key, v, false) end, { 0, 999 })
		E.n = W.Campo(E, 0, 0, 492, "Puntos en normal", 80, function() return E.key and FX:RulePts(E.key, false) end, function(v) FX:SetRulePts(E.key, v, true) end, { 0, 999 })
		E.c = {}
		for _, x in ipairs(FX.PARAMS) do
			local k, texto, tipo = x[1], x[2], x[3]
			local f
			if tipo == "culpa" then
				f = CreateFrame("Frame", nil, E); f:SetWidth(492); f:SetHeight(22)
				local t = W.Texto(f, 12, nil, 2); t:SetPoint("LEFT"); t:SetText(texto)
				W.Giro(f, 212, 0, 280, FX.BLAME, function() return E.key and FX:Param(FX.RULE[E.key], "blame") end, function(v) FX:SetParam(E.key, "blame", v) end)
				f.Update = function() UI.Actualizar(f) end
			else
				f = W.Campo(E, 0, 0, 492, texto, 280, function() local v = E.key and FX:Param(FX.RULE[E.key], k); return tipo == "lista" and Lista(v) or v end, function(v)
					if not E.key then return end
					if tipo == "lista" then local o = {}; for n in v:gmatch("%d+") do o[#o + 1] = tonumber(n) end; FX:SetParam(E.key, k, o)
					elseif tipo == "num" then v = tonumber((v:gsub(",", "."))); if v then FX:SetParam(E.key, k, v) end
					else FX:SetParam(E.key, k, v) end
				end)
			end
			f.k = k; E.c[#E.c + 1] = f
		end
		local b = W.Boton(E, "Como venía", 120, 24, function() if UI.foco and UI.foco.foco then UI.foco:ClearFocus() end; FX:ResetRule(E.key); ns.EditarRegla(E.key); ns.Refrescar() end, "rojo"); b:SetPoint("BOTTOMLEFT", 14, 12)
		local o = W.Boton(E, "Listo", 100, 24, function() E:Hide(); ns.Refrescar() end, "oro"); o:SetPoint("BOTTOMRIGHT", -14, 12)
	end
	if UI.foco and UI.foco.foco then UI.foco:ClearFocus() end      -- guarda lo que se estuviera escribiendo en la regla anterior
	E.key = key
	E.titulo:SetText(r.name); E.d:SetText((r.desc or "") .. "\n" .. H.laton .. "Detección: " .. (TIPO[r.auto or ""] or "automática") .. (r.doubt and " · entra por revisar" or "") .. "|r")
	local y = -52 - E.d:GetStringHeight()
	for _, c in ipairs({ E.on, E.h, E.n }) do c:ClearAllPoints(); c:SetPoint("TOPLEFT", 14, y); c.Update(); y = y - 25 end
	for _, f in ipairs(E.c) do
		if r[f.k] ~= nil or (f.k == "blame" and r.auto == "multi") then f:ClearAllPoints(); f:SetPoint("TOPLEFT", 14, y); f.Update(); f:Show(); y = y - 26 else f:Hide() end
	end
	E:SetHeight(-y + 50); E:Show(); E:Raise()
end
