--[[ Raid Roll Remix 7 - Motor/Tiradas.lua
     Dos cosas distintas:
       · objetos: lo que hay encima de la mesa (del cadáver, del chat o a mano), con su cantidad.
       · hojas:   cada tirada, con todos sus dados. La ventanita pasa de una hoja a otra (Anterior / Siguiente), también las
                  de tiradas «sueltas» que nadie ha anunciado y las que lanza otro.
     Quién gana: mejor categoría > quien aún no ha ganado nada esta noche > resultado final más alto.
       resultado final = dado - descuento por fallos + racha (si se usa)
     Si caen varias copias del mismo objeto, una sola tirada reparte todas entre los primeros. Los empates que importan
     (los que deciden una copia) se resuelven con otra tirada solo entre los empatados.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local T = { objetos = {}, hojas = {}, n = 0 }
ns.Tiradas = T
local format, floor, min, max = string.format, math.floor, math.min, math.max

local activa, elegido          -- hoja en marcha · objeto elegido en la mesa
local orden = 0
local ICONO = "Interface\\Icons\\INV_Misc_QuestionMark"

local patronTirada
do
	local s = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
	s = s:gsub("([%(%)%.%-%+%[%]%^%$%?%*])", "%%%1")
	s = s:gsub("%%%d%%%$s", "(.+)"):gsub("%%%d%%%$d", "(%%d+)"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
	patronTirada = "^" .. s .. "$"
end

-- ---------------------------------------------------------------- categorías

function T:Categorias()
	local out = {}
	for _, c in ipairs(ns.db.categorias) do
		if c.activa then out[#out + 1] = { i = #out + 1, clave = c.clave, nombre = c.nombre, max = c.max } end
	end
	if #out == 0 then out[1] = { i = 1, clave = "MS", nombre = "Principal", max = 100 } end
	return out
end
local function NombreCat(clave)
	for _, c in ipairs(ns.db.categorias) do if c.clave == clave then return c.nombre end end
	return clave
end
local function CatDe(h, low, high)
	if low ~= 1 then return nil end
	if h.desempate then return high == 100 and h.desempate.cat or nil end
	for _, c in ipairs(h.cats) do if c.max == high then return c end end
end
function T:TextoCategorias()
	local t = {}
	for _, c in ipairs(self:Categorias()) do t[#t + 1] = "/roll " .. c.max .. " " .. c.nombre end
	return table.concat(t, " · ")
end

-- ---------------------------------------------------------------- quién puede usar el objeto

local TALLA = { WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4, HUNTER = 3, SHAMAN = 3, DRUID = 2, ROGUE = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
local cacheClases, lector = {}, nil
-- Tabla de clases que pueden usarlo, o nil si lo puede usar cualquiera (o no se sabe)
function T:ClasesDe(link)
	local id = ns.IdDe(link)
	if not id then return nil end
	if cacheClases[id] ~= nil then return cacheClases[id] or nil end
	local nombre, _, _, _, _, tipo, sub, _, lugar = GetItemInfo(link)
	if not nombre then return nil end
	local res
	-- «Clases: Paladín, Sacerdote» (fichas y conjuntos)
	if not lector then lector = CreateFrame("GameTooltip", "RaidRollRemixLector", nil, "GameTooltipTemplate") end
	lector:SetOwner(WorldFrame, "ANCHOR_NONE")
	lector:ClearLines()
	lector:SetHyperlink("item:" .. id)
	local pat = "^" .. (ITEM_CLASSES_ALLOWED or "Classes: %s"):gsub("%%s", "\1"):gsub("([%(%)%.%-%+%[%]%^%$%?%*])", "%%%1"):gsub("\1", "(.+)")
	for i = 2, lector:NumLines() do
		local fs = _G["RaidRollRemixLectorTextLeft" .. i]
		local lista = fs and (fs:GetText() or ""):match(pat)
		if lista then
			res = {}
			for _, tabla in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
				for clase, texto in pairs(tabla) do
					for trozo in lista:gmatch("[^,]+") do if ns.Trim(trozo) == texto then res[clase] = true end end
				end
			end
			if not next(res) then res = nil end
		end
	end
	lector:Hide()
	if not res and tipo == select(2, GetAuctionItemClasses()) and lugar ~= "INVTYPE_CLOAK" then
		local _, tela, cuero, malla, placas, escudos, tratados, idolos, totems, sellos = GetAuctionItemSubClasses(2)
		local talla = sub == placas and 4 or sub == malla and 3 or sub == cuero and 2 or nil
		if talla then
			res = {}
			for clase, t in pairs(TALLA) do if t >= talla then res[clase] = true end end
		elseif sub == escudos then res = { WARRIOR = true, PALADIN = true, SHAMAN = true }
		elseif sub == tratados then res = { PALADIN = true } elseif sub == idolos then res = { DRUID = true }
		elseif sub == totems then res = { SHAMAN = true } elseif sellos and sub == sellos then res = { DEATHKNIGHT = true } end
	end
	cacheClases[id] = res or false
	return res
end
function T:TextoClases(link)
	local c = self:ClasesDe(link)
	if not c then return nil end
	local t = {}
	for clase in pairs(c) do t[#t + 1] = ns.Color((LOCALIZED_CLASS_NAMES_MALE or {})[clase] or clase, clase) end
	table.sort(t)
	return table.concat(t, ", ")
end

-- ---------------------------------------------------------------- objetos

function T:Anadir(link, fuente, o)
	if not link then return end
	o = o or {}
	for _, it in ipairs(self.objetos) do
		if it.link == link and it.fuente == fuente and time() - it.anadido < 180 and it.estado ~= "entregado" then
			if o.cantidad and it.estado == "pendiente" then it.cantidad = max(it.cantidad or 1, o.cantidad) end
			return it
		end
	end
	local nombre, _, calidad, nivel, _, _, _, _, _, icono = GetItemInfo(link)
	self.uid = (self.uid or 0) + 1
	local it = { uid = self.uid, link = link, id = ns.IdDe(link), nombre = nombre or ns.NombreDe(link), calidad = calidad or 4, nivel = nivel,
		icono = icono or ICONO, fuente = fuente or "?", estado = "pendiente", anadido = time(), cantidad = max(1, min(25, o.cantidad or 1)),
		pasivo = o.pasivo, de = o.de, sinReserva = o.sinReserva, entregados = {} }
	table.insert(self.objetos, it)
	if not elegido or elegido.estado == "entregado" then elegido = it end
	ns.Refrescar()
	return it
end
-- Lo que sobra de un objeto con varias copias pasa a ser otro objeto de la mesa
function T:Separar(it, deja, sinReserva)
	local resto = (it.cantidad or 1) - deja
	if resto < 1 then return end
	it.cantidad = deja
	self.uid = (self.uid or 0) + 1
	local n = { uid = self.uid, link = it.link, id = it.id, nombre = it.nombre, calidad = it.calidad, nivel = it.nivel, icono = it.icono, fuente = it.fuente,
		estado = "pendiente", anadido = time(), cantidad = resto, sinReserva = sinReserva or it.sinReserva, entregados = {} }
	for i, x in ipairs(self.objetos) do if x == it then table.insert(self.objetos, i + 1, n); return n end end
	table.insert(self.objetos, n)
	return n
end

function T:Elegido() return elegido end
function T:Activa() return activa and activa.estado == "tirando" and activa or nil end
function T:Elegir(it) elegido = it; if it and it.hoja then T.vista = it.hoja end; ns.Refrescar() end
function T:Quitar(it)
	if activa and activa.it == it and activa.estado == "tirando" and not activa.pasivo then self:Anular(activa) end
	local s = it.consejo and ns.Consejo:DeObjeto(it)
	if s then ns.Consejo:Anular(s) end
	for i, x in ipairs(self.objetos) do if x == it then table.remove(self.objetos, i) break end end
	if elegido == it then elegido = self.objetos[1] end
	ns.Refrescar()
end
function T:Limpiar(todo)
	for i = #self.objetos, 1, -1 do
		local it = self.objetos[i]
		if it.estado ~= "tirando" and (todo or it.estado ~= "pendiente") then
			table.remove(self.objetos, i)
			if elegido == it then elegido = nil end
		end
	end
	elegido = elegido or self.objetos[1]
	ns.Refrescar()
end

function T:MostrarBotin()
	local n = 0
	for _, it in ipairs(self.objetos) do
		if it.estado == "pendiente" then
			n = n + 1
			local res = it.sinReserva and {} or ns.Reservas:De(it.id)
			ns.Decir(n .. ". " .. it.link .. (it.cantidad > 1 and (" x" .. it.cantidad) or "") .. (#res > 0 and ("  (reservado: " .. table.concat(res, ", ") .. ")") or ""), "RAID")
		end
	end
	if n == 0 then ns.Print("no hay objetos pendientes en la mesa.") end
end

-- Explica el reparto a la banda con los ajustes de verdad: nadie puede decir que no lo sabía
function T:DecirReglas()
	local d, l, modo = ns.db, {}, ns.Reparto:Modo()
	if modo == "gdkp" then
		local c = ns.GDKP:Cfg()
		ns.Decir("[Reparto] GDKP: cada objeto se subasta por oro. Puja mínima " .. ns.GDKP.Oro(c.minPuja) .. ", se sube de " .. ns.GDKP.Oro(c.subida) .. " en " .. ns.GDKP.Oro(c.subida) .. ".", "RAID")
		ns.Decir("· Paga a " .. ns.GDKP:Organizador() .. "; el bote se reparte al final" .. (c.multaPct > 0 and (" y cada punto de fallo quita un " .. c.multaPct .. "% de la parte.") or "."), "RAID")
		return
	elseif modo == "consejo" then
		local v = {}
		for n in pairs(ns.Consejo:Miembros()) do v[#v + 1] = n end
		table.sort(v)
		ns.Decir("[Reparto] Consejo: decid qué pedís (BiS, Principal, Secundaria, Codicia o Paso) y el consejo vota. Tenéis " .. d.consejo.duracion .. " s.", "RAID")
		ns.DecirLista("· Votan: ", v, "RAID")
		return
	end
	if d.modo == "rondas" then l[1] = "Se tira primero por Principal y, si nadie quiere, por Secundaria (siempre /roll 100)."
	else l[1] = "Una sola tirada por objeto: " .. self:TextoCategorias() .. ". Manda la categoría y luego el dado." end
	l[#l + 1] = "Tenéis " .. d.duracion .. " s. Solo cuenta el primer dado" .. (d.desempateAuto and "; los empates se repiten solo entre los empatados." or ".")
	if d.prioridadNoGanadores then l[#l + 1] = "Quien ya ganó algo de Principal esta noche va detrás de quien aún no tiene nada." end
	if d.aplicarDescuentos and ns.Fallos:Cuentan() then l[#l + 1] = "Los fallos en los jefes descuentan puntos del dado." end
	if d.suerte.activa then l[#l + 1] = format("Racha: cada Principal que pierdes suma +%d al siguiente (tope +%d); al ganar vuelve a cero.", d.suerte.paso, d.suerte.tope) end
	if modo == "reservas" and #ns.Reservas:Lista() > 0 then
		l[#l + 1] = "Hay reservas" .. (d.reservas.exclusivas and ": lo reservado solo lo tiran quienes lo reservaron" or "") .. (d.reservas.unicoGana and "; si es uno solo, se lo lleva." or ".")
	end
	for i, x in ipairs(l) do ns.Decir((i == 1 and "[Reparto] " or "· ") .. x, "RAID") end
end

-- ---------------------------------------------------------------- descuentos, racha y ganados

function T:Ganados(nombre, soloMS)
	local desde, n = time() - (ns.db.horasNoche or 6) * 3600, 0
	for _, h in ipairs(ns.db.historial) do
		if h.t < desde then break end
		if h.ganador == nombre and (not soloMS or h.cat == "MS") then n = n + 1 end
	end
	return n
end
function T:Descuento(nombre)
	if not ns.db.aplicarDescuentos then return 0 end
	return ns.Fallos:Penalty(nombre) or 0
end
function T:Racha(nombre)
	local s = ns.db.suerte
	return s.activa and min(s.tope, s.puntos[nombre] or 0) or 0
end

-- ---------------------------------------------------------------- resultados de una hoja

local function Igual(a, b) return a.catI == b.catI and a.yaGano == b.yaGano and a.final == b.final end

-- lista ordenada · los que ganan seguro · los empatados que se juegan las copias que quedan
function T:Resultados(h)
	local lista, banda, d = {}, ns.Plantilla(), ns.db
	local des = h.desempate
	local mio = not h.pasivo and not h.libre
	local reservas
	if h.reservado then reservas = {}; for _, n in ipairs(h.reservado) do reservas[n] = true end end
	for nombre, r in pairs(des and des.tiradas or h.tiradas) do
		local b = banda[nombre]
		local e = { nombre = nombre, roll = r.roll, low = r.low, high = r.high, veces = r.veces or 1, orden = r.orden or 0,
			grupo = b and b.grupo or r.grupo, clase = b and b.clase or r.clase }
		local cat = CatDe(h, r.low, r.high)
		e.cat, e.catI = cat, cat and cat.i or 99
		e.desc = (des or h.tipo == "raid" or (h.pasivo and not h.sid)) and 0 or T:Descuento(nombre)
		e.racha = (mio and not des and h.tipo ~= "raid" and cat and cat.clave == "MS") and T:Racha(nombre) or 0
		e.final = e.roll - e.desc + e.racha
		e.yaGano = (mio and not des and not h.tipo and d.prioridadNoGanadores and cat and cat.clave == "MS" and T:Ganados(nombre, true) > 0) or false
		if h.fuera[nombre] then e.motivo = "apartado"
		elseif r.tarde then e.motivo = "llegó tarde"
		elseif d.soloBanda and ns.EnGrupo() and not b and h.estado ~= "terminada" then e.motivo = "fuera de la banda"
		elseif des and not des.nombres[nombre] then e.motivo = "no estaba empatado"
		elseif not cat then e.motivo = "rango " .. r.low .. "-" .. r.high
		elseif reservas and d.reservas.exclusivas and not reservas[nombre] then e.motivo = "no lo reservó" end
		if h.clases and e.clase and not h.clases[e.clase] and d.validarClase ~= "no" then
			e.aviso = "su clase no lo usa"
			if d.validarClase == "excluir" and not e.motivo then e.motivo = e.aviso end
		end
		e.valida = e.motivo == nil
		lista[#lista + 1] = e
	end
	table.sort(lista, function(a, b)
		if a.valida ~= b.valida then return a.valida end
		if a.catI ~= b.catI then return a.catI < b.catI end
		if a.yaGano ~= b.yaGano then return not a.yaGano end
		if a.final ~= b.final then return a.final > b.final end
		if a.orden ~= b.orden then return a.orden < b.orden end
		return a.nombre < b.nombre
	end)
	local plazas = des and des.plazas or h.plazas or 1
	local seguros, empate, i = {}, {}, 1
	while lista[i] and lista[i].valida and #seguros < plazas do
		local j = i
		while lista[j + 1] and lista[j + 1].valida and Igual(lista[i], lista[j + 1]) do j = j + 1 end
		local cabe = #seguros + (j - i + 1) <= plazas
		for k = i, j do table.insert(cabe and seguros or empate, lista[k]) end
		if not cabe then break end
		i = j + 1
	end
	return lista, seguros, empate
end

-- Los que pueden tirar y aún no han dicho nada
function T:Faltan(h)
	h = h or activa
	local out, total = {}, 0
	if not h or h.estado ~= "tirando" then return out, 0 end
	local pueden = h.desempate and h.desempate.nombres
	if not pueden and h.reservado then pueden = {}; for _, n in ipairs(h.reservado) do pueden[n] = true end end
	local dados = h.desempate and h.desempate.tiradas or h.tiradas
	for n, b in pairs(ns.Plantilla()) do
		if b.linea and (not pueden or pueden[n]) then
			total = total + 1
			if not dados[n] and not h.pasan[n] then out[#out + 1] = n end
		end
	end
	table.sort(out)
	return out, total
end
function T:DecirFaltan()
	local f = self:Faltan()
	if not self:Activa() then ns.Print("no hay ninguna tirada en marcha.") return end
	if #f == 0 then ns.Decir("Ya han contestado todos.", "RAID") return end
	ns.DecirLista("Faltan por tirar o pasar: ", f, "RAID")
end

-- ---------------------------------------------------------------- hojas

local reloj = CreateFrame("Frame")
reloj:Hide()

local function NuevaHoja(t)
	T.n = T.n + 1
	t.n, t.t, t.tiradas, t.pasan, t.fuera, t.ganadores = T.n, time(), t.tiradas or {}, {}, {}, t.ganadores or {}
	t.plazas = t.plazas or 1
	t.estado = t.estado or "tirando"
	local ultima = T.hojas[#T.hojas]
	table.insert(T.hojas, t)
	while #T.hojas > 80 do table.remove(T.hojas, 1) end
	-- la ventanita salta a la nueva solo si estaba mirando la última
	if not T.vista or T.vista == ultima or not t.libre then T.vista = t end
	if t.it then t.it.hoja = t end
	return t
end
function T:Vista() return self.vista or self.hojas[#self.hojas] end
function T:Mover(paso)
	local v = self:Vista()
	for i, h in ipairs(self.hojas) do if h == v then self.vista = self.hojas[max(1, min(#self.hojas, i + paso))] break end end
	ns.Refrescar()
end
function T:Posicion()
	local v = self:Vista()
	for i, h in ipairs(self.hojas) do if h == v then return i, #self.hojas end end
	return 0, #self.hojas
end
-- Hoja en blanco para recoger dados que nadie ha anunciado
function T:HojaLibre()
	local a = self:Activa()
	if a and not a.pasivo then ns.Print("hay una tirada en marcha.") return end
	local h = NuevaHoja({ libre = true, estado = "libre", cats = self:Categorias(), nombre = "Tirada n.º " .. (T.n + 1) })
	h.ult = GetTime()
	T.vista = h
	ns.Refrescar()
	return h
end

-- ---------------------------------------------------------------- empezar

local function TextoGanador(h, g)
	local cat = g.cat and (" (" .. g.cat .. ")") or ""
	local calc = {}
	if (g.desc or 0) > 0 then calc[#calc + 1] = "- " .. g.desc .. " por fallos" end
	if (g.racha or 0) > 0 then calc[#calc + 1] = "+ " .. g.racha .. " de racha" end
	if g.clave == "RES" then return format(">>> %s se lleva %s: lo reservó <<<", g.nombre, h.link) end
	return format(">>> %s gana %s%s con %d%s <<<", g.nombre, h.link or h.nombre, cat, g.final or 0,
		#calc > 0 and (" (" .. (g.base or 0) .. " " .. table.concat(calc, " ") .. ")") or "")
end

function T:Guardar(it, g)
	g = g or { nombre = it.ganador, final = it.ganFinal, base = it.ganBase, desc = it.ganDesc, cat = it.ganCat, clave = it.ganCatClave }
	if not g.nombre then return end
	ns.Registro:OnWin(it.link, g.nombre)
	-- sin dados no se le ha restado nada: su descuento sigue sin cumplir
	if ns.Fallos:Cuentan() and (g.clave == "RR" or g.clave == "RES" or (g.clave == "MANO" and not it.consejoDado)) then ns.Fallos:Incumplir(g.nombre, "se llevó " .. ns.NombreDe(it.link) .. " sin que se le restara") end
	ns.Fallos:OnWin(g.nombre)
	local acta
	if it.hoja then
		local l = {}
		for i, e in ipairs((self:Resultados({ tiradas = it.hoja.tiradas, cats = it.hoja.cats, fuera = it.hoja.fuera, plazas = 1, pasivo = true, estado = "terminada" }))) do
			if i > 12 then break end
			l[#l + 1] = e.nombre .. " " .. e.roll .. (e.cat and ("/" .. e.cat.max) or ("/" .. e.high))
		end
		acta = #l > 0 and table.concat(l, ", ") or nil
	end
	local h = { link = it.link, ganador = g.nombre, tirada = g.final, base = g.base, desc = g.desc, racha = g.racha, cat = g.clave == "RES" and "MS" or g.clave,
		catNombre = g.cat, fuente = it.fuente, t = time(), reservado = g.clave == "RES" or (it.hoja and it.hoja.reservado and true) or nil, acta = acta }
	table.insert(ns.db.historial, 1, h)
	while #ns.db.historial > 500 do table.remove(ns.db.historial) end
	ns.Avisar("GANA", { link = it.link, id = it.id, ganador = g.nombre, tirada = g.final, catNombre = g.cat, reservado = h.reservado })
	if ns.Comercio then ns.Comercio:Mirar(1) end
end

local function Reflejar(it, h)       -- los campos que leen GDKP, la ventana y las listas
	local g = h.ganadores[1]
	it.ganadores = h.ganadores
	it.ganador, it.ganFinal, it.ganBase, it.ganDesc, it.ganCat, it.ganCatClave = nil, nil, nil, nil, nil, nil
	if g then it.ganador, it.ganFinal, it.ganBase, it.ganDesc, it.ganCat, it.ganCatClave = g.nombre, g.final, g.base, g.desc, g.cat, g.clave end
end

function T:Empezar(it, cat)
	if not it then return end
	if ns.GDKP:Subasta() then ns.Print("hay una subasta en marcha: termínala antes.") return end
	if it.consejo then ns.Print("ese objeto está en el consejo: anúlalo allí antes.") return end
	if activa and activa.estado == "tirando" and not activa.pasivo then
		if activa.it == it and not cat then ns.Print("ya se está tirando por ese objeto.") return end
		self:Terminar(activa, true)
	end
	if activa and activa.pasivo then activa.estado = "terminada" end
	local d = ns.db
	elegido = it
	it.pasivo, it.ganadores, it.ganador, it.subasta, it.entregados = nil, nil, nil, nil, {}
	it.cantidad = it.cantidad or 1
	-- reservas de los que están
	local presentes = ns.Reservas:Presentes(it)
	if #presentes > 0 and #presentes <= it.cantidad and d.reservas.unicoGana then
		local resto = self:Separar(it, #presentes, true)
		local h = NuevaHoja({ it = it, link = it.link, nombre = it.nombre, icono = it.icono, cats = self:Categorias(), plazas = it.cantidad, estado = "terminada", tipo = "reserva" })
		for _, n in ipairs(presentes) do h.ganadores[#h.ganadores + 1] = { nombre = n, final = 0, base = 0, desc = 0, cat = "reserva", clave = "RES" } end
		Reflejar(it, h)
		it.estado = "terminado"
		for _, g in ipairs(h.ganadores) do ns.Decir(TextoGanador(h, g)); self:Guardar(it, g) end
		if resto then ns.Print("queda x" .. resto.cantidad .. " de " .. it.link .. " para tirada abierta.") end
		ns.Refrescar()
		return
	end
	local exclusiva = #presentes > 0 and d.reservas.exclusivas
	local ronda = d.modo == "rondas"
	local cats = self:Categorias()
	if exclusiva then cats = { { i = 1, clave = "MS", nombre = "Reserva", max = 100 } }
	elseif ronda or cat then cat = cat or "MS"; cats = { { i = 1, clave = cat, nombre = NombreCat(cat), max = 100 } } end
	local h = NuevaHoja({ it = it, link = it.link, nombre = it.nombre, icono = it.icono, cats = cats, plazas = it.cantidad, ronda = ronda and not exclusiva and cat or nil,
		reservado = exclusiva and presentes or nil, clases = self:ClasesDe(it.link), duracion = d.duracion, fin = GetTime() + d.duracion })
	activa = h
	it.estado = "tirando"
	local extra, copias = "", it.cantidad > 1 and (" x" .. it.cantidad) or ""
	if d.aplicarDescuentos then for _, t in ipairs(ns.Fallos:Totals()) do if t.pts > 0 and ns.Fallos:Cuentan() then extra = " · con descuentos por fallos" break end end end
	if exclusiva then
		ns.Decir(format("{rt1} %s%s reservado: solo tiran %s (/roll 100) · %d s%s {rt1}", it.link, copias, table.concat(presentes, ", "):sub(1, 110), d.duracion, extra))
	elseif cat then
		ns.Decir(format("{rt1} Tirad por %s%s · %s (/roll 100) · %d s%s {rt1}", it.link, copias, cats[1].nombre, d.duracion, extra))
	else
		ns.Decir(format("{rt1} Tirad por %s%s · %d s%s {rt1}", it.link, copias, d.duracion, extra))
		ns.Decir(self:TextoCategorias(), "RAID")
	end
	ns.Red:Inicio(h)
	if ns.Dados then ns.Dados:AlEmpezar(h) end
	reloj:Show()
	ns.Refrescar()
end

function T:Alargar(seg)
	local h = self:Activa()
	if not h or h.pasivo then ns.Print("no hay ninguna tirada tuya en marcha.") return end
	h.fin = h.fin + seg
	h.duracion = max(h.duracion, h.fin - GetTime())
	h.dicho, h.todos = nil, true
	ns.Decir("+" .. seg .. " s para tirar por " .. (h.link or h.nombre), "RAID")
	ns.Red:Inicio(h)
	ns.Refrescar()
end

function T:Anular(h)
	h = h or self:Activa()
	if not h or h.pasivo or h.estado ~= "tirando" then ns.Print("no hay ninguna tirada tuya en marcha.") return end
	h.estado, h.anulada = "terminada", true
	if h.it then h.it.estado = "pendiente" end
	ns.Decir("Tirada de " .. (h.link or h.nombre) .. " anulada.", "RAID")
	ns.Red:Fin(h)
	ns.Refrescar()
end

-- ---------------------------------------------------------------- terminar

local function Adjudicar(h, seguros)
	for _, e in ipairs(seguros) do
		local c = h.desempate and h.desempate.cat or e.cat
		h.ganadores[#h.ganadores + 1] = { nombre = e.nombre, final = e.final, base = e.roll, desc = e.desc, racha = e.racha, clase = e.clase,
			cat = c and (c.nombre .. (h.desempate and ", desempate" or "")), clave = c and c.clave }
	end
end

local function Desempatar(h, empate, plazas)
	local d, nombres, lista = ns.db, {}, {}
	local cat = h.desempate and h.desempate.cat or empate[1].cat
	for _, e in ipairs(empate) do nombres[e.nombre] = true; lista[#lista + 1] = e.nombre end
	h.desempate = { nombres = nombres, lista = lista, tiradas = {}, plazas = plazas, cat = cat }
	h.pasan, h.dicho, h.todos, h.mitad = {}, nil, nil, true
	h.duracion = d.duracionDesempate
	h.fin = GetTime() + d.duracionDesempate
	h.estado, activa = "tirando", h
	if h.it then h.it.estado = "tirando" end
	ns.Decir(format("Empate a %d entre %s: solo ellos repiten (/roll 100) · %d s", empate[1].final, table.concat(lista, ", "), d.duracionDesempate))
	ns.Red:Inicio(h)
	reloj:Show()
	ns.Refrescar()
end

local function Cerrar(h)
	local it = h.it
	h.estado, h.cerrada = "terminada", GetTime()
	if it then
		Reflejar(it, h)
		it.estado = "terminado"
	end
	-- a quien ha tirado con descuento se le ha restado: ha cumplido
	if not h.tipo then
		for nombre, r in pairs(h.tiradas) do
			local vale
			for _, x in ipairs(h.cats) do if r.low == 1 and x.max == r.high then vale = true end end
			if vale and not r.tarde and not h.fuera[nombre] and T:Descuento(nombre) > 0 then ns.Fallos:Cumplir(nombre, "restado al tirar por " .. (h.nombre or "?")) end
		end
	end
	for _, g in ipairs(h.ganadores) do
		if not g.dicho then
			g.dicho = true
			ns.Decir(TextoGanador(h, g))
			if it then T:Guardar(it, g) end
		end
	end
	-- racha: el que gana de Principal vuelve a cero y los demás que tiraron de Principal suben
	local s = ns.db.suerte
	if s.activa and not h.racha and #h.ganadores > 0 then
		h.racha = {}
		local gana = {}
		for _, g in ipairs(h.ganadores) do gana[g.nombre] = true end
		for nombre, r in pairs(h.tiradas) do
			local c
			for _, x in ipairs(h.cats) do if x.max == r.high and r.low == 1 then c = x end end
			if c and c.i == 1 and c.clave == "MS" and not h.fuera[nombre] then
				h.racha[nombre] = s.puntos[nombre] or 0
				s.puntos[nombre] = not gana[nombre] and min(s.tope, (s.puntos[nombre] or 0) + s.paso) or nil
			end
		end
	elseif s.activa then
		for _, g in ipairs(h.ganadores) do s.puntos[g.nombre] = nil end
	end
	ns.Extras:Apuntar(h)
	ns.Red:Fin(h)
	ns.Refrescar()
end

function T:Terminar(h, silencio)
	h = h or activa
	if not h or h.estado ~= "tirando" then if not silencio then ns.Print("no hay ninguna tirada en marcha.") end return end
	local _, seguros, empate = self:Resultados(h)
	if h.pasivo then
		h.estado, h.cerrada = "terminada", GetTime()
		if #h.ganadores == 0 then Adjudicar(h, seguros) end
		ns.Extras:Apuntar(h)
		ns.Refrescar()
		return
	end
	local plazas = (h.desempate and h.desempate.plazas or h.plazas) - #seguros
	Adjudicar(h, seguros)
	if #empate > 0 then
		if ns.db.desempateAuto and not silencio then Desempatar(h, empate, plazas) return end
		local n = {}
		for _, e in ipairs(empate) do n[#n + 1] = e.nombre end
		h.empate = n
		ns.Decir("Empate entre " .. table.concat(n, ", ") .. " por " .. (h.link or h.nombre) .. ".", "RAID")
	end
	if #h.ganadores == 0 and #empate == 0 then
		if h.ronda == "MS" and not silencio then
			h.estado = "terminada"
			ns.Decir("Nadie tira de Principal por " .. h.link .. ": pasamos a Secundaria.")
			self:Empezar(h.it, "OS")
			return
		end
		if h.desempate then
			h.empate = h.desempate.lista
			ns.Decir("Ninguno de los empatados ha repetido por " .. (h.link or h.nombre) .. ".", "RAID")
			Cerrar(h)
			return
		end
		local de = ns.Trim(ns.db.desencantador)
		ns.Decir("Nadie ha tirado por " .. (h.link or h.nombre) .. "." .. (de ~= "" and (" Va para " .. de .. " (desencantar).") or ""))
	elseif h.it and #h.ganadores > 0 and #h.ganadores < (h.it.cantidad or 1) then
		self:Separar(h.it, #h.ganadores, true)
	end
	Cerrar(h)
end

-- El empate se resuelve a mano: otra ronda entre ellos
function T:RepetirEmpate(h)
	if not h or not h.empate then return end
	local l, nombres = {}, {}
	for _, n in ipairs(h.empate) do nombres[n] = true end
	h.desempate = nil
	for _, e in ipairs((self:Resultados(h))) do if nombres[e.nombre] then l[#l + 1] = e end end
	h.empate = nil
	if #l > 1 then Desempatar(h, l, max(1, h.plazas - #h.ganadores)) end
end

-- El ganador no lo quiere (o se equivocó): pasa al siguiente de la lista y se borra del historial
function T:Renuncia(h, nombre)
	if not h or h.pasivo then return end
	local idx
	for i, g in ipairs(h.ganadores) do if g.nombre == nombre then idx = i end end
	if not idx then return end
	table.remove(h.ganadores, idx)
	h.fuera[nombre] = true
	for i, x in ipairs(ns.db.historial) do
		if x.link == h.link and x.ganador == nombre and time() - x.t < 7200 then table.remove(ns.db.historial, i) break end
	end
	for _, e in ipairs(ns.Registro:List()) do if e.winner == nombre and e.link == h.link then e.winner = nil break end end
	if h.racha and h.racha[nombre] then ns.db.suerte.puntos[nombre] = h.racha[nombre] > 0 and h.racha[nombre] or nil end
	local tiene = {}
	for _, g in ipairs(h.ganadores) do tiene[g.nombre] = true end
	h.desempate = nil
	local sig = {}
	for _, e in ipairs((self:Resultados(h))) do
		if e.valida and not tiene[e.nombre] and (not sig[1] or Igual(sig[1], e)) then sig[#sig + 1] = e end
	end
	ns.Decir(nombre .. " renuncia a " .. (h.link or h.nombre) .. "." .. (#sig == 0 and " No queda nadie más en la lista." or ""), "RAID")
	if #sig > 1 then Desempatar(h, sig, 1) return end
	if sig[1] then
		Adjudicar(h, { sig[1] })
		if h.racha and h.racha[sig[1].nombre] then ns.db.suerte.puntos[sig[1].nombre] = nil end
	end
	if #h.ganadores == 0 and h.it then
		Reflejar(h.it, h); h.it.estado = "pendiente"; h.it.sinReserva = true
		ns.Refrescar()
		return
	end
	Cerrar(h)
end

-- Quitar o devolver a alguien de la lista (clic en su fila, como en la ventanita de siempre)
function T:Apartar(h, nombre) h.fuera[nombre] = not h.fuera[nombre] or nil; ns.Refrescar() end

-- Dárselo a quien diga el que reparte, sin mirar los dados
-- clave: con qué cuenta para «ya ganó Principal»; consejo: lo decidió el consejo. Devuelve lo que sobra si había varias copias
function T:DarA(it, nombre, motivo, clave, consejo)
	if not it or not nombre then return end
	if it.hoja and it.hoja.estado == "tirando" and not it.hoja.pasivo then self:Anular(it.hoja) end
	local h = NuevaHoja({ it = it, link = it.link, nombre = it.nombre, icono = it.icono, cats = self:Categorias(), estado = "terminada", tipo = "mano" })
	local resto = self:Separar(it, 1)
	it.consejoDado = consejo
	h.ganadores[1] = { nombre = nombre, final = 0, base = 0, desc = 0, cat = motivo or "a dedo", clave = clave or "MANO", dicho = true }
	Reflejar(it, h)
	it.estado = "terminado"
	ns.Decir(it.link .. " para " .. nombre .. (motivo and (" (" .. motivo .. ")") or "") .. ".", "RAID")
	if consejo then ns.Fallos:Cumplir(nombre, "lo valoró el consejo") end
	self:Guardar(it, h.ganadores[1])
	ns.Refrescar()
	return resto
end

reloj:SetScript("OnUpdate", function(self)
	local h = activa
	if not h or h.estado ~= "tirando" then self:Hide() return end
	local resta = h.fin - GetTime()
	if not h.pasivo then
		local s = math.ceil(resta)
		if ns.db.avisoMitad and not h.mitad and h.duracion >= 16 and resta <= h.duracion / 2 then
			h.mitad = true
			local f = T:Faltan(h)
			ns.Decir(format("Quedan %d s para tirar por %s%s", s, h.link, #f > 0 and #f <= 6 and (" · faltan " .. table.concat(f, ", ")) or ""), "RAID")
		end
		if ns.db.cuentaChat and s <= 5 and s >= 1 and h.dicho ~= s then h.dicho = s; ns.Decir(tostring(s), "RAID") end
	end
	if resta <= (h.pasivo and h.sid and -4 or 0) then T:Terminar(h)
	else
		if ns.ActualizarReloj then ns.ActualizarReloj(h, resta) end
		if ns.Dados then ns.Dados:Reloj(h, resta) end
	end
end)

-- ---------------------------------------------------------------- los dados que caen

local function MirarTodos(h)
	if h.pasivo or h.todos or not ns.db.cerrarSiTodos or not ns.EnGrupo() then return end
	local f, total = T:Faltan(h)
	if #f == 0 and total > 1 and h.fin - GetTime() > 3 then
		h.todos, h.fin = true, GetTime() + 3
		ns.Decir("Ya han contestado todos: se cierra.", "RAID")
	end
end

local function AlTirar(nombre, roll, low, high)
	local h = T:Activa()
	local banda = ns.Plantilla()
	local ult = T.hojas[#T.hojas]
	local tarde
	if not h then
		if ult and ult.estado == "terminada" and not ult.anulada and not ult.tipo and ult.cerrada and GetTime() - ult.cerrada < 8 then h, tarde = ult, true
		else
			if not ns.db.dados.sueltas or not banda[nombre] then return end
			if ult and ult.libre and ult.ult and GetTime() - ult.ult < 60 then h = ult
			else
				h = T:HojaLibre()
				if not h then return end
			end
			h.ult = GetTime()
			if ns.db.dados.abrirSueltas and ns.Dados then ns.Dados:AlEmpezar(h) end
		end
	end
	local dados = h.desempate and h.desempate.tiradas or h.tiradas
	local r, mio = dados[nombre], not h.pasivo and not h.libre and not tarde
	orden = orden + 1
	h.pasan[nombre] = nil
	if r then
		r.veces = (r.veces or 1) + 1
		if mio and not (h.troles and h.troles[nombre]) then
			h.troles = h.troles or {}; h.troles[nombre] = true
			ns.Fallos:Dice(nombre, "tiró " .. r.veces .. " veces por " .. h.nombre)
		end
	else
		local b = banda[nombre]
		dados[nombre] = { roll = roll, low = low, high = high, veces = 1, orden = orden, clase = b and b.clase, grupo = b and b.grupo, tarde = tarde }
		local cat = CatDe(h, low, high)
		if mio and b and cat and not h.desempate then
			local suyo = not h.reservado
			for _, n in ipairs(h.reservado or {}) do if n == nombre then suyo = true end end
			if not suyo and ns.db.reservas.exclusivas then ns.Fallos:Reparto(nombre, "rep_reserva", h.nombre)
			elseif cat.clave == "MS" and h.clases and b.clase and not h.clases[b.clase] then ns.Fallos:Reparto(nombre, "rep_clase", h.nombre) end
		end
		local conocido = false      -- el rango de otra categoría no es un dado troll
		if low == 1 then for _, c in ipairs(ns.db.categorias) do if c.max == high then conocido = true end end end
		if mio and b and not cat and not conocido and not (h.troles and h.troles[nombre]) then
			h.troles = h.troles or {}; h.troles[nombre] = true
			ns.Fallos:Dice(nombre, format("tiró %d-%d por %s", low, high, h.nombre))
		end
	end
	if ns.Cartas and nombre == ns.Me() then ns.Cartas:MiDado(h, roll) end
	if h.estado == "tirando" then MirarTodos(h) end
	ns.Refrescar()
end

function T:Pasa(nombre, sid)
	local h = self:Activa()
	if not h or (sid and h.sid ~= sid) then return end
	local dados = h.desempate and h.desempate.tiradas or h.tiradas
	if not dados[nombre] then h.pasan[nombre] = true; MirarTodos(h); ns.Refrescar() end
end

-- ---------------------------------------------------------------- Raid Roll: uno al azar

local azar
function T:RaidRoll(it, grupo)
	it = it or elegido
	if not it then return end
	if it.consejo then ns.Print("ese objeto está en el consejo: anúlalo allí antes.") return end
	if self:Activa() and not activa.pasivo then ns.Print("termina antes la tirada en marcha.") return end
	if not ns.EnGrupo() then ns.Print("tienes que estar en grupo o banda.") return end
	local banda, nombres = ns.Plantilla(), {}
	local mio = banda[ns.Me()] and banda[ns.Me()].grupo
	for n, b in pairs(banda) do if b.linea and (not grupo or b.grupo == mio) then nombres[#nombres + 1] = n end end
	table.sort(nombres)
	if #nombres < 2 then ns.Print("no hay entre quién sortear.") return end
	azar = { it = it, nombres = nombres, t = GetTime() }
	local l = {}
	for i, n in ipairs(nombres) do l[i] = i .. " " .. n end
	ns.Decir(format("{rt3} %s por %s entre %d conectados {rt3}", grupo and ("Sorteo del grupo " .. mio) or "Raid Roll", it.link, #nombres))
	ns.DecirLista("Números: ", l, "RAID")
	RandomRoll(1, #nombres)
end

ns.On("CHAT_MSG_SYSTEM", function(_, msg)
	local nombre, roll, low, high = tostring(msg):match(patronTirada)
	if not nombre then return end
	roll, low, high = tonumber(roll), tonumber(low), tonumber(high)
	local a = azar
	if a and nombre == ns.Me() and low == 1 and high == #a.nombres and GetTime() - a.t < 10 then
		azar = nil
		local quien, it = a.nombres[roll], a.it
		T:Separar(it, 1)
		local b = ns.Plantilla()[quien]
		local h = NuevaHoja({ it = it, link = it.link, nombre = it.nombre, icono = it.icono, tipo = "raid", estado = "terminada",
			cats = { { i = 1, clave = "RR", nombre = "Raid Roll", max = high } } })
		h.tiradas[quien] = { roll = roll, low = 1, high = high, veces = 1, orden = 1, clase = b and b.clase, grupo = b and b.grupo }
		h.ganadores[1] = { nombre = quien, final = roll, base = roll, desc = 0, cat = "Raid Roll", clave = "RR", clase = b and b.clase, dicho = true }
		Reflejar(it, h)
		it.estado, elegido = "terminado", it
		ns.Decir(format(">>> Raid Roll: sale el %d, %s gana %s <<<", roll, quien, it.link))
		T:Guardar(it, h.ganadores[1])
		if ns.Dados then ns.Dados:AlEmpezar(h) end
		ns.Refrescar()
		return
	end
	AlTirar(nombre, roll, low, high)
end)

-- ---------------------------------------------------------------- entregar

function T:Anunciar(h)
	h = h or (elegido and elegido.hoja)
	for _, g in ipairs(h and h.ganadores or {}) do ns.Decir(TextoGanador(h, g)) end
end

function T:Pendiente(it)      -- primer ganador que aún no lo tiene
	for _, g in ipairs(it and it.ganadores or {}) do if not it.entregados[g.nombre] then return g.nombre end end
	if it and it.ganador and not (it.entregados or {})[it.ganador] then return it.ganador end
end

-- ¿Se puede sacar? Pendiente, o ya se tiró y nadie lo quiso (de MS a OS, por ejemplo)
function T:Libre(it)
	return it.estado == "pendiente" or (it.estado == "terminado" and not self:Pendiente(it) and not (it.hoja and it.hoja.empate))
end

function T:Entregado(it, nombre)
	it.entregados = it.entregados or {}
	if it.entregados[nombre] then return end
	it.entregados[nombre] = true
	if not self:Pendiente(it) then it.estado = "entregado" end
	it.entregadoA = nombre
	local reservado
	for _, h in ipairs(ns.db.historial) do
		if h.ganador == nombre and h.link == it.link and not h.entregado and time() - h.t < 10800 then h.entregado = time(); reservado = h.reservado break end
	end
	ns.Avisar("ENTREGADO", { link = it.link, id = it.id, ganador = nombre, fuente = it.fuente, reservado = reservado })
	ns.Refrescar()
end

-- nombre: el siguiente ganador pendiente, si no se dice otro (desencantador, banco...)
function T:Entregar(it, nombre)
	it = it or elegido
	nombre = nombre or self:Pendiente(it)
	if not it or not nombre or nombre == "" then ns.Print("no hay a quién dárselo.") return end
	if GetNumLootItems() == 0 then
		ns.Print("el cadáver no está abierto. Si ya lo tienes tú, abre comercio con " .. nombre .. " y el objeto se pone solo; o márcalo entregado con clic derecho.")
		return
	end
	for slot = 1, GetNumLootItems() do
		if ns.IdDe(GetLootSlotLink(slot)) == it.id then
			for ci = 1, 40 do
				if GetMasterLootCandidate(ci) == nombre then
					GiveMasterLoot(slot, ci)
					return true
				end
			end
			ns.Print(nombre .. " no puede recibirlo (lejos, muerto o sin derecho al botín).")
			return
		end
	end
	ns.Print("ese objeto no está en la ventana de botín abierta.")
end

ns.On("LOOT_OPENED", function()
	local fuente = UnitExists("target") and UnitName("target") or "Botín"
	local cuenta, links = {}, {}
	for slot = 1, GetNumLootItems() do
		if LootSlotIsItem(slot) then
			local link = GetLootSlotLink(slot)
			local _, _, _, calidad = GetLootSlotInfo(slot)
			if link and (calidad or 0) >= ns.db.calidadMin then
				if not cuenta[link] then links[#links + 1] = link end
				cuenta[link] = (cuenta[link] or 0) + 1
			end
		end
	end
	for _, l in ipairs(links) do
		-- al volver a abrir el cadáver no se duplica lo que ya está en la mesa
		local ya = false
		for _, it in ipairs(T.objetos) do if it.link == l and it.fuente == fuente and time() - it.anadido < 5400 and it.estado ~= "entregado" then ya = true end end
		if not ya then T:Anadir(l, fuente, { cantidad = cuenta[l] }) end
	end
	if #links > 0 and ns.db.abrirSola and ns.Mando() and ns.EnGrupo() then ns.Dados:ConBotin() end
end)

ns.On("CHAT_MSG_LOOT", function(_, msg)
	local link = tostring(msg):match(ns.LINK)
	if not link then return end
	local id, yo = ns.IdDe(link), ns.Me()
	for _, it in ipairs(T.objetos) do
		if it.id == id and (it.estado == "terminado" or it.estado == "pendiente") then
			for _, g in ipairs(it.ganadores or {}) do
				if not it.entregados[g.nombre] and (msg:find(g.nombre, 1, true) or (g.nombre == yo and msg:find(((LOOT_ITEM_SELF or "\1"):gsub("%%s.*", "")), 1, true))) then
					T:Entregado(it, g.nombre)
					return
				end
			end
		end
	end
end)

-- ---------------------------------------------------------------- tiradas de otros (solo se miran)

function T:Ajena(o)
	local h = self:Activa()
	if h and not h.pasivo then return end
	if h and h.link == o.link and not (o.sid and h.sid and h.sid ~= o.sid) then      -- la misma, anunciada antes por el chat o alargada
		h.sid, h.cats, h.de = o.sid or h.sid, o.cats or h.cats, o.de or h.de
	else
		if h then h.estado = "terminada" end
		if not o.sid then
			local u = self.hojas[#self.hojas]
			if u and u.link == o.link and time() - u.t < 60 then return end
		end
		local nombre, _, _, _, _, _, _, _, _, icono = GetItemInfo(o.link)
		h = NuevaHoja({ pasivo = true, sid = o.sid, de = o.de, link = o.link, nombre = nombre or ns.NombreDe(o.link), icono = icono or ICONO, cats = o.cats or self:Categorias(),
			clases = self:ClasesDe(o.link), duracion = o.duracion or 30, fin = GetTime() + (o.duracion or 30) })   -- con hora de fin antes de abrir la ventana
		if ns.Dados then ns.Dados:AlEmpezar(h) end
	end
	h.duracion = o.duracion or 30
	h.fin = GetTime() + h.duracion
	activa = h
	reloj:Show()
	ns.Refrescar()
	return h
end
function T:PorSid(sid) for i = #self.hojas, 1, -1 do if self.hojas[i].sid == sid then return self.hojas[i] end end end

local function EsTirada(low)
	if low:find("gana", 1, true) or low:find("nadie", 1, true) or low:find("anulada", 1, true) or low:find("reparto", 1, true) then return false end
	for _, w in ipairs({ "tira", "roll", "dados", "random" }) do if low:find(w, 1, true) then return true end end
	return low:find("%f[%a]ms%f[%A]") or low:find("%f[%a]os%f[%A]")
end
for _, e in ipairs({ "CHAT_MSG_RAID_WARNING", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }) do
	ns.On(e, function(_, msg, autor)
		if not ns.db.seguirAjenas or autor == ns.Me() then return end
		local link = msg:match(ns.LINK)
		if link and EsTirada((msg:gsub(ns.LINK, "")):lower()) then
			local h = T:Activa()
			if h and h.link == link then return end
			T:Ajena({ link = link, de = autor })
		end
	end)
end

-- ---------------------------------------------------------------- la mesa sobrevive a un /reload o una desconexión

ns.On("PLAYER_LOGOUT", function()
	local m = { t = time(), n = T.n, uid = T.uid, objetos = {}, hojas = {} }
	for _, it in ipairs(T.objetos) do
		local c = {}
		for k, v in pairs(it) do if k ~= "hoja" and k ~= "ganadores" and k ~= "consejo" then c[k] = v end end
		if c.estado == "tirando" then c.estado = "pendiente" end
		c.nh = it.hoja and it.hoja.n
		m.objetos[#m.objetos + 1] = c
	end
	for i = max(1, #T.hojas - 30), #T.hojas do
		local h, c = T.hojas[i], {}
		if h then
			for k, v in pairs(h) do if k ~= "it" and k ~= "desempate" and k ~= "fin" and k ~= "ult" and k ~= "cerrada" then c[k] = v end end
			if c.estado == "tirando" then c.estado = "terminada" end
			m.hojas[#m.hojas + 1] = c
		end
	end
	ns.db.mesa = m
end)
function T:Recuperar()
	local m = ns.db.mesa
	ns.db.mesa = nil
	if not m or time() - (m.t or 0) > 4 * 3600 then return end
	self.n, self.uid, self.hojas, self.objetos = m.n or 0, m.uid or 0, m.hojas or {}, m.objetos or {}
	local por = {}
	for _, h in ipairs(self.hojas) do por[h.n] = h end
	for _, it in ipairs(self.objetos) do
		it.entregados = it.entregados or {}
		it.hoja = por[it.nh or 0]
		if it.hoja then it.hoja.it = it; it.ganadores = it.hoja.ganadores end
	end
	elegido, self.vista = self.objetos[1], self.hojas[#self.hojas]
end
