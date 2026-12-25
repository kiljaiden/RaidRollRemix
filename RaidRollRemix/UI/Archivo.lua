--[[ Raid Roll Remix 7 - UI/Archivo.lua · páginas «Historial» (lo repartido) y «Registro» (lo que cayó y qué suelta cada jefe).
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local V = {}
function UI.VerGanados(nombre) ns.Abrir("historial"); V.q:SetText(nombre) end

UI.Paginas.historial = { titulo = "Historial", sub = "Todo lo repartido, con sus dados",
	crear = function(p)
		V.q = W.Edit(p, 0, 0, 260, 22, "Buscar jugador, objeto o jefe...")
		V.q:HookScript("OnTextChanged", function() ns.Refrescar() end)
		V.n = W.Texto(p, 11, C.tenue, 2); V.n:SetPoint("TOPLEFT", 272, -5)
		V.t = W.Tabla(p, 0, -32, 820, 452, {
			{ t = "Cuándo", w = 86, f = function(h) return H.tenue .. date("%d/%m %H:%M", h.t) .. "|r" end },
			{ t = "Objeto", f = function(h) return h.link end },
			{ t = "Para", w = 124, f = function(h) local b = V.banda[h.ganador]; return b and ns.Color(h.ganador, b.clase) or h.ganador end },
			{ t = "Cómo", w = 150, f = function(h) return (h.catNombre or "") .. ((h.tirada or 0) > 0 and (H.laton .. " " .. h.tirada .. "|r") or "") end },
			{ t = "De", w = 140, f = function(h) return H.tenue .. (h.fuente or "") .. "|r" end },
			{ t = "Entrega", w = 70, f = function(h) return h.entregado and (H.verde .. date("%H:%M", h.entregado) .. "|r") or (time() - h.t < 10800 and (H.naranja .. "pendiente|r") or "") end },
		}, { vacio = "Nada por aquí.", tip = function(f, h)
				UI.TipObjeto(f, h.link)
				if h.acta then GameTooltip:AddLine("Dados: " .. h.acta, 0.9, 0.7, 0.3, true) end
				if (h.desc or 0) > 0 then GameTooltip:AddLine(("Sacó %d y se le restaron %d por fallos."):format(h.base or 0, h.desc), 1, 0.5, 0.4) end
				GameTooltip:AddLine("Clic derecho: opciones", 0.5, 0.65, 0.55); GameTooltip:Show()
			end, clic = function(f, h, b)
				if b ~= "RightButton" then HandleModifiedItemClick(h.link) return end
				UI.Menu(f, { { ns.NombreDe(h.link), titulo = true }, { h.entregado and "Marcar sin entregar" or "Marcar entregado", function() h.entregado = not h.entregado and time() or nil; ns.Comercio:Mirar(0) end },
					{ "Contarlo en la banda", function() ns.Decir(h.link .. " fue para " .. h.ganador .. " (" .. (h.catNombre or "") .. " " .. (h.tirada or "") .. ")." .. (h.acta and (" Dados: " .. h.acta):sub(1, 120) or ""), "RAID") end },
					{ "Ver solo lo de " .. h.ganador, function() V.q:SetText(h.ganador) end },
					{ H.rojo .. "Borrar|r", function() for i, x in ipairs(ns.db.historial) do if x == h then table.remove(ns.db.historial, i) break end end end } }, 200)
			end })
		local a = W.Boton(p, "Acta de la noche", 130, 26, function() UI.Copiar("Acta de la noche", ns.Extras:Acta()) end, "oro", "Lo repartido en las últimas 12 horas, para pegar en Discord."); a:SetPoint("TOPLEFT", 0, -492)
		local b = W.Boton(p, "Exportar lo que se ve", 150, 26, function()
			local l = { "Fecha;Objeto;Jugador;Como;Resultado;Jefe" }
			for _, h in ipairs(V.vis) do l[#l + 1] = ("%s;%s;%s;%s;%s;%s"):format(date("%d/%m/%Y %H:%M", h.t), ns.NombreDe(h.link), h.ganador or "", h.catNombre or "", h.tirada or "", h.fuente or "") end
			UI.Copiar("Historial", table.concat(l, "\n"))
		end); b:SetPoint("TOPLEFT", 136, -492)
		local x = W.Boton(p, "Vaciar", 90, 26, function() UI.Confirma("¿Borrar todo el historial de botín? No se puede deshacer.", function() wipe(ns.db.historial) end) end, "rojo"); x:SetPoint("TOPLEFT", 730, -492)
	end,
	pintar = function()
		V.banda = ns.Plantilla()
		local l, q = {}, V.q:GetText():lower()
		for _, h in ipairs(ns.db.historial) do
			if q == "" or (h.ganador or ""):lower():find(q, 1, true) or ns.NombreDe(h.link):lower():find(q, 1, true) or (h.fuente or ""):lower():find(q, 1, true) then l[#l + 1] = h end
		end
		V.vis = l
		V.n:SetText(#l .. " de " .. #ns.db.historial); V.t:Datos(l)
	end }

-- ================================================================= registro

local G = { modo = "cayo", raid = 1, boss = 1 }
UI.Paginas.registro = { titulo = "Registro", sub = "Lo que ha caído, quién lo recogió y qué suelta cada jefe",
	crear = function(p)
		local R = ns.Registro
		W.Giro(p, 0, 0, 220, { { "cayo", "lo que ha caído" }, { "jefes", "botín de cada jefe" } }, function() return G.modo end, function(v) G.modo = v end, "Ver: %s")
		G.a = CreateFrame("Frame", nil, p); G.a:SetAllPoints()
		G.t = W.Tabla(G.a, 0, -32, 820, 452, {
			{ t = "Cuándo", w = 86, f = function(e) return H.tenue .. date("%d/%m %H:%M", e.t) .. "|r" end },
			{ t = "Objeto", f = function(e) return e.link end }, { t = "Jefe", w = 150, f = function(e) return e.boss end },
			{ t = "Lo tiene", w = 116, f = function(e) return e.looter or (H.tenue .. "?|r") end }, { t = "Ganador", w = 116, f = function(e) return e.winner and (H.laton .. e.winner .. "|r") or "" end },
			{ t = "Se puede dar", w = 90, j = "RIGHT", f = function(e) local s = R:TradeLeft(e); return s and (s > 0 and ns.Tiempo(s) or (H.tenue .. "ya no|r")) or "" end },
		}, { vacio = "Aún no se ha registrado nada en una banda.", tip = function(f, e) UI.TipObjeto(f, e.link) end, clic = function(f, e, b)
			if b ~= "RightButton" then HandleModifiedItemClick(e.link) return end
			UI.Menu(f, { { ns.NombreDe(e.link), titulo = true }, { "Poner en la mesa", function() ns.Tiradas:Elegir(ns.Tiradas:Anadir(e.link, e.boss)); ns.Dados:ConBotin() end },
				{ "Contar lo que soltó " .. e.boss, function() R:Announce(e.boss) end } }, 230)
		end })
		local v = W.Boton(G.a, "Vaciar", 90, 26, function() UI.Confirma("¿Borrar el registro de lo caído?", function() R:Clear() end) end, "rojo"); v:SetPoint("TOPLEFT", 730, -492)
		W.Casilla(G.a, 0, -496, "Compartirlo con la banda", function() return R:Cfg().sendSync end, function(z) R:Cfg().sendSync = z end, nil, 190)
		W.Casilla(G.a, 200, -496, "Avisar en la banda de lo que recojo", function() return R:Cfg().announceMine end, function(z) R:Cfg().announceMine = z end, nil, 260)
		G.b = CreateFrame("Frame", nil, p); G.b:SetAllPoints()
		G.j = W.Tabla(G.b, 0, -32, 300, 486, { { f = function(x) return x.raid and (H.laton .. x.raid.name .. "|r") or x.boss.name end } }, { sinTitulos = true,
			clic = function(_, x) if x.boss then G.sel = x.boss; ns.Refrescar() end end, pinta = function(r, x) if x.boss and x.boss == G.sel then UI.Marca(r, C.laton, 0.2) end end })
		G.d = "h25"
		local difs = {}
		for _, k in ipairs(R.DIFF_KEYS) do difs[#difs + 1] = { k, R.DIFF_TEXT[k] } end
		W.Giro(G.b, 312, 0, 200, difs, function() return G.d end, function(z) G.d = z end)
		G.o = W.Tabla(G.b, 312, -32, 508, 486, { { t = "Objeto", f = function(id) local n, l = GetItemInfo(id); return l or (H.tenue .. "objeto " .. id .. "|r") end },
			{ t = "Nivel", w = 50, j = "RIGHT", f = function(id) return (select(4, GetItemInfo(id))) or "" end }, { t = "", w = 70, f = function(id) return ns.Extras:Deseos()[id] and "|cffffd100* deseo|r" or "" end } },
			{ alto = 24, icono = function(id) return GetItemIcon(id) end, vacio = "Elige un jefe.", tip = function(f, id) UI.TipObjeto(f, "item:" .. id); GameTooltip:AddLine("Clic derecho: añadir o quitar de tus deseos", 0.5, 0.65, 0.55); GameTooltip:Show() end,
			clic = function(_, id, b) local _, l = GetItemInfo(id); if not l then ns.Print("el juego aún no conoce ese objeto; pasa el ratón y prueba otra vez.") return end if b == "RightButton" then ns.Extras:Quiero(l) else HandleModifiedItemClick(l) end end })
	end,
	pintar = function()
		UI.Ver(G.a, G.modo == "cayo"); UI.Ver(G.b, G.modo == "jefes")
		if G.modo == "cayo" then G.t:Datos(ns.Registro:List()) UI.Actualizar(G.a) return end
		UI.Actualizar(G.b)
		local l = {}
		for _, r in ipairs(ns.Registro.raids) do l[#l + 1] = { raid = r }; for _, b in ipairs(r.bosses) do l[#l + 1] = { boss = b } end end
		G.j:Datos(l); G.o:Datos(G.sel and G.sel[G.d] or {})
	end }
