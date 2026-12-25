--[[ Raid Roll Remix - Motor/GDKP.lua
     GDKP: los objetos se subastan por oro, el oro va a un bote y al final el bote se reparte.

     Subasta: puja mínima, subida mínima y duración; si alguien puja en los últimos segundos se alarga
     (anti-francotirador). Se puja escribiendo la cantidad en el chat de banda o susurrándola («500», «1.5k»,
     «puja 800»), o con la ventanita de la banda. Gana la puja más alta.
     Cobros: cada venta queda «debe» hasta que el ganador te pasa el oro por comercio (se detecta solo y
     admite pagos parciales). Reparto: bote = ventas + ajustes (multas, gastos...); se quitan los cortes
     (organizador, tanques, sanadores, bonos) y el resto se divide entre los participantes. Opcional: cada
     punto de fallo quita un porcentaje de la parte de ese jugador y se reparte entre los demás.
     Los pagos del reparto también se detectan al comerciar.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local G = {}
ns.GDKP = G
local format, floor, max, min = string.format, math.floor, math.max, math.min

G.DEFAULTS = {
	minPuja = 500, subida = 100, duracion = 30, antiSnipe = 10, canal = "RAID_WARNING",
	aceptarSusurros = true, avisarBajas = true, soloBanda = true,
	organizadorPct = 5, tanquesPct = 0, sanadoresPct = 0, multaPct = 0,   -- multaPct = % de su parte por cada punto de fallo
	organizador = "",
}

function G:Cfg()
	local d = ns.db
	d.gdkp = d.gdkp or {}
	local g = d.gdkp
	g.cfg = g.cfg or {}
	for k, v in pairs(G.DEFAULTS) do if g.cfg[k] == nil then g.cfg[k] = v end end
	g.sesiones = g.sesiones or {}
	return g.cfg
end
local function DB() G:Cfg(); return ns.db.gdkp end

-- ---------------------------------------------------------------- sesiones

function G:Nueva(titulo)
	local s = { id = tostring(time()), inicio = time(), titulo = titulo or (date("%d/%m") .. " GDKP"), ventas = {}, ajustes = {},
		participantes = {}, bonos = {}, pagos = {} }
	table.insert(DB().sesiones, 1, s)
	while #DB().sesiones > 20 do table.remove(DB().sesiones) end
	DB().actual = s.id
	G:Unir()
	ns.Refrescar()
	return s
end

function G:Actual()
	local d = DB()
	for _, s in ipairs(d.sesiones) do if s.id == d.actual then return s end end
	return G:Nueva()
end

function G:Organizador()
	local o = ns.Trim(G:Cfg().organizador)
	return o ~= "" and o or ns.Me()
end

-- Añade a los participantes a todos los de la banda (los roles de tanque se detectan solos)
function G:Unir(forzar)
	local s = DB().actual and G:Actual()
	if not s then return end
	for nombre, r in pairs(ns.Plantilla()) do
		local p = s.participantes[nombre]
		if not p then
			s.participantes[nombre] = { clase = r.clase, rol = (ns.Fallos and ns.Fallos:IsTank(nombre)) and "tanque" or "dps", dentro = true }
		elseif p.dentro == nil or forzar then p.dentro = true end
	end
end

-- ---------------------------------------------------------------- dinero

function G.Oro(n)
	n = floor((n or 0) + 0.5)
	local s = tostring(math.abs(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
	return (n < 0 and "-" or "") .. out .. " g"
end

-- «500», «500g», «1.5k», «2k», «puja 800», «bid 1200» -> número de oro
function G.LeerPuja(msg)
	local t = ns.Trim((msg or ""):lower()):gsub("^puja%s+", ""):gsub("^bid%s+", ""):gsub("^p%s+", "")
	local n, k = t:match("^(%d+[%.,]?%d*)%s*(k?)%s*g?%s*o?r?o?$")
	if not n then return nil end
	n = tonumber((n:gsub(",", ".")))
	if not n then return nil end
	if k == "k" then n = n * 1000 end
	n = floor(n)
	return n > 0 and n or nil
end

-- ---------------------------------------------------------------- subastas

local sub          -- subasta en curso: { it, link, min, subida, fin, pujas = { {nombre, oro, t} }, top }
G.reloj = CreateFrame("Frame")
G.reloj:Hide()

function G:Subasta() return sub end

function G:Minimo()
	if not sub then return 0 end
	if sub.top then return sub.top.oro + sub.subida end
	return sub.min
end

function G:Empezar(it, minimo, subida, duracion)
	if not it then return end
	if sub then ns.Print("ya hay una subasta en marcha: termínala antes.") return end
	if ns.Tiradas:Activa() and not ns.Tiradas:Activa().pasivo then ns.Print("hay una tirada en marcha: termínala antes.") return end
	if it.consejo then ns.Print("ese objeto está en el consejo: anúlalo allí antes.") return end
	ns.Tiradas:Separar(it, 1)          -- de varias copias se subasta una
	it.ganadores, it.ganador, it.hoja, it.entregados = nil, nil, nil, {}
	local c = G:Cfg()
	G:Actual(); G:Unir()
	sub = { it = it, link = it.link, min = minimo or c.minPuja, subida = subida or c.subida, duracion = duracion or c.duracion,
		pujas = {} }
	sub.fin = GetTime() + sub.duracion
	it.estado = "tirando"
	it.subasta = true
	ns.Decir(format("{rt7} Subasta GDKP: %s · mínimo %s · sube de %s · %d s {rt7}", it.link, G.Oro(sub.min), G.Oro(sub.subida), sub.duracion), c.canal)
	ns.Decir("Pujad escribiendo la cantidad en banda (p. ej. «" .. sub.min .. "» o «1.5k»)" .. (c.aceptarSusurros and (" o susurrándomela a " .. ns.Me()) or "") .. ".", "RAID")
	if ns.Red then ns.Red:SubastaInicio(sub) end
	G.reloj:Show()
	ns.Refrescar()
end

function G:Pujar(nombre, oro, origen)
	if not sub or not nombre or not oro then return false end
	local c = G:Cfg()
	if c.soloBanda and ns.EnGrupo() and not ns.Plantilla()[nombre] then return false end
	local need = G:Minimo()
	if oro < need then
		if c.avisarBajas and nombre ~= ns.Me() then
			SendChatMessage(format("[GDKP] La puja mínima ahora es %s.", G.Oro(need)), "WHISPER", nil, nombre)
		end
		return false
	end
	if sub.top and sub.top.nombre == nombre and oro <= sub.top.oro then return false end
	sub.top = { nombre = nombre, oro = oro, t = GetTime() }
	table.insert(sub.pujas, 1, sub.top)
	local resta = sub.fin - GetTime()
	if resta < c.antiSnipe then sub.fin = GetTime() + c.antiSnipe end
	ns.Decir(format("%s puja %s por %s%s", nombre, G.Oro(oro), sub.link,
		resta < c.antiSnipe and (" · +" .. c.antiSnipe .. " s") or ""), "RAID")
	if ns.Red then ns.Red:SubastaPuja(sub) end
	ns.Refrescar()
	return true
end

function G:Terminar(cancelar)
	if not sub then return end
	local s, c = sub, G:Cfg()
	sub = nil
	G.reloj:Hide()
	local it = s.it
	if cancelar then
		it.estado, it.subasta = "pendiente", nil
		ns.Decir("Subasta de " .. s.link .. " cancelada.", "RAID")
	elseif s.top then
		local ses = G:Actual()
		table.insert(ses.ventas, { link = s.link, id = it.id, ganador = s.top.nombre, oro = s.top.oro, pagado = 0, t = time(), fuente = it.fuente })
		G:Unir()
		it.ganador, it.ganFinal, it.ganBase, it.ganDesc = s.top.nombre, s.top.oro, s.top.oro, 0
		it.ganCat, it.ganCatClave = "GDKP " .. G.Oro(s.top.oro), "GDKP"
		it.estado = "terminado"
		ns.Tiradas:Guardar(it)
		ns.Decir(format(">>> %s gana %s por %s. Pásale el oro a %s. Bote: %s <<<", s.top.nombre, s.link, G.Oro(s.top.oro),
			G:Organizador(), G.Oro(G:Bote())), c.canal)
	else
		it.estado, it.subasta = "pendiente", nil
		ns.Decir("Nadie ha pujado por " .. s.link .. ".", "RAID")
	end
	if ns.Red then ns.Red:SubastaFin(s) end
	ns.Refrescar()
end

G.reloj:SetScript("OnUpdate", function(self)
	if not sub then self:Hide() return end
	local resta = sub.fin - GetTime()
	local s = math.ceil(resta)
	if s <= 5 and s >= 1 and sub.dicho ~= s then
		sub.dicho = s
		ns.Decir(tostring(s) .. (sub.top and (" · " .. sub.top.nombre .. " " .. G.Oro(sub.top.oro)) or ""), "RAID")
	end
	if resta <= 0 then G:Terminar() end
	if ns.ActualizarSubasta then ns.ActualizarSubasta(resta) end
end)

-- pujas por chat
local function AlChat(evento, msg, autor)
	if not sub or not autor then return end
	if evento == "CHAT_MSG_WHISPER" and not G:Cfg().aceptarSusurros then return end
	local oro = G.LeerPuja(msg)
	if oro then G:Pujar(autor, oro, evento) end
end
for _, e in ipairs({ "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_WHISPER" }) do
	ns.On(e, AlChat)
end

-- ---------------------------------------------------------------- cuentas

function G:Bote(s)
	s = s or G:Actual()
	local t = 0
	for _, v in ipairs(s.ventas) do t = t + (v.oro or 0) end
	for _, a in ipairs(s.ajustes) do t = t + (a.oro or 0) end
	return t
end

function G:Cobrado(s)
	s = s or G:Actual()
	local t = 0
	for _, v in ipairs(s.ventas) do t = t + min(v.pagado or 0, v.oro or 0) end
	return t
end

-- Lo que debe cada ganador
function G:Deudas(s)
	s = s or G:Actual()
	local d = {}
	for _, v in ipairs(s.ventas) do
		local f = (v.oro or 0) - (v.pagado or 0)
		if f > 0 then d[v.ganador] = (d[v.ganador] or 0) + f end
	end
	return d
end

-- Reparto: devuelve lista { nombre, rol, base, multa, extra, corte, total, pagado } y un resumen
function G:Reparto(s)
	s = s or G:Actual()
	local c = G:Cfg()
	local bote = G:Bote(s)
	local org = G:Organizador()
	local lista, por = {}, {}
	local tanques, sanadores = {}, {}
	for nombre, p in pairs(s.participantes) do
		if p.dentro ~= false then
			local e = { nombre = nombre, clase = p.clase, rol = p.rol or "dps", base = 0, multa = 0, extra = 0, corte = 0 }
			lista[#lista + 1] = e
			por[nombre] = e
			if e.rol == "tanque" then tanques[#tanques + 1] = e elseif e.rol == "sanador" then sanadores[#sanadores + 1] = e end
		end
	end
	local n = #lista
	local resumen = { bote = bote, n = n }
	if n == 0 or bote <= 0 then
		for _, e in ipairs(lista) do e.total = 0; e.pagado = s.pagos[e.nombre] or 0 end
		resumen.cortes, resumen.cada = 0, 0
		return lista, resumen
	end
	-- cortes
	local cortes = 0
	local function Corte(pct, destinos)
		if pct <= 0 or #destinos == 0 then return end
		local total = bote * pct / 100
		cortes = cortes + total
		for _, e in ipairs(destinos) do e.corte = e.corte + total / #destinos end
	end
	Corte(c.organizadorPct, por[org] and { por[org] } or {})
	if c.organizadorPct > 0 and not por[org] then resumen.sinOrg = true end
	Corte(c.tanquesPct, tanques)
	Corte(c.sanadoresPct, sanadores)
	for nombre, pct in pairs(s.bonos) do
		if por[nombre] and pct > 0 then Corte(pct, { por[nombre] }) end
	end
	local resto = max(0, bote - cortes)
	local cada = resto / n
	for _, e in ipairs(lista) do e.base = cada end
	-- multas por fallos: se quitan de su parte y se reparten entre los que no tienen multa
	if c.multaPct > 0 and ns.Fallos then
		local quitado, sin = 0, {}
		for _, e in ipairs(lista) do
			local pts = ns.Fallos:Penalty(e.nombre) or 0
			local pct = min(100, pts * c.multaPct)
			e.multa = cada * pct / 100
			e.pts = pts
			quitado = quitado + e.multa
			if e.multa == 0 then sin[#sin + 1] = e end
		end
		local destino = #sin > 0 and sin or lista
		for _, e in ipairs(destino) do e.extra = quitado / #destino end
		resumen.multas = quitado
	end
	for _, e in ipairs(lista) do
		e.total = floor(e.base - e.multa + e.extra + e.corte + 0.0001)
		e.pagado = s.pagos[e.nombre] or 0
	end
	table.sort(lista, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.nombre < b.nombre end)
	resumen.cortes, resumen.cada = cortes, cada
	return lista, resumen
end

function G:AnunciarBote()
	local s = G:Actual()
	local _, r = G:Reparto(s)
	local deudas, n, falta = G:Deudas(s), 0, 0
	for _, f in pairs(deudas) do n = n + 1; falta = falta + f end
	ns.Decir(format("[GDKP] Bote: %s · %d ventas · cobrado %s%s · %d participantes · unos %s cada uno",
		G.Oro(r.bote), #s.ventas, G.Oro(G:Cobrado(s)), n > 0 and (" · faltan " .. G.Oro(falta) .. " de " .. n .. " jugadores") or "",
		r.n, G.Oro(r.cada or 0)), "RAID")
end

function G:AnunciarDeudas()
	local d = G:Deudas()
	local hay = false
	for nombre, f in pairs(d) do
		hay = true
		ns.Decir(format("[GDKP] %s debe %s", nombre, G.Oro(f)), "RAID")
	end
	if not hay then ns.Decir("[GDKP] Todo cobrado.", "RAID") end
end

function G:AnunciarReparto()
	local lista, r = G:Reparto()
	ns.Decir(format("[GDKP] Reparto: bote %s · cortes %s · %d participantes", G.Oro(r.bote), G.Oro(r.cortes or 0), r.n), "RAID")
	local linea = "[GDKP] "
	for _, e in ipairs(lista) do
		local p = e.nombre .. " " .. G.Oro(e.total)
		if #linea + #p + 3 > 240 then ns.Decir(linea, "RAID"); linea = "[GDKP] " end
		linea = linea .. p .. " · "
	end
	if linea ~= "[GDKP] " then ns.Decir(linea, "RAID") end
end

function G:Exportar(s)
	s = s or G:Actual()
	local l = { "GDKP " .. (s.titulo or "") .. " · " .. date("%d/%m/%Y", s.inicio), "", "VENTAS" }
	for _, v in ipairs(s.ventas) do
		l[#l + 1] = format("%s · %s · %s%s", (v.link or ""):match("%[(.-)%]") or "?", v.ganador or "?", G.Oro(v.oro),
			(v.pagado or 0) >= (v.oro or 0) and "" or (" · debe " .. G.Oro(v.oro - (v.pagado or 0))))
	end
	if #s.ajustes > 0 then
		l[#l + 1] = ""; l[#l + 1] = "AJUSTES"
		for _, a in ipairs(s.ajustes) do l[#l + 1] = format("%s · %s", a.nota or "", G.Oro(a.oro)) end
	end
	local lista, r = G:Reparto(s)
	l[#l + 1] = ""; l[#l + 1] = format("BOTE %s · CORTES %s · %d PARTICIPANTES", G.Oro(r.bote), G.Oro(r.cortes or 0), r.n)
	for _, e in ipairs(lista) do
		l[#l + 1] = format("%s (%s) · %s%s", e.nombre, e.rol, G.Oro(e.total), e.pagado >= e.total and " · pagado" or (e.pagado > 0 and (" · pagado " .. G.Oro(e.pagado)) or ""))
	end
	return table.concat(l, "\n")
end

-- ---------------------------------------------------------------- quien gana y no paga: aviso, fallo y, al pagar, cumplido

function G:Pagado(v)
	if not v.fallo then return end
	ns.Fallos:Saldar(v.fallo, "ha pagado " .. G.Oro(v.oro))
	v.fallo = nil
end
local vigila, pasa = CreateFrame("Frame"), 0
vigila:SetScript("OnUpdate", function(_, el)
	pasa = pasa + el
	if pasa < 10 then return end
	pasa = 0
	if not ns.db or not ns.EnBanda() or not DB().actual or not ns.Mando() or G:Organizador() ~= ns.Me() then return end
	local FX = ns.Fallos
	if not FX:RuleOn("rep_gdkp") or not FX:Cfg().enabled then return end
	local plazo, banda = max(1, FX:Param(FX.RULE.rep_gdkp, "mins") or 15) * 60, ns.Plantilla()
	for _, v in ipairs(G:Actual().ventas) do
		local falta, lleva = (v.oro or 0) - (v.pagado or 0), time() - (v.t or 0)
		if falta > 0 and not v.fallo and v.ganador ~= ns.Me() and banda[v.ganador] and lleva < 6 * 3600 then
			if lleva >= plazo then
				local e = FX:Reparto(v.ganador, "rep_gdkp", "debe " .. G.Oro(falta) .. " por " .. ns.NombreDe(v.link))
				v.fallo = e and e.id
			elseif lleva >= plazo / 2 and not v.recordado then
				v.recordado = true
				SendChatMessage(format("[GDKP] Recuerda pagarme %s por %s. Te quedan %s antes de que cuente como fallo.", G.Oro(falta), v.link, ns.Tiempo(plazo - lleva)), "WHISPER", nil, v.ganador)
			end
		end
	end
end)

-- ---------------------------------------------------------------- comercio: cobros y pagos solos

local trato = {}
ns.On("TRADE_SHOW", function() wipe(trato); trato.con = UnitName("NPC") end)
ns.On("TRADE_MONEY_CHANGED", function()
	trato.recibo = floor((GetTargetTradeMoney() or 0) / 10000)
	trato.doy = floor((GetPlayerTradeMoney() or 0) / 10000)
end)
ns.On("TRADE_ACCEPT_UPDATE", function()
	trato.recibo = floor((GetTargetTradeMoney() or 0) / 10000)
	trato.doy = floor((GetPlayerTradeMoney() or 0) / 10000)
end)
ns.On("UI_INFO_MESSAGE", function(_, msg)
	if msg ~= ERR_TRADE_COMPLETE or not trato.con then return end
	local quien = trato.con
	local s = DB().actual and G:Actual()
	if not s then return end
	local cambio = false
	-- me paga lo que debe (de la venta más antigua a la más nueva)
	local recibo = trato.recibo or 0
	if recibo > 0 then
		for _, v in ipairs(s.ventas) do
			if v.ganador == quien and recibo > 0 then
				local falta = (v.oro or 0) - (v.pagado or 0)
				if falta > 0 then
					local pone = min(falta, recibo)
					v.pagado = (v.pagado or 0) + pone
					recibo = recibo - pone
					cambio = true
					if falta - pone <= 0 then G:Pagado(v) end
				end
			end
		end
		if cambio then ns.Print(format("cobrado a %s: %s.", quien, G.Oro((trato.recibo or 0) - recibo))) end
	end
	-- le pago su parte del reparto
	local doy = trato.doy or 0
	if doy > 0 and s.participantes[quien] then
		s.pagos[quien] = (s.pagos[quien] or 0) + doy
		if G:Cfg().multaPct > 0 and ns.Fallos:Penalty(quien) > 0 then ns.Fallos:Cumplir(quien, "descontado de su parte del bote") end
		ns.Print(format("pagado a %s: %s de su parte.", quien, G.Oro(doy)))
		cambio = true
	end
	wipe(trato)
	if cambio then ns.Refrescar() end
end)
ns.On("TRADE_CLOSED", function() ns.Despues(1, function() trato.con = nil end) end)
ns.On("RAID_ROSTER_UPDATE", function() if ns.db and DB().actual then G:Unir() end end)
