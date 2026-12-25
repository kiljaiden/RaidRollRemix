--[[ Raid Roll Remix 7 - UI/Reservas.lua · página «Reservas» y lista de deseos.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local V = {}
local function Obj(id, nombre) local n, l = GetItemInfo(id); return l or n or nombre or ("objeto " .. id) end

UI.Paginas.reservas = { titulo = "Reservas", sub = "Quién ha reservado qué, y tu lista de deseos",
	crear = function(p)
		local R = ns.Reservas
		V.t = W.Tabla(p, 0, 0, 480, 452, {
			{ t = "Jugador", w = 130, f = function(r) local b = V.banda[r.jugador]; return b and ns.Color(r.jugador, b.clase) or (H.tenue .. r.jugador .. "|r") end },
			{ t = "Objeto", f = function(r) return Obj(r.item, r.nombre) end },
			{ t = "", w = 60, f = function(r) return V.banda[r.jugador] and "" or (H.tenue .. "no está|r") end },
		}, { vacio = "Sin reservas.\nPega la lista de softres.it a la derecha, o ábrelas y que te susurren «!sr [objeto]».",
			clic = function(f, r, b)
				if b ~= "RightButton" then return end
				UI.Menu(f, { { r.jugador, titulo = true }, { "Quitar esta reserva", function() for i, x in ipairs(R:Lista()) do if x == r then R:Quitar(i) break end end end },
					{ "Quitar todas las suyas", function() R:QuitarJugador(r.jugador) end } }, 200)
			end, tip = function(f, r) UI.TipObjeto(f, "item:" .. r.item) end })
		V.ab = W.Boton(p, "", 150, 26, function() R:Abrir(not ns.db.reservas.abiertas) end, "oro", "Con las reservas abiertas, la banda te susurra «!sr [objeto]»."); V.ab:SetPoint("TOPLEFT", 0, -460)
		local a = W.Boton(p, "Anunciar", 100, 26, function() R:Anunciar() end); a:SetPoint("TOPLEFT", 156, -460)
		local x = W.Boton(p, "Exportar", 100, 26, function() UI.Copiar("Reservas", R:Exportar()) end); x:SetPoint("TOPLEFT", 262, -460)
		local v = W.Boton(p, "Vaciar", 112, 26, function() UI.Confirma("¿Borrar todas las reservas?", function() R:Vaciar() end) end, "rojo"); v:SetPoint("TOPLEFT", 368, -460)
		-- a mano
		W.Rotulo(p, 494, -2, "AÑADIR UNA")
		local j = W.Edit(p, 494, -18, 110, 24, "Jugador")
		local o = W.Edit(p, 608, -18, 150, 24, "Objeto")
		local function Una()
			local ok, err = R:Anadir(j:GetText(), R.IdDe(o:GetText()))
			if ok then o:SetText("") else ns.Print(err) end
		end
		o.Intro = Una
		local b = W.Boton(p, "Añadir", 58, 24, Una); b:SetPoint("TOPLEFT", 762, -18)
		W.Rotulo(p, 494, -54, "PEGAR UNA LISTA")
		V.ed = W.Editor(p, 494, -70, 326, 130)
		local function Imp(re) local ok, mal = R:Importar(V.ed.e:GetText(), re); ns.Print(ok .. " reservas añadidas" .. (mal > 0 and (", " .. mal .. " líneas sin entender") or "") .. "."); V.ed.e:SetText("") end
		local i1 = W.Boton(p, "Añadir a las que hay", 160, 24, function() Imp(false) end); i1:SetPoint("TOPLEFT", 494, -206)
		local i2 = W.Boton(p, "Reemplazar todas", 160, 24, function() Imp(true) end); i2:SetPoint("TOPLEFT", 660, -206)
		local d = function() return ns.db.reservas end
		W.Casilla(p, 494, -242, "Repartir con reservas (modo SoftReserve)", function() return ns.Reparto:Modo() == "reservas" end, function(z) ns.Reparto:Poner(z and "reservas" or "dados") end, "Es lo mismo que elegir «Reservas» en la ventana del botín.", 320)
		W.Casilla(p, 494, -264, "Lo reservado solo lo tiran quienes lo reservaron", function() return d().exclusivas end, function(z) d().exclusivas = z end, nil, 320)
		W.Casilla(p, 494, -286, "Si lo reservó uno solo, se lo lleva", function() return d().unicoGana end, function(z) d().unicoGana = z end, nil, 320)
		W.Campo(p, 494, -308, 220, "Reservas por jugador", 50, function() return d().porJugador end, function(z) d().porJugador = z end, { 1, 20 })
		W.Rotulo(p, 494, -340, "MIS DESEOS  |cff94a391(clic derecho en un objeto del botín, o /rr quiero)|r")
		V.d = W.Tabla(p, 494, -356, 326, 130, { { f = function(x2) return x2.link end } }, { sinTitulos = true, vacio = "Marca lo que buscas y la tarjeta te avisará\ncuando se tire.",
			clic = function(_, x2, bt) if bt == "RightButton" then ns.Extras:Quiero(x2.link, false) else HandleModifiedItemClick(x2.link) end end,
			tip = function(f, x2) UI.TipObjeto(f, x2.link); GameTooltip:AddLine("Clic derecho: quitar", 0.5, 0.65, 0.55); GameTooltip:Show() end })
	end,
	pintar = function()
		V.banda = ns.Plantilla()
		V.t:Datos(ns.Reservas:Lista())
		V.ab:Pon(ns.db.reservas.abiertas and "Cerrar reservas" or "Abrir reservas")
		local l = {}
		for id, link in pairs(ns.Extras:Deseos()) do l[#l + 1] = { id = id, link = link } end
		table.sort(l, function(a, b) return a.id < b.id end)
		V.d:Datos(l)
	end }
