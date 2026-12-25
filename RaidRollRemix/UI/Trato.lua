--[[ Raid Roll Remix 7 - UI/Trato.lua
     La ventana de comercio: lo que das y lo que recibes, el oro, la casilla que no se comercia (encantamientos) y, abajo,
     el botín que le debes a esa persona con el botón «Poner botín».
       · Avisa si la otra persona quita o cambia algo después de haberlo puesto.
       · Aceptar siempre lo haces tú. «Clásica» vuelve a la ventana del juego en ese comercio.
       · La del juego no se cierra (al cerrarse cancela el comercio): se queda invisible detrás.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local V = { doy = {}, recibo = {} }
ns.Trato = V
local format, floor = string.format, math.floor

local FILAS, ALTO, ANCHO = 7, 34, 262
local F

-- Eternal Reapers 3 trae la suya y también esconde la del juego: si está puesto, se le deja a él
local function Cede()
	return IsAddOnLoaded("EternalReapers") and tostring(GetAddOnMetadata("EternalReapers", "Version") or ""):find("^3") ~= nil
end
local function Abierto() return TradeFrame and TradeFrame:IsShown() end

local function Esconder()
	if V.antes or not TradeFrame then return end
	V.antes = { TradeFrame:GetScale(), TradeFrame:GetAlpha() }
	TradeFrame:SetAlpha(0); TradeFrame:SetScale(0.001)
end
local function Devolver()
	if not V.antes then return end
	TradeFrame:SetScale(V.antes[1]); TradeFrame:SetAlpha(V.antes[2])
	V.antes = nil
end

-- ---------------------------------------------------------------- montaje

local function Casilla(p, i, mia)
	local b = CreateFrame("Button", nil, p)
	b:SetPoint("TOPLEFT", 3, -3 - (i - 1) * ALTO - (i == FILAS and 16 or 0)); b:SetWidth(ANCHO - 6); b:SetHeight(ALTO - 3)
	W.Plano(b, C.tapete, C.borde, 0.9)
	b.ic = W.Icono(b, ALTO - 7); b.ic:SetPoint("LEFT", 2, 0)
	b.n = W.Texto(b, 11, nil, 2); b.n:SetPoint("BOTTOMRIGHT", b.ic, "BOTTOMRIGHT", -1, 1)
	b.t = W.Texto(b, 12, nil, 2); b.t:SetPoint("LEFT", b.ic, "RIGHT", 7, 0); b.t:SetPoint("RIGHT", -4, 0); b.t:SetHeight(26)
	local hl = W.Tex(b, "HIGHLIGHT", C.laton, 0.10); hl:SetAllPoints()
	local function Pulsar()
		if mia then ClickTradeButton(i) elseif i == FILAS then ClickTargetTradeButton(i) end      -- la 7 ajena: encantar su objeto
	end
	b:SetScript("OnClick", function()
		local link = mia and GetTradePlayerItemLink(i) or not mia and GetTradeTargetItemLink(i)
		if link and IsModifiedClick() and HandleModifiedItemClick(link) then return end
		Pulsar()
	end)
	if mia then
		b:RegisterForDrag("LeftButton")
		b:SetScript("OnReceiveDrag", Pulsar); b:SetScript("OnDragStart", Pulsar)
	end
	b:SetScript("OnEnter", function(s)
		if not s.link then return end
		GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
		if mia then GameTooltip:SetTradePlayerItem(i) else GameTooltip:SetTradeTargetItem(i) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function Columna(x, titulo, mia)
	local r = W.Rotulo(F, x, -44, titulo)
	local c = W.Caja(F, x, -60, ANCHO, FILAS * ALTO + 20)
	c.rotulo, c.f = r, {}
	for i = 1, FILAS do c.f[i] = Casilla(c, i, mia) end
	local s = W.Texto(c, 10, C.tenue, 2); s:SetPoint("TOPLEFT", 6, -3 - (FILAS - 1) * ALTO - 1); s:SetText("No se comercia (para encantar)")
	return c
end

local function Cancelar()
	if V.yo and CancelTradeAccept then CancelTradeAccept() else CancelTrade() end
end

local function Crear()
	F = UI.Ventana("RaidRollRemixTrato", 568, 474, "Comercio", "posTrato", -200, 60)
	F.x:SetScript("OnClick", function() CancelTrade() end)
	F.mia, F.suya = Columna(14, "DAS", true), Columna(14 + ANCHO + 16, "RECIBES", false)

	-- oro
	F.oro = {}
	local x = 14
	for i, m in ipairs({ { 74, "o", 6 }, { 34, "p", 2 }, { 34, "c", 2 } }) do
		local e = W.Edit(F, x, -326, m[1], 22)
		e:SetNumeric(true); e:SetMaxLetters(m[3]); e:SetJustifyH("RIGHT")
		local s = W.Texto(F, 11, C.tenue, 2); s:SetPoint("LEFT", e, "RIGHT", 3, 0); s:SetText(m[2])
		x = x + m[1] + 20
		e.Guardar = function()
			if not Abierto() then return end
			local n = {}
			for k = 1, 3 do n[k] = tonumber(F.oro[k]:GetText()) or 0 end
			SetTradeMoney(math.min(GetMoney(), n[1] * 10000 + n[2] * 100 + n[3]))
		end
		F.oro[i] = e
	end
	F.oroSuyo = W.Texto(F, 13, C.laton); F.oroSuyo:SetPoint("TOPLEFT", F.suya, "BOTTOMLEFT", 4, -9)

	-- lo que le debes
	local d = W.Caja(F, 14, -356, 540, 66, C.tapete)
	W.Rotulo(d, 10, -8, "BOTÍN QUE LE DEBES A ESTE JUGADOR")
	d.t = W.Texto(d, 12, nil, 2); d.t:SetPoint("TOPLEFT", 10, -25); d.t:SetWidth(390); d.t:SetHeight(36); d.t:SetJustifyV("TOP")
	F.poner = W.Boton(d, "Poner botín", 118, 28, function() V:PonerBotin() end, "oro", "Coloca en el comercio lo que ganó esta persona. Revísalo y acepta tú.")
	F.poner:SetPoint("RIGHT", -10, 0)
	F.debe = d

	-- abajo
	F.clasica = W.Boton(F, "Clásica", 74, 26, function() V:Clasica() end, nil, "Sigue este comercio en la ventana del juego. Para quitar esta del todo: página Comercio del panel.")
	F.clasica:SetPoint("BOTTOMLEFT", 14, 14)
	F.no = W.Boton(F, "Cancelar", 100, 26, Cancelar, "rojo"); F.no:SetPoint("BOTTOMRIGHT", -14, 14)
	F.si = W.Boton(F, "Aceptar comercio", 140, 26, function() AcceptTrade() end, "verde"); F.si:SetPoint("RIGHT", F.no, "LEFT", -8, 0)
	F.estado = W.Texto(F, 12, nil, 2); F.estado:SetPoint("LEFT", F.clasica, "RIGHT", 10, 0); F.estado:SetPoint("RIGHT", F.si, "LEFT", -10, 0); F.estado:SetHeight(26)

	-- Escape o cerrarla cancela, como la del juego (ocultar toda la interfaz no la cierra: sigue «IsShown»)
	F:SetScript("OnHide", function(s) if not s:IsShown() and V.antes and not V.cerrando and Abierto() then CancelTrade() end end)
end

-- ---------------------------------------------------------------- lo que se ve

local function PintarCasilla(b, nombre, icono, n, link)
	b.link = link
	b.ic:SetTexture(nombre and icono or nil)
	b.n:SetText((n or 1) > 1 and n or "")
	b.t:SetText(link or nombre or "")
	local _, _, q = GetItemInfo(link or "")
	local r, g, a = C.borde[1], C.borde[2], C.borde[3]
	if q and q > 1 then r, g, a = GetItemQualityColor(q) end
	b:SetBackdropBorderColor(r, g, a, 1)
end

function V:Pintar()
	if not F or not F:IsShown() or not self.con then return end
	local _, clase = UnitClass("NPC")
	local nv = UnitLevel("NPC") or 0
	F.titulo:SetText("Comerciar con " .. ns.Color(self.con, clase) .. (nv > 0 and (H.tenue .. "  nivel " .. nv .. "|r") or ""))
	for i = 1, FILAS do
		local a, ia, na = GetTradePlayerItemInfo(i)
		PintarCasilla(F.mia.f[i], a, ia, na, GetTradePlayerItemLink(i))
		local b, ib, nb = GetTradeTargetItemInfo(i)
		PintarCasilla(F.suya.f[i], b, ib, nb, GetTradeTargetItemLink(i))
	end
	local o = F.oro
	if not (o[1].foco or o[2].foco or o[3].foco) then
		local m = GetPlayerTradeMoney() or 0
		local v = { floor(m / 10000), floor(m % 10000 / 100), m % 100 }
		for k = 1, 3 do o[k]:SetText(v[k] > 0 and tostring(v[k]) or "") end
	end
	local s = GetTargetTradeMoney() or 0
	F.oroSuyo:SetText(s > 0 and GetCoinTextureString(s) or (H.tenue .. "Sin oro|r"))

	local function Filo(c, si) local k = si and C.verde or C.borde; c:SetBackdropBorderColor(k[1], k[2], k[3], 1) end
	Filo(F.mia, self.yo); Filo(F.suya, self.el)
	UI.Si(F.si, not self.yo)
	F.estado:SetText(self.cambio and (H.rojo .. "¡Ha cambiado la oferta! Revísala.|r")
		or self.el and (H.verde .. self.con .. " ha aceptado.|r")
		or self.yo and (H.tenue .. "Esperando a " .. self.con .. "...|r") or "")

	-- botín: lo que ganó y llevas en las bolsas
	local l, t = ns.Comercio:Debe(self.con), {}
	for _, e in ipairs(l) do t[#t + 1] = e.link .. (e.fin and (" " .. H.tenue .. ns.Tiempo(e.fin - GetTime()) .. "|r") or "") end
	local faltan = ns.Comercio:PorPoner(self.con)
	F.debe.t:SetText(#l > 0 and table.concat(t, ", ") or (H.tenue .. "Nada pendiente con este jugador. Funciona como un comercio normal.|r"))
	F.poner:Pon(#faltan > 0 and format("Poner botín (%d)", #faltan) or #l > 0 and "Ya está puesto" or "Poner botín")
	UI.Si(F.poner, #faltan > 0)
end

function V:PonerBotin()
	if CursorHasItem() then ns.Print("suelta primero lo que llevas en el cursor.") return end
	for i, e in ipairs(ns.Comercio:PorPoner(self.con)) do
		ns.Despues((i - 1) * 0.4, function() if V.con and Abierto() then ns.Comercio:Poner(e) end end)
	end
end

-- Guarda lo que ofrece el otro; si algo que ya estaba desaparece o cambia, avisa
local function Vigilar()
	local malo
	for i = 1, FILAS do
		local link = GetTradeTargetItemLink(i)
		local _, _, n = GetTradeTargetItemInfo(i)
		local v = V.recibo[i]
		if v and (v.link ~= link or (n or 0) < v.n) then malo = true end
		-- el enlace puede tardar un instante en llegar: solo se apunta cuando está
		V.recibo[i] = link and { link = link, n = n or 1 } or nil
	end
	local oro = GetTargetTradeMoney() or 0
	if oro < (V.oro or 0) then malo = true end
	V.oro = oro
	if malo then V.cambio = true; PlaySound("RaidWarning") end
end

-- ---------------------------------------------------------------- abrir y cerrar

function V:Clasica()
	self.cerrando = true
	if F then F:Hide() end
	self.cerrando = nil
	Devolver()
	if Abierto() and MoneyInputFrame_SetCopper and TradePlayerInputMoneyFrame then MoneyInputFrame_SetCopper(TradePlayerInputMoneyFrame, GetPlayerTradeMoney() or 0) end
end

ns.On("TRADE_SHOW", function()
	V.con, V.yo, V.el, V.cambio, V.oro = UnitName("NPC"), nil, nil, nil, 0
	wipe(V.recibo)
	if not V.con or not ns.db.comercio.marco or Cede() then return end
	if not F then Crear() end
	for k = 1, 3 do F.oro[k]:SetText("") end
	Esconder()
	F:Show(); F:Raise()
	V:Pintar()
end)
ns.On("TRADE_ACCEPT_UPDATE", function(_, yo, el)
	V.yo, V.el = yo == 1, el == 1
	if V.yo then V.cambio = nil end
	V:Pintar()
end)
for _, e in ipairs({ "TRADE_TARGET_ITEM_CHANGED", "TRADE_MONEY_CHANGED" }) do ns.On(e, function() if F and F:IsShown() then Vigilar(); V:Pintar() end end) end
for _, e in ipairs({ "TRADE_PLAYER_ITEM_CHANGED", "TRADE_UPDATE", "PLAYER_TRADE_MONEY" }) do ns.On(e, function() V:Pintar() end) end
ns.On("TRADE_CLOSED", function()
	V.cerrando = true
	if F then
		for k = 1, 3 do F.oro[k]:ClearFocus() end
		F:Hide()
	end
	V.cerrando, V.con = nil, nil
	Devolver()
end)
