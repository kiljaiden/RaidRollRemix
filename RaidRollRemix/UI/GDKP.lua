--[[ Raid Roll Remix 7 - UI/GDKP.lua · página «GDKP»: subasta, ventas, bote y reparto.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H, G = UI.W, UI.C, UI.H, ns.GDKP
local format, max = string.format, math.max
local V = {}
local ROL = { dps = "Daño", tanque = "Tanque", sanador = "Sanador" }
local SIG = { dps = "tanque", tanque = "sanador", sanador = "dps" }

local function MenuVenta(f, v)
	UI.Menu(f, { { ns.NombreDe(v.link), titulo = true }, { "Está pagado", function() v.pagado = v.oro; G:Pagado(v) end }, { "No está pagado", function() v.pagado = 0 end },
		{ "Cambiar el precio...", function() UI.Pide("Precio en oro:", v.oro, function(t) v.oro = tonumber(t) or v.oro end) end },
		{ "Cambiar el comprador...", function() UI.Pide("¿Quién lo compró?", v.ganador, function(t) if t ~= "" then v.ganador = t end end) end },
		{ H.rojo .. "Quitar la venta|r", function() local s = G:Actual(); for i, x in ipairs(s.ventas) do if x == v then table.remove(s.ventas, i) break end end end } }, 210)
end
local function MenuParte(f, e)
	local s = G:Actual()
	local pa = s.participantes[e.nombre]
	if not pa then return end
	UI.Menu(f, { { e.nombre, titulo = true }, { "Rol: " .. ROL[e.rol] .. " (cambiar)", function() pa.rol = SIG[pa.rol or "dps"] end },
		{ "Bono en % del bote...", function() UI.Pide("Bono de " .. e.nombre .. " en % del bote (0 = ninguno):", s.bonos[e.nombre] or 0, function(t) local n = tonumber(t); if n then s.bonos[e.nombre] = n > 0 and n or nil end end) end },
		{ "Su parte está pagada", function() s.pagos[e.nombre] = e.total end }, { "Su parte no está pagada", function() s.pagos[e.nombre] = nil end },
		{ H.rojo .. "Fuera del reparto|r", function() pa.dentro = false end } }, 220)
end

UI.Paginas.gdkp = { titulo = "GDKP", sub = "Subastas por oro y reparto del bote",
	crear = function(p)
		local c = function() return G:Cfg() end
		V.bote = W.Texto(p, 20, C.laton); V.bote:SetPoint("TOPLEFT", 2, -2)
		V.det = W.Texto(p, 11, C.tenue, 2); V.det:SetPoint("TOPLEFT", 2, -26); V.det:SetWidth(400)
		local n = W.Boton(p, "Bote nuevo", 100, 24, function() UI.Confirma("¿Empezar un bote nuevo? El actual queda guardado.", function() G:Nueva() end) end, "rojo"); n:SetPoint("TOPLEFT", 300, 0)
		V.v = W.Tabla(p, 0, -46, 402, 318, {
			{ t = "Venta", f = function(v) return v.link end }, { t = "Comprador", w = 96, f = function(v) local b = V.banda[v.ganador]; return b and ns.Color(v.ganador, b.clase) or v.ganador end },
			{ t = "Oro", w = 66, j = "RIGHT", f = function(v) return G.Oro(v.oro) end },
			{ t = "", w = 62, j = "RIGHT", f = function(v) local f = (v.oro or 0) - (v.pagado or 0); return f <= 0 and (H.verde .. "pagado|r") or (H.rojo .. ((v.pagado or 0) > 0 and G.Oro(f) or "debe") .. "|r") end },
		}, { vacio = "Sin ventas.\nEn el botín, clic derecho en un objeto y «Subastar».", clic = function(f, v) MenuVenta(f, v) end, tip = function(f, v) UI.TipObjeto(f, v.link) end })
		local x = 0
		for _, b in ipairs({ { "Anunciar bote", 108, function() G:AnunciarBote() end, "oro" }, { "Quién debe", 90, function() G:AnunciarDeudas() end }, { "Repartir", 90, function() G:AnunciarReparto() end, "oro" }, { "Exportar", 96, function() UI.Copiar("GDKP", G:Exportar()) end } }) do
			local bt = W.Boton(p, b[1], b[2], 24, b[3], b[4]); bt:SetPoint("TOPLEFT", x, -372); x = x + b[2] + 6
		end
		W.Rotulo(p, 2, -406, "AJUSTES DEL BOTE  |cff94a391(multas suman, gastos restan)|r")
		local m = W.Edit(p, 0, -422, 232, 22, "Motivo"); local o = W.Edit(p, 238, -422, 90, 22, "Oro (o -oro)")
		local function Aj()
			local k = tonumber((o:GetText():gsub("[^%d%-]", "")))
			if not k then ns.Print("escribe la cantidad.") return end
			table.insert(G:Actual().ajustes, { nota = ns.Trim(m:GetText()), oro = k, t = time() }); m:SetText(""); o:SetText(""); ns.Refrescar()
		end
		o.Intro = Aj
		local ba = W.Boton(p, "Añadir", 68, 22, Aj); ba:SetPoint("TOPLEFT", 334, -422)
		V.a = W.Tabla(p, 0, -450, 402, 68, { { f = function(a) return a.nota ~= "" and a.nota or "Ajuste" end }, { w = 90, j = "RIGHT", f = function(a) return (a.oro >= 0 and H.verde or H.rojo) .. G.Oro(a.oro) .. "|r" end } },
			{ sinTitulos = true, alto = 20, vacio = "", clic = function(f, a) UI.Menu(f, { { H.rojo .. "Quitar este ajuste|r", function() local s = G:Actual(); for i, z in ipairs(s.ajustes) do if z == a then table.remove(s.ajustes, i) break end end end } }) end })
		-- subasta
		local s = W.Caja(p, 414, 0, 406, 164, C.tapete)
		V.ic = W.Icono(s, 34); V.ic:SetPoint("TOPLEFT", 10, -10)
		V.sn = W.Texto(s, 13); V.sn:SetPoint("TOPLEFT", 52, -10); V.sn:SetWidth(344); V.sn:SetHeight(15)
		V.st = W.Texto(s, 12, C.laton, 2); V.st:SetPoint("TOPLEFT", 52, -28); V.st:SetWidth(344); V.st:SetHeight(14)
		V.b = CreateFrame("StatusBar", nil, s); V.b:SetPoint("TOPLEFT", 10, -50); V.b:SetWidth(386); V.b:SetHeight(12); V.b:SetStatusBarTexture(UI.WHITE); V.b:SetMinMaxValues(0, 1); V.b:SetStatusBarColor(0.72, 0.5, 0.16)
		local bg = W.Tex(V.b, "BACKGROUND", C.hondo); bg:SetAllPoints(); V.bt = W.Texto(V.b, 10, nil, 2); V.bt:SetPoint("CENTER")
		V.pj = W.Texto(s, 11, nil, 2); V.pj:SetPoint("TOPLEFT", 12, -68); V.pj:SetWidth(230); V.pj:SetHeight(40); V.pj:SetJustifyV("TOP")
		V.fin = W.Boton(s, "Adjudicar", 74, 22, function() G:Terminar() end, "oro"); V.fin:SetPoint("TOPRIGHT", -88, -70)
		V.can = W.Boton(s, "Cancelar", 74, 22, function() G:Terminar(true) end, "rojo"); V.can:SetPoint("TOPRIGHT", -10, -70)
		local function N(pa, xx, yy, t, k, tope, tip, w) W.Campo(pa, xx, yy, w or 184, t, 58, function() return c()[k] end, function(v) c()[k] = v end, { 0, tope }, tip) end
		N(s, 10, -112, "Puja mínima", "minPuja", 999999); N(s, 212, -112, "Sube de", "subida", 999999)
		N(s, 10, -136, "Segundos", "duracion", 300); N(s, 212, -136, "Alargar al final", "antiSnipe", 60, "Si pujan en los últimos segundos, se alarga hasta estos.")
		V.s = s
		-- reparto
		local r = W.Caja(p, 414, -172, 406, 84, C.tapete)
		V.r = r
		N(r, 10, -6, "% organizador", "organizadorPct", 100); N(r, 212, -6, "% tanques", "tanquesPct", 100)
		N(r, 10, -30, "% sanadores", "sanadoresPct", 100); N(r, 212, -30, "% menos por fallo", "multaPct", 100, "Cada punto de descuento de la sesión le quita este % de su parte, que se reparte entre quien no falló.")
		W.Campo(r, 10, -54, 250, "Organizador", 160, function() return c().organizador end, function(v) c().organizador = v end)
		local u = W.Boton(r, "Meter a la banda", 126, 22, function() G:Unir(true); ns.Refrescar() end); u:SetPoint("TOPRIGHT", -10, -54)
		V.p = W.Tabla(p, 414, -264, 406, 254, {
			{ t = "Jugador", f = function(e) return ns.Color(e.nombre, e.clase) .. (G:Actual().bonos[e.nombre] and (H.laton .. " +bono|r") or "") end },
			{ t = "Rol", w = 62, f = function(e) return H.tenue .. ROL[e.rol] .. "|r" end },
			{ t = "Le toca", w = 80, j = "RIGHT", f = function(e) return G.Oro(e.total) .. ((e.multa or 0) > 0 and (H.rojo .. "*|r") or "") end },
			{ t = "", w = 84, j = "RIGHT", f = function(e) return (e.total or 0) > 0 and (e.pagado >= e.total and (H.verde .. "pagado|r") or e.pagado > 0 and (H.naranja .. "faltan " .. G.Oro(e.total - e.pagado) .. "|r") or (H.tenue .. "sin pagar|r")) or "" end },
		}, { vacio = "Nadie en el reparto: «Meter a la banda».", clic = function(f, e) MenuParte(f, e) end })
	end,
	pintar = function()
		V.banda = ns.Plantilla()
		local s = G:Actual()
		local deben, nd = 0, 0
		for _, x in pairs(G:Deudas(s)) do deben = deben + x; nd = nd + 1 end
		V.bote:SetText("Bote " .. G.Oro(G:Bote(s)))
		V.v:Datos(s.ventas); V.a:Datos(s.ajustes)
		local sub = G:Subasta()
		V.ic:SetTexture(sub and sub.it.icono or "Interface\\Icons\\INV_Misc_Coin_01")
		V.sn:SetText(sub and sub.link or (H.tenue .. "Ninguna subasta en marcha|r"))
		if sub then
			V.st:SetText(sub.top and (sub.top.nombre .. " · " .. G.Oro(sub.top.oro) .. H.tenue .. "  siguiente " .. G.Oro(G:Minimo()) .. "|r") or ("Mínimo " .. G.Oro(sub.min)))
			local l = {}
			for i = 2, 4 do local x = sub.pujas[i]; if x then l[#l + 1] = x.nombre .. "  " .. G.Oro(x.oro) end end
			V.pj:SetText(table.concat(l, "\n"))
		else V.st:SetText(""); V.pj:SetText(""); V.b:SetValue(0); V.bt:SetText("") end
		UI.Ver(V.fin, sub); UI.Ver(V.can, sub)
		UI.Actualizar(V.s); UI.Actualizar(V.r)
		local l, r = G:Reparto(s)
		V.p:Datos(l)
		V.det:SetText("cobrado " .. G.Oro(G:Cobrado(s)) .. (nd > 0 and (H.rojo .. " · deben " .. G.Oro(deben) .. " (" .. nd .. ")|r") or "") .. " · " .. r.n .. " a repartir")
	end }

function ns.ActualizarSubasta(resta)
	local s = G:Subasta()
	if not s or not V.b or not V.b:IsVisible() then return end
	V.b:SetValue(max(0, resta / s.duracion)); V.bt:SetText(format("%d s", max(0, math.ceil(resta))))
end
