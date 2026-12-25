--[[ Raid Roll Remix 7 - UI/Botin.lua
     LA VENTANA DEL BOTÍN: lo que hay para repartir, jefe por jefe. Va pegada debajo de los dados o suelta donde quieras.
     Arriba, el selector: dados, reservas, GDKP o consejo. Cada objeto tiene los botones de ese modo (MS, OS, Codicia...).
     Cada objeto dice su nivel, quién lo reservó, qué clases lo usan, si lo tienes en deseos y para quién ha sido.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local B = {}
ns.Botin = B
local max, min = math.max, math.min
local FILAS, ALTO, CAB, BOTONES = 6, 34, 56, 5      -- CAB: título y selector
local hechas, F = {}, nil
local jefe                         -- nil = todo
local function cfg() return ns.db.dados end

local function Jefes()
	local l, v = {}, {}
	for _, it in ipairs(ns.Tiradas.objetos) do if not v[it.fuente] then v[it.fuente] = true; l[#l + 1] = it.fuente end end
	return l
end
local function Pasar(paso)
	local l, i = Jefes(), 0
	for k, n in ipairs(l) do if n == jefe then i = k end end
	i = (i + paso) % (#l + 1)
	jefe = l[i]
	if F then F.off = 0 end
	B:Pintar()
end

local function Colocar()
	F:ClearAllPoints()
	local d = ns.Dados.F
	if not cfg().suelto and d then F:SetPoint("TOP", d, "BOTTOM", 0, F.clasica and 7 or 1); F:SetScale(cfg().escala or 1) return end
	local p = cfg().posBotin
	if p then F:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else F:SetPoint("CENTER", 0, 0) end
	F:SetScale(cfg().escala or 1)
end

local function Crear(piel)
	local clasica = piel == "clasica"
	local Boton = ns.Dados.Boton
	local f = CreateFrame("Frame", "RaidRollRemixVentanaBotin" .. (clasica and "" or "Taberna"), UIParent)
	f.clasica, f.off = clasica, 0
	f:SetWidth(420); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
	ns.Dados.Marco(f, clasica)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function() if cfg().suelto then f:StartMoving() elseif ns.Dados.F then ns.Dados.F:StartMoving() end end)
	f:SetScript("OnDragStop", function()
		local m = cfg().suelto and f or ns.Dados.F
		m:StopMovingOrSizing()
		local a, _, b, x, y = m:GetPoint()
		cfg()[cfg().suelto and "posBotin" or "pos"] = { a, b, x, y }
	end)
	f.ant = Boton(f, clasica, "<", 22, 18, function() Pasar(-1) end, "Jefe anterior."); f.ant:SetPoint("TOPLEFT", 9, -9)
	f.sig = Boton(f, clasica, ">", 22, 18, function() Pasar(1) end, "Jefe siguiente."); f.sig:SetPoint("TOPRIGHT", -9, -9)
	f.t = W.Texto(f, 12, clasica and { 1, 0.82, 0 } or C.laton); f.t:SetPoint("TOP", 0, -12); f.t:SetWidth(340); f.t:SetHeight(14); f.t:SetJustifyH("CENTER")
	f.modo = ns.Dados.Selector(f, clasica, 402, 20); f.modo:SetPoint("TOP", 0, -31)
	f.filas = {}
	for i = 1, FILAS do
		local r = CreateFrame("Button", nil, f)
		r:SetHeight(ALTO - 2); r:SetPoint("TOPLEFT", 9, -CAB - (i - 1) * ALTO); r:SetPoint("TOPRIGHT", -9, -CAB - (i - 1) * ALTO)
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		r.bg = W.Tex(r, "BACKGROUND", C.laton, 0); r.bg:SetAllPoints()
		local hl = W.Tex(r, "HIGHLIGHT", { 1, 1, 1 }, 0.07); hl:SetAllPoints()
		r.ic = W.Icono(r, 28); r.ic:SetPoint("LEFT", 2, 0)
		r.n = W.Texto(r, 11); r.n:SetPoint("TOPLEFT", 35, -3); r.n:SetHeight(13)
		r.s = W.Texto(r, 10, C.tenue, 2); r.s:SetPoint("TOPLEFT", 35, -17); r.s:SetHeight(12)
		r.b = {}
		for k = 1, BOTONES do
			local b = Boton(r, clasica, "", 44, 20, function(s) if s.fn then s.fn(); ns.Refrescar() end end, nil, k == 1 and "oro" or nil)
			b:SetScript("OnEnter", function(s) if s.ayuda then UI.Tip(s, s.largo or "", s.ayuda, "ANCHOR_TOP") end end)
			r.b[k] = b
		end
		r:SetScript("OnClick", function(s, boton)
			if not s.it or HandleModifiedItemClick(s.it.link) then return end
			if boton == "RightButton" then UI.MenuObjeto(s, s.it) else ns.Tiradas:Elegir(s.it) end
		end)
		r:SetScript("OnEnter", function(s) if s.it then UI.TipObjeto(s, s.it.link) end end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.filas[i] = r
	end
	f.nada = W.Texto(f, 11, C.tenue, 2); f.nada:SetPoint("TOP", 0, -CAB - 8); f.nada:SetWidth(380); f.nada:SetJustifyH("CENTER")
	f.nada:SetText("Sin botín. Abre el cadáver del jefe o suelta aquí un objeto de tus bolsas.")
	f.todo = Boton(f, clasica, "", 104, 20, function() ns.Extras:RepartirTodo() end, "Tira por todos los pendientes, uno detrás de otro."); f.todo:SetPoint("BOTTOMLEFT", 9, 9)
	f.mos = Boton(f, clasica, "Mostrar", 62, 20, function() ns.Tiradas:MostrarBotin() end, "Escribe en la banda lo que hay para repartir y quién lo reservó."); f.mos:SetPoint("LEFT", f.todo, "RIGHT", 2, 0)
	f.lim = Boton(f, clasica, "Limpiar", 62, 20, function() ns.Tiradas:Limpiar() end, "Quita lo que ya se ha repartido."); f.lim:SetPoint("LEFT", f.mos, "RIGHT", 2, 0)
	f.sep = Boton(f, clasica, "", 78, 20, function()
		cfg().suelto = not cfg().suelto
		Colocar(); B:Pintar()
	end, "Pegada debajo de los dados o suelta."); f.sep:SetPoint("BOTTOMRIGHT", -9, 9)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, d) f.off = max(0, f.off - d); B:Pintar() end)
	local function Soltar()
		local que, _, link = GetCursorInfo()
		if que == "item" and link then ClearCursor(); ns.Tiradas:Anadir(link, "A mano") end
	end
	f:SetScript("OnReceiveDrag", Soltar); f:SetScript("OnMouseUp", Soltar)
	f:Hide()
	return f
end

function B:Pintar()
	if not F or not F:IsShown() then return end
	local T, l, pend = ns.Tiradas, {}, 0
	if jefe then local hay; for _, n in ipairs(Jefes()) do if n == jefe then hay = true end end; if not hay then jefe = nil end end
	for _, it in ipairs(T.objetos) do
		if it.estado == "pendiente" then pend = pend + 1 end
		if not jefe or it.fuente == jefe then l[#l + 1] = it end
	end
	F.t:SetText((jefe or "Botín") .. (#l > 0 and ("  " .. H.tenue .. #l .. "|r") or ""))
	F.off = min(F.off, max(0, #l - FILAS))
	local n = min(FILAS, #l)
	F:SetHeight(CAB + max(1, n) * ALTO + 34)
	UI.Ver(F.nada, n == 0)
	local mando = ns.Mando()
	F.modo:Pintar()
	for i, r in ipairs(F.filas) do
		local it = l[i + F.off]
		r.it = it
		if it then
			local col = ITEM_QUALITY_COLORS[it.calidad] or ITEM_QUALITY_COLORS[4]
			local quiero = ns.Extras:LoQuiero(it.link)
			r.ic:SetTexture(it.icono)
			r.n:SetText((quiero and "|cffffd100*|r " or "") .. (it.cantidad > 1 and ("x" .. it.cantidad .. " ") or "") .. col.hex .. it.nombre .. "|r" .. (it.nivel and it.nivel > 1 and (" " .. H.tenue .. it.nivel .. "|r") or ""))
			local p, b, s = T:Pendiente(it), {}, nil
			if it.estado == "entregado" then s = H.tenue .. "entregado a " .. (it.entregadoA or "?") .. "|r"
			elseif it.consejo then
				s = H.laton .. "en el consejo|r"
				b[1] = { "Ver", "Ver el consejo", 44, 44, function() ns.Consejo.vista = ns.Consejo:DeObjeto(it); ns.Abrir("consejo") end }
			elseif it.estado == "tirando" then s = H.naranja .. "tirando ahora|r"
			elseif p then
				s = H.verde .. "para " .. p .. "|r"
				if GetNumLootItems() > 0 and mando then b[1] = { "Dar", "Dar", 44, 44, function() T:Entregar(it) end, "Con el cadáver abierto se lo da directamente." } end
				if it.hoja then b[#b + 1] = { "Ver", "Ver", 44, 44, function() T:Elegir(it) end, "Enseña su tirada en la ventanita." } end
			else
				local res = it.sinReserva and {} or ns.Reservas:De(it.id)
				s = #res > 0 and (H.azul .. "reservado: " .. table.concat(res, ", ") .. "|r") or T:TextoClases(it.link) or (H.tenue .. it.fuente .. "|r")
				if mando then b = ns.Reparto:Botones(it)
				else b[1] = { "Pedir", "Pedir", 50, 50, function() ns.Red:Pedir(it.link) end, "Le pide a quien reparte que lo saque." } end
			end
			local x = 0
			for k = BOTONES, 1, -1 do
				local bt, d = r.b[k], b[k]
				if d then bt:ClearAllPoints(); bt:SetPoint("RIGHT", -x, 0); bt:SetWidth(d[3]); x = x + d[3] + 2; bt:Pon(d[1]); bt.largo, bt.fn, bt.ayuda = d[2], d[5], d[6]; bt:Show() else bt:Hide() end
			end
			r.n:SetWidth(402 - 37 - x); r.s:SetWidth(402 - 37 - x); r.s:SetText(s)
			r:SetAlpha(it.estado == "entregado" and 0.55 or 1)
			r.bg:SetVertexColor(C.laton[1], C.laton[2], C.laton[3], it == T:Elegido() and 0.16 or 0)
			r:Show()
		else r:Hide() end
	end
	local js = #Jefes()
	UI.Si(F.ant, js > 0); UI.Si(F.sig, js > 0)
	F.todo:Pon(ns.Extras:EnCola() and "Parar" or "Repartir todo"); UI.Si(F.todo, mando and (pend > 0 or ns.Extras:EnCola()))
	UI.Si(F.mos, pend > 0); UI.Si(F.lim, #T.objetos > pend)
	F.sep:Pon(cfg().suelto and "Pegar" or "Separar")
end

function B:Abrir(ultimo)
	local piel = cfg().piel == "taberna" and "taberna" or "clasica"
	hechas[piel] = hechas[piel] or Crear(piel)
	if F and F ~= hechas[piel] then F:Hide() end
	F = hechas[piel]
	if ultimo then local u = ns.Tiradas.objetos[#ns.Tiradas.objetos]; jefe = u and u.fuente end
	cfg().botin = true
	Colocar(); F:Show(); self:Pintar()
end
function B:Cerrar() if F then F:Hide() end end
function B:Alternar() if F and F:IsShown() then cfg().botin = false; F:Hide() else self:Abrir() end end
