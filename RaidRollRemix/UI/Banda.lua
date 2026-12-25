--[[ Raid Roll Remix 7 - UI/Banda.lua · página «Banda»: quién hay, qué se ha llevado y quién pone cada bufo.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local V = {}
local orden = "grupo"
UI.Paginas.banda = { titulo = "Banda", sub = "Lo que se ha llevado cada uno esta noche, su racha y los bufos",
	crear = function(p)
		W.Giro(p, 0, 0, 220, { { "grupo", "grupo" }, { "clase", "clase" }, { "ganados", "quien menos se ha llevado" }, { "resta", "descuento por fallos" } }, function() return orden end, function(v) orden = v end, "Ordenar por: %s")
		V.t = W.Tabla(p, 0, -30, 520, 488, {
			{ t = "Gr.", w = 28, f = function(x) return H.tenue .. (x.grupo or "") .. "|r" end },
			{ t = "Jugador", f = function(x) return ns.Color(x.n, x.clase) .. (x.linea and "" or (H.tenue .. " (desconectado)|r")) end },
			{ t = "Objetos", w = 58, j = "RIGHT", f = function(x) return x.gana > 0 and (H.laton .. x.gana .. "|r") or (H.tenue .. "0|r") end },
			{ t = "Fallos", w = 50, j = "RIGHT", f = function(x) return x.resta > 0 and (H.rojo .. "-" .. x.resta .. "|r") or "" end },
			{ t = "Racha", w = 50, j = "RIGHT", f = function(x) return x.racha > 0 and (H.verde .. "+" .. x.racha .. "|r") or "" end },
			{ t = "Reservas", w = 60, j = "RIGHT", f = function(x) return x.res > 0 and (H.azul .. x.res .. "|r") or "" end },
			{ t = "Addon", w = 62, j = "RIGHT", f = function(x) return x.add and (H.verde .. x.add .. "|r") or (H.tenue .. "no|r") end },
		}, { clic = function(f, x)
				local s = ns.db.suerte
				local m = { { x.n, titulo = true }, { "Apuntarle un fallo...", function() UI.FalloA(x.n) end }, { "Susurrarle", function() ChatFrame_SendTell(x.n) end }, { "Ver lo que ha ganado", function() UI.VerGanados(x.n) end } }
				if s.activa then m[#m + 1] = { "Poner su racha...", function() UI.Pide("Racha de " .. x.n .. ":", s.puntos[x.n] or 0, function(t) local k = tonumber(t); if k then s.puntos[x.n] = k > 0 and math.min(s.tope, k) or nil end end) end } end
				UI.Menu(f, m, 200)
			end })
		local d = W.Caja(p, 532, 0, 288, 292, C.tapete)
		W.Rotulo(d, 12, -10, "QUIÉN PONE CADA BUFO")
		V.b = {}
		for i, b in ipairs(ns.Bufos.LISTA) do
			local y = -28 - (i - 1) * 34
			local t = W.Texto(d, 11, nil, 2); t:SetPoint("TOPLEFT", 12, y); t:SetWidth(140); t:SetHeight(26)
			local a = W.Boton(d, "", 124, 22, function(s) UI.MenuJugadores(s, b.nombre, function(n) ns.Bufos:Asignar(b.clave, n) end, b.clase) end, nil, "Con alguien asignado, si falta al empezar un jefe solo él se lleva el fallo.")
			a:SetPoint("TOPRIGHT", -10, y)
			V.b[i] = { t = t, a = a, b = b }
		end
		local x = W.Boton(d, "Comprobar", 84, 24, function() ns.Bufos:Comprobar(); ns.Refrescar() end, "oro"); x:SetPoint("BOTTOMLEFT", 10, 10)
		local y = W.Boton(d, "Decir quién falta", 104, 24, function() ns.Bufos:Decir(); ns.Refrescar() end); y:SetPoint("BOTTOMLEFT", 98, 10)
		local z = W.Boton(d, "Reparto", 72, 24, function() ns.Bufos:DecirReparto() end, nil, "Escribe en la banda quién pone qué."); z:SetPoint("BOTTOMRIGHT", -10, 10)
		W.Rotulo(p, 534, -302, "SALÓN DE LOS DADOS")
		V.s = W.Tabla(p, 532, -318, 288, 172, {
			{ t = "Jugador", f = function(s) return ns.Color(s.nombre, s.clase) end }, { t = "Dados", w = 40, j = "RIGHT", f = function(s) return s.n end },
			{ t = "Media", w = 42, j = "RIGHT", f = function(s) return H.laton .. ("%.0f"):format(s.media) .. "|r" end }, { t = "100", w = 32, j = "RIGHT", f = function(s) return s.cien > 0 and s.cien or "" end },
			{ t = "1", w = 28, j = "RIGHT", f = function(s) return s.uno > 0 and s.uno or "" end } }, { alto = 20, vacio = "Se llena con cada tirada." })
		local q = W.Boton(p, "Contarlo en la banda", 180, 24, function() ns.Extras:DecirSalon() end); q:SetPoint("TOPLEFT", 532, -496)
		local r = W.Boton(p, "Vaciar", 100, 24, function() UI.Confirma("¿Empezar de cero el salón de los dados?", function() ns.db.salon = {} end) end, "rojo"); r:SetPoint("TOPLEFT", 720, -496)
	end,
	pintar = function()
		local l, T = {}, ns.Tiradas
		for n, b in pairs(ns.Plantilla()) do
			local c = ns.Red.conocidos[n]
			l[#l + 1] = { n = n, clase = b.clase, grupo = b.grupo or 0, linea = b.linea, gana = T:Ganados(n), resta = T:Descuento(n), racha = T:Racha(n), res = #ns.Reservas:DeJugador(n),
				add = n == ns.Me() and ns.VERSION or c and (c.version or "sí") or nil }
		end
		table.sort(l, function(a, b)
			if orden == "clase" and a.clase ~= b.clase then return (a.clase or "") < (b.clase or "") end
			if orden == "ganados" and a.gana ~= b.gana then return a.gana < b.gana end
			if orden == "resta" and a.resta ~= b.resta then return a.resta > b.resta end
			if a.grupo ~= b.grupo then return a.grupo < b.grupo end
			return a.n < b.n
		end)
		V.t:Datos(l)
		local u = ns.Bufos.ultimo
		for i, x in ipairs(V.b) do
			local q = ns.Bufos:Asignado(x.b.clave)
			x.a:Pon(q and ns.Color(q, x.b.clase) or (H.tenue .. "sin asignar|r"))
			local r = u and u[i]
			x.t:SetText(x.b.nombre .. "\n" .. (not r and (H.tenue .. "sin comprobar|r") or not r.hay and (H.tenue .. "no hay quien lo ponga|r") or #r.faltan == 0 and (H.verde .. "completo|r") or (H.rojo .. "falta a " .. #r.faltan .. "|r")))
		end
		V.s:Datos(ns.Extras:Salon())
	end }
