--[[ Raid Roll Remix 7 - UI/Ventana.lua · el panel grande: cabecera de madera, menú a la izquierda y las páginas sobre el tapete.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H = UI.W, UI.C, UI.H
local F, actual
local MENU = {
	{ "REPARTO" }, { "mesa", "INV_Misc_Dice_01" }, { "reservas", "INV_Misc_Note_01" }, { "comercio", "INV_Misc_PocketWatch_01" }, { "gdkp", "INV_Misc_Coin_01" }, { "consejo", "INV_Misc_GroupNeedMore" },
	{ "DISCIPLINA" }, { "fallos", "Ability_Creature_Cursed_02" }, { "cumplimiento", "Achievement_BG_winWSG" }, { "reglas", "INV_Misc_Book_09" }, { "pulls", "Ability_Rogue_Sprint" },
	{ "BANDA" }, { "banda", "Spell_Holy_PrayerOfFortitude" }, { "historial", "INV_Scroll_03" }, { "registro", "INV_Misc_Bag_10" },
	{ "" }, { "ajustes", "Trade_Engineering" },
}
function UI.Pie(t) if F then F.pie:SetText(t) end end
function ns.VistaActual() return F and F:IsShown() and actual end

local function Ir(clave)
	local d = UI.Paginas[clave]
	if not d then return end
	actual = clave; ns.db.pagina = clave
	for k, m in pairs(F.menu) do
		UI.Ver(m.sel, k == clave)
		local c = k == clave and C.laton or C.marfil
		m.t:SetTextColor(c[1], c[2], c[3])
	end
	if not d.marco then
		d.marco = CreateFrame("Frame", nil, F)
		d.marco:SetPoint("TOPLEFT", 178, -84); d.marco:SetWidth(820); d.marco:SetHeight(520)
		d.crear(d.marco)
	end
	for k, x in pairs(UI.Paginas) do if x.marco then UI.Ver(x.marco, k == clave) end end
	F.h:SetText(d.titulo); F.sub:SetText(d.sub)
	ns.RefrescarVentana()
end

local function Crear()
	F = UI.Ventana("RaidRollRemixPanel", 1012, 640, "", "posPanel")
	F:SetScale(ns.db.letra and ns.db.letra.escala or 1)
	local em = F.cab:CreateTexture(nil, "OVERLAY"); em:SetTexture(ns.MEDIA .. "emblema"); em:SetWidth(46); em:SetHeight(46); em:SetPoint("LEFT", 6, -4)
	F.titulo:SetText("RAID ROLL  |cffece5d2Remix|r"); F.titulo:ClearAllPoints(); F.titulo:SetPoint("LEFT", 60, 0)
	F.estado = W.Texto(F.cab, 11, nil, 2); F.estado:SetPoint("CENTER")
	local v = W.Boton(F.cab, "Ventanita", 84, 20, function() ns.Dados:Alternar() end, "oro", "La ventana de dados y botín."); v:SetPoint("RIGHT", -34, 0)
	local lat = CreateFrame("Frame", nil, F); lat:SetPoint("TOPLEFT", 1, -34); lat:SetPoint("BOTTOMLEFT", 1, 1); lat:SetWidth(162)
	local bg = W.Tex(lat, "BACKGROUND", C.hondo, 0.75); bg:SetAllPoints()
	local ra = W.Tex(lat, "ARTWORK", C.borde); ra:SetWidth(1); ra:SetPoint("TOPRIGHT"); ra:SetPoint("BOTTOMRIGHT")
	local logo = lat:CreateTexture(nil, "ARTWORK"); logo:SetTexture(ns.MEDIA .. "logo"); logo:SetWidth(112); logo:SetHeight(112); logo:SetPoint("BOTTOM", 0, 2)
	F.menu = {}
	local y = -18
	for _, m in ipairs(MENU) do
		if not m[2] then
			y = y - 8
			local t = W.Texto(lat, 10, C.tenue); t:SetPoint("TOPLEFT", 14, y); t:SetText(m[1]); y = y - 16
		else
			local b = CreateFrame("Button", nil, lat); b:SetPoint("TOPLEFT", 1, y); b:SetWidth(160); b:SetHeight(28)
			b.sel = CreateFrame("Frame", nil, b); b.sel:SetAllPoints(); b.sel:SetFrameLevel(b:GetFrameLevel())
			local s = W.Tex(b.sel, "BACKGROUND", C.laton, 0.16); s:SetAllPoints()
			local l = W.Tex(b.sel, "ARTWORK", C.laton); l:SetWidth(3); l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT")
			local hl = W.Tex(b, "HIGHLIGHT", C.laton, 0.08); hl:SetAllPoints()
			local ic = W.Icono(b, 20); ic:SetTexture("Interface\\Icons\\" .. m[2]); ic:SetPoint("LEFT", 14, 0)
			b.t = W.Texto(b, 12); b.t:SetPoint("LEFT", 42, 0); b.t:SetText(UI.Paginas[m[1]].titulo)
			b.n = W.Texto(b, 11, C.naranja, 2); b.n:SetPoint("RIGHT", -10, 0)
			b:SetScript("OnClick", function() UI.Pie(""); Ir(m[1]) end)
			F.menu[m[1]] = b
			y = y - 28.5
		end
	end
	F.h = W.Texto(F, 19, C.laton, 3); F.h:SetPoint("TOPLEFT", 178, -43)
	F.sub = W.Texto(F, 12, C.tenue, 2); F.sub:SetPoint("TOPLEFT", 178, -66)
	F.pie = W.Texto(F, 11, C.tenue, 2); F.pie:SetPoint("BOTTOMLEFT", 178, 12)
	local de = W.Texto(F, 10, C.tenue, 2); de:SetPoint("BOTTOMRIGHT", -14, 12); de:SetText("v" .. ns.VERSION .. " · " .. ns.DEDICATORIA)
	local ac = 0
	F:SetScript("OnUpdate", function(_, el)
		ac = ac + el
		if ac > 5 then ac = 0; if actual == "comercio" or actual == "registro" then ns.RefrescarVentana() end end
	end)
	F:SetScript("OnShow", function() ns.RefrescarVentana() end)
end

function ns.RefrescarVentana()
	if not F or not F:IsShown() or not actual then return end
	local d = UI.Paginas[actual]
	UI.Actualizar(d.marco); d.pintar(d.marco)
	local n = 0
	for _, it in ipairs(ns.Tiradas.objetos) do if it.estado == "pendiente" then n = n + 1 end end
	F.menu.mesa.n:SetText(n > 0 and n or "")
	n = 0; for _, s in ipairs(ns.Consejo.sesiones) do if not s.cerrada then n = n + 1 end end
	F.menu.consejo.n:SetText(n > 0 and n or "")
	n = ns.Fallos:PendingCount(); F.menu.fallos.n:SetText(n > 0 and n or "")
	n = 0; for _, e in ipairs(ns.Comercio.lista) do if e.para then n = n + 1 end end
	F.menu.comercio.n:SetText(n > 0 and n or "")
	F.estado:SetText((not ns.EnGrupo() and (H.tenue .. "Sin grupo|r") or ns.Mando() and (H.verde .. "Repartes tú|r") or ("Reparte " .. (ns.Fallos:Authority() or "?"))) .. H.tenue .. " · " .. ns.Reparto:Datos().largo .. "|r")
end
function ns.Abrir(clave)
	if not F then Crear() end
	F:Show()
	Ir(clave or actual or ns.db.pagina or "mesa")
end
function ns.Alternar(clave) if F and F:IsShown() and (not clave or clave == actual) then F:Hide() else ns.Abrir(clave) end end
