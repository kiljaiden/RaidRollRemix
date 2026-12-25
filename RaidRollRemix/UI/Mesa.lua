--[[ Raid Roll Remix 7 - UI/Mesa.lua
     Página «Mesa» del panel: objetos a la izquierda, tirada con todo el detalle a la derecha.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local format, max = string.format, math.max
local V = {}

local function Estado(it)
	local p = ns.Tiradas:Pendiente(it)
	if it.consejo then return H.laton .. "en el consejo|r" elseif it.estado == "tirando" then return H.naranja .. "tirando|r" elseif it.estado == "entregado" then return H.tenue .. "entregado a " .. (it.entregadoA or "?") .. "|r"
	elseif p then return H.verde .. "para " .. p .. "|r" elseif it.estado == "terminado" then return H.rojo .. "nadie lo quiso|r" end
	return H.tenue .. it.fuente .. "|r"
end
-- Qué se está mirando: la tirada de otro, la del objeto elegido o la de la ventanita
local function Mirando()
	local T = ns.Tiradas
	local a, it = T:Activa(), T:Elegido()
	if a and a.pasivo then return nil, a end
	if it then return it, it.hoja end
	return nil, T:Vista()
end

UI.Paginas.mesa = { titulo = "Mesa", sub = "Objetos, dados y entrega",
	crear = function(p)
		local T = ns.Tiradas
		V.objs = W.Tabla(p, 0, 0, 300, 436, { { f = function(it)
			local col = ITEM_QUALITY_COLORS[it.calidad] or ITEM_QUALITY_COLORS[4]
			return (it.cantidad > 1 and ("x" .. it.cantidad .. " ") or "") .. col.hex .. it.nombre .. "|r\n" .. Estado(it)
		end } }, { alto = 36, sinTitulos = true, icono = function(it) return it.icono end,
			vacio = "La mesa está vacía.\nSe llena al abrir el cadáver de un jefe,\no pon tú un objeto aquí abajo.",
			clic = function(r, it, b) if HandleModifiedItemClick(it.link) then return end if b == "RightButton" then UI.MenuObjeto(r, it) else T:Elegir(it) end end,
			tip = function(r, it) UI.TipObjeto(r, it.link) end,
			pinta = function(r, it) if it == T:Elegido() then UI.Marca(r, C.laton, 0.18) end end })
		local e = W.Edit(p, 0, -444, 214, 24, "Enlace o número de objeto")
		local function Poner()
			local t = e:GetText()
			local l = t:match(ns.LINK)
			if not l then local id = ns.Reservas.IdDe(t); l = id and select(2, GetItemInfo(id)) end
			if l then T:Elegir(T:Anadir(l, "A mano")); e:SetText("") else ns.Print("no conozco ese objeto: usa Mayús+clic para enlazarlo.") end
		end
		e.Intro = Poner
		e:SetScript("OnReceiveDrag", function() local que, _, l = GetCursorInfo(); if que == "item" then ClearCursor(); T:Elegir(T:Anadir(l, "A mano")) end end)
		local b = W.Boton(p, "Añadir", 80, 24, Poner); b:SetPoint("TOPLEFT", 220, -444)
		V.todo = W.Boton(p, "Repartir todo", 108, 24, function() ns.Extras:RepartirTodo() end, "oro", "Una tirada detrás de otra con todo lo pendiente."); V.todo:SetPoint("TOPLEFT", 0, -476)
		local m = W.Boton(p, "Mostrar", 92, 24, function() T:MostrarBotin() end, nil, "Escribe en la banda lo que hay y quién lo reservó."); m:SetPoint("TOPLEFT", 112, -476)
		local l = W.Boton(p, "Limpiar", 92, 24, function() T:Limpiar() end, nil, "Quita lo ya repartido."); l:SetPoint("TOPLEFT", 208, -476)
		-- ficha
		local f = W.Caja(p, 312, 0, 508, 92, C.tapete)
		V.ic = W.Icono(f, 52); V.ic:SetPoint("TOPLEFT", 10, -10)
		local z = CreateFrame("Button", nil, f); z:SetAllPoints(V.ic)
		z:SetScript("OnEnter", function(s) if V.link then UI.TipObjeto(s, V.link) end end); z:SetScript("OnLeave", function() GameTooltip:Hide() end)
		z:SetScript("OnClick", function() if V.link then HandleModifiedItemClick(V.link) end end)
		V.n = W.Texto(f, 15); V.n:SetPoint("TOPLEFT", 72, -11); V.n:SetWidth(330); V.n:SetHeight(18)
		V.s = W.Texto(f, 11, C.tenue, 2); V.s:SetPoint("TOPLEFT", 72, -31); V.s:SetWidth(424); V.s:SetHeight(28); V.s:SetJustifyV("TOP")
		V.menos = W.Boton(f, "-", 20, 20, function() local it = T:Elegido(); if it and it.cantidad > 1 then it.cantidad = it.cantidad - 1; ns.Refrescar() end end); V.menos:SetPoint("TOPRIGHT", -62, -8)
		V.cant = W.Texto(f, 13, C.laton); V.cant:SetPoint("TOPRIGHT", -34, -11); V.cant:SetWidth(26); V.cant:SetJustifyH("CENTER")
		V.mas = W.Boton(f, "+", 20, 20, function() local it = T:Elegido(); if it then it.cantidad = it.cantidad + 1; ns.Refrescar() end end, nil, "Copias iguales: una sola tirada las reparte entre los primeros."); V.mas:SetPoint("TOPRIGHT", -10, -8)
		V.b = CreateFrame("StatusBar", nil, f); V.b:SetPoint("BOTTOMLEFT", 10, 8); V.b:SetWidth(488); V.b:SetHeight(14); V.b:SetStatusBarTexture(UI.WHITE); V.b:SetMinMaxValues(0, 1)
		V.b:SetStatusBarColor(0.72, 0.50, 0.16)
		local bg = W.Tex(V.b, "BACKGROUND", C.hondo); bg:SetAllPoints()
		V.bt = W.Texto(V.b, 10, nil, 2); V.bt:SetPoint("CENTER")
		-- dados
		V.dados = W.Tabla(p, 312, -134, 508, 304, {
			{ t = "#", w = 28, f = function(_, i) return H.tenue .. i .. "|r" end },
			{ t = "Jugador", f = function(e) return ns.Color(e.nombre, e.clase) end },
			{ t = "Pide", w = 78, f = function(e) return e.cat and e.cat.nombre or (H.rojo .. e.low .. "-" .. e.high .. "|r") end },
			{ t = "Dado", w = 42, j = "RIGHT", f = function(e) return e.roll end },
			{ t = "Fallos", w = 44, j = "RIGHT", f = function(e) return e.desc > 0 and (H.rojo .. "-" .. e.desc .. "|r") or "" end },
			{ t = "Racha", w = 44, j = "RIGHT", f = function(e) return e.racha > 0 and (H.verde .. "+" .. e.racha .. "|r") or "" end },
			{ t = "Final", w = 46, j = "RIGHT", s = 13, f = function(e) return (e.valida and H.laton or H.tenue) .. e.final .. "|r" end },
			{ t = "Notas", w = 112, f = function(e)
				if e.motivo then return H.rojo .. e.motivo .. "|r" elseif e.aviso then return H.naranja .. e.aviso .. "|r" elseif e.yaGano then return H.naranja .. "ya ganó hoy|r" elseif e.veces > 1 then return H.naranja .. "tiró " .. e.veces .. " veces|r" end
			end },
		}, { vacio = "Los dados aparecerán aquí.",
			clic = function(r, e, b) if b == "RightButton" or V.h.pasivo then UI.MenuDado(r, V.h, e) else T:Apartar(V.h, e.nombre) end end,
			tip = function(r, e) UI.TipDado(r, V.h, e) end,
			pinta = function(r, e) for _, g in ipairs(V.h.ganadores) do if g.nombre == e.nombre then UI.Marca(r, C.laton, 0.26) end end r:SetAlpha(e.valida and 1 or 0.55) end })
		V.txt = W.Texto(p, 12, nil, 2); V.txt:SetPoint("TOPLEFT", 314, -444); V.txt:SetWidth(504); V.txt:SetHeight(28); V.txt:SetJustifyV("TOP")
		local function It(fn) return function() local it = T:Elegido(); if it then fn(it) end end end
		local B = {}
		V.B = B
		B.pedir = W.Boton(p, "Pedir la tirada", 120, 26, It(function(it) ns.Dados.Tirar(it) end), "oro")
		B.ver = W.Boton(p, "Ver el consejo", 120, 26, It(function(it) ns.Consejo.vista = ns.Consejo:DeObjeto(it); ns.Abrir("consejo") end), "oro")
		-- los botones del modo de reparto (Motor/Reparto.lua)
		V.modo = {}
		for i = 1, 5 do V.modo[i] = W.Boton(p, "", 80, 26, function(s) if s.fn then s.fn(); ns.Refrescar() end end, i == 1 and "oro" or nil) end
		B.dar = W.Boton(p, "Dárselo a...", 92, 26, function(s) local it = T:Elegido(); if it then UI.MenuJugadores(s, "Dárselo a", function(n) T:DarA(it, n) end) end end)
		B.fin = W.Boton(p, "Terminar", 96, 26, function() T:Terminar() end, "oro")
		B.mas = W.Boton(p, "+10 s", 60, 26, function() T:Alargar(10) end)
		B.anu = W.Boton(p, "Anular", 74, 26, function() T:Anular() end, "rojo")
		B.falta = W.Boton(p, "¿Quién falta?", 104, 26, function() T:DecirFaltan() end)
		B.ent = W.Boton(p, "", 170, 26, It(function(it) T:Entregar(it) end), "oro", "Con el cadáver abierto y botín de maestro se lo da directamente.")
		B.anun = W.Boton(p, "Anunciar", 80, 26, function() T:Anunciar(V.h) end)
		B.ren = W.Boton(p, "No lo quiere", 98, 26, It(function(it) local q = T:Pendiente(it); if q and it.hoja then T:Renuncia(it.hoja, q) end end), nil, "Pasa al siguiente de la lista.")
		B.emp = W.Boton(p, "Desempatar", 100, 26, function() T:RepetirEmpate(V.h) end, "oro")
		B.otra = W.Boton(p, "Más...", 62, 26, function(s) local it = T:Elegido(); if it then UI.MenuObjeto(s, it) end end)
		B.reg = W.Boton(p, "Explicar el reparto", 134, 24, function() T:DecirReglas() end, nil, "Cuenta a la banda cómo se reparte, según tus ajustes."); B.reg:SetPoint("TOPLEFT", 312, -476)
		B.ven = W.Boton(p, "Ventanita", 90, 24, function() ns.Dados:Alternar() end); B.ven:SetPoint("TOPLEFT", 452, -476)
		V.sel = ns.Dados.Selector(p, false, 270, 24); V.sel:SetPoint("TOPLEFT", 550, -476)
	end,
	pintar = function(p)
		local T, B = ns.Tiradas, V.B
		V.objs:Datos(T.objetos)
		local it, h = Mirando()
		V.h = h
		local mando = ns.Mando()
		V.link = it and it.link or h and h.link
		V.ic:SetTexture(it and it.icono or h and h.icono or "Interface\\Icons\\INV_Misc_Dice_02")
		V.n:SetText(V.link or h and h.nombre or "Elige un objeto")
		local s = ""
		if it then
			s = it.fuente .. (it.nivel and it.nivel > 1 and (" · nivel " .. it.nivel) or "")
			local cl, res = T:TextoClases(it.link), it.sinReserva and {} or ns.Reservas:De(it.id)
			if cl then s = s .. " · " .. cl end
			if #res > 0 then s = s .. "\n" .. H.azul .. "Reservado por " .. table.concat(res, ", ") .. "|r" end
		elseif h and h.de then s = "Reparte " .. h.de end
		V.s:SetText(s)
		local pend = it and it.estado == "pendiente"
		V.cant:SetText(it and ("x" .. it.cantidad) or ""); UI.Ver(V.menos, pend); UI.Ver(V.mas, pend)
		V.dados:Datos(h and (T:Resultados(h)) or {})
		local txt = ""
		if h and h.estado == "tirando" then
			local f, tot = T:Faltan(h)
			txt = tot > 0 and (tot - #f .. " de " .. tot .. " han contestado." .. (#f > 0 and (H.tenue .. " Faltan: " .. table.concat(f, ", ") .. "|r") or "")) or ""
			ns.ActualizarReloj(h, h.fin - GetTime())
		else
			V.b:SetValue(0); V.bt:SetText("")
			if h and #h.ganadores > 0 then
				local l = {}
				for _, g in ipairs(h.ganadores) do l[#l + 1] = g.nombre .. (g.cat and (" (" .. g.cat .. ")") or "") end
				txt = H.verde .. "Gana " .. table.concat(l, ", ") .. "|r"
			elseif h and h.empate then txt = H.naranja .. "Empate entre " .. table.concat(h.empate, ", ") .. "|r" end
		end
		V.txt:SetText(txt)
		for k, b in pairs(B) do if k ~= "reg" and k ~= "ven" then b:Hide() end end
		for _, b in ipairs(V.modo) do b:Hide() end
		V.sel:Pintar()
		local fila = {}
		if it and it.consejo then fila = { B.ver }
		elseif h and h.estado == "tirando" and not h.pasivo then fila = { B.fin, B.mas, B.anu, B.falta }
		elseif it and T:Libre(it) then
			if mando then
				for i, d in ipairs(ns.Reparto:Botones(it)) do local b = V.modo[i]; b:Pon(d[2]); b:SetWidth(d[4]); b.fn, b.tip = d[5], d[6]; fila[i] = b end
				fila[#fila + 1] = B.dar
			else fila = { B.pedir } end
		elseif it then
			local q = T:Pendiente(it)
			if h and h.empate then fila = { B.emp } elseif q then B.ent:Pon("Entregar a " .. q); fila = { B.ent, B.anun, B.ren } end
			fila[#fila + 1] = B.otra
		end
		UI.EnFila(p, 312, -100, fila, 4)
		V.todo:Pon(ns.Extras:EnCola() and "Parar" or "Repartir todo"); UI.Si(V.todo, mando)
	end }

function ns.ActualizarReloj(h, resta)
	if not V.b or not V.b:IsVisible() or V.h ~= h then return end
	V.b:SetValue(max(0, resta / max(1, h.duracion))); V.bt:SetText(format("%d s", max(0, math.ceil(resta))))
end
