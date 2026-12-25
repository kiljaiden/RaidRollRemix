--[[ Raid Roll Remix 7 - Motor/Consejo.lua
     CONSEJO DE BOTÍN (Loot Council):
       · quien reparte lleva uno o varios objetos al consejo a la vez
       · cada jugador contesta con la tarjeta (BiS, Principal, Secundaria, Codicia o Paso, con una nota) y su equipo se manda solo;
         quien no tenga el addon escribe «ms», «os», «bis», «codicia» o «paso» en la banda, o lo susurra con una nota
       · el consejo ve lo que lleva cada uno, lo que ya ganó, sus fallos y vota; sin el addon se vota susurrando «!voto Nombre»
       · quien reparte lo adjudica: va al historial, a la entrega y al comercio como cualquier otra cosa
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local C = { sesiones = {} }
ns.Consejo = C
local format, max = string.format, math.max

C.RESP = {
	{ clave = "BIS", nombre = "BiS", v = 1, cat = "MS" }, { clave = "MS", nombre = "Principal", v = 2, cat = "MS" }, { clave = "OS", nombre = "Secundaria", v = 3, cat = "OS" },
	{ clave = "CO", nombre = "Codicia", v = 4, cat = "CO" }, { clave = "PASA", nombre = "Paso", v = 9 },
}
C.POR = {}
for _, r in ipairs(C.RESP) do C.POR[r.clave] = r end
local PALABRA = { bis = "BIS", ms = "MS", main = "MS", principal = "MS", os = "OS", off = "OS", secundaria = "OS", codicia = "CO", greed = "CO", paso = "PASA", pass = "PASA" }

function C:Cfg() return ns.db.consejo end
local function Limpia(s) return (tostring(s or ""):gsub("[|\t\n]", " ")) end

function C:Buscar(sid) for _, s in ipairs(self.sesiones) do if s.sid == sid then return s end end end
function C:DeObjeto(it) for _, s in ipairs(self.sesiones) do if s.it == it and not s.cerrada then return s end end end
-- Cuántas llevo yo sin decidir
function C:Mias() local n = 0; for _, s in ipairs(self.sesiones) do if not s.pasivo and not s.cerrada then n = n + 1 end end return n end

-- ---------------------------------------------------------------- quién vota

function C:Miembros()
	local set, banda = { [ns.Me()] = true }, ns.Plantilla()
	for n, b in pairs(banda) do if self:Cfg().miembros[n] or (self:Cfg().oficiales and (b.rango or 0) >= 1) then set[n] = true end end
	return set
end
function C:EsConsejo(nombre, s) return (s and s.miembros or self:Miembros())[nombre] and true or false end

-- ---------------------------------------------------------------- abrir

local n, dicho = 0, 0
local reloj = CreateFrame("Frame")
reloj:Hide()
local function Nueva(s)
	s.resp, s.votos, s.abierta, s.t = {}, {}, true, time()
	s.fin = GetTime() + s.duracion
	local nombre, _, cal, nivel, _, _, _, _, _, icono = GetItemInfo(s.link)
	s.nombre, s.calidad, s.nivel, s.icono = nombre or ns.NombreDe(s.link), cal or 4, nivel, icono or "Interface\\Icons\\INV_Misc_QuestionMark"
	table.insert(C.sesiones, s)
	while #C.sesiones > 40 do
		local fuera
		for i, x in ipairs(C.sesiones) do if x.cerrada then fuera = i break end end
		if not fuera then break end
		table.remove(C.sesiones, fuera)
	end
	if not C.vista or C.vista.cerrada then C.vista = s end
	reloj:Show()
	if ns.Respuesta then ns.Respuesta:Mirar() end
	ns.Refrescar()
end
local function AbrirPagina(s) if C:Cfg().abrir and C:EsConsejo(ns.Me(), s) then ns.Abrir("consejo") end end

function C:Empezar(it)
	if not it or not ns.Tiradas:Libre(it) then return end
	if not ns.Mando() then ns.Print("solo quien reparte puede llevar algo al consejo.") return end
	local a = ns.Tiradas:Activa()
	if (a and not a.pasivo) or ns.GDKP:Subasta() then ns.Print("termina antes la tirada o la subasta en marcha.") return end
	n = n + 1
	local s = { sid = ns.Me() .. (time() % 10000) .. "c" .. n, it = it, link = it.link, id = it.id, de = ns.Me(), duracion = self:Cfg().duracion, miembros = self:Miembros() }
	it.estado, it.consejo, it.ganadores, it.ganador, it.hoja, it.entregados = "tirando", true, nil, nil, nil, {}
	Nueva(s)
	ns.Decir(format("{rt4} Al consejo: %s%s · decid qué pedís · %d s {rt4}", it.link, it.cantidad > 1 and (" x" .. it.cantidad) or "", s.duracion))
	if GetTime() - dicho > 90 then
		ns.Decir("Sin el addon: escribid aquí «bis», «ms», «os», «codicia» o «paso» (con el enlace si hay varios), o susurrádmelo con una nota y lo que lleváis.", "RAID")
	end
	dicho = GetTime()
	ns.Red:Consejo(s)
	AbrirPagina(s)
end
-- La abre otro
function C:Ajena(sid, seg, link, de)
	local s = self:Buscar(sid)
	if s then s.duracion = max(s.duracion, seg); s.fin, s.abierta = GetTime() + seg, not s.cerrada; reloj:Show(); if ns.Respuesta then ns.Respuesta:Mirar() end; ns.Refrescar() return end
	Nueva({ sid = sid, link = link, id = ns.IdDe(link), de = de, duracion = seg, pasivo = true, miembros = { [de] = true } })
end
function C:PonMiembros(sid, lista)
	local s = self:Buscar(sid)
	if not s or not s.pasivo then return end
	s.miembros = { [s.de] = true }
	for x in (lista or ""):gmatch("[^,]+") do s.miembros[x] = true end
	AbrirPagina(s); ns.Refrescar()
end

-- ---------------------------------------------------------------- respuestas

function C:Poner(sid, nombre, clave, nota, equipo, nivel, dif)
	local s, banda = self:Buscar(sid), ns.Plantilla()
	if not s or s.cerrada or not C.POR[clave] or (ns.EnGrupo() and not banda[nombre]) then return false end
	if equipo and not nivel then
		nivel = select(4, GetItemInfo(equipo))
		if nivel and s.nivel then dif = s.nivel - nivel end
	end
	s.resp[nombre] = { nombre = nombre, clave = clave, nota = nota ~= "" and nota or nil, equipo = equipo, nivel = nivel, dif = dif, clase = banda[nombre] and banda[nombre].clase }
	-- si ya han hablado todos, se cierran las respuestas
	if not s.pasivo and s.abierta and ns.EnGrupo() then
		local falta = 0
		for x, b in pairs(banda) do if b.linea and not s.resp[x] then falta = falta + 1 end end
		if falta == 0 then self:CerrarRespuestas(s) end
	end
	ns.Refrescar()
	return true
end
function C:Responder(s, clave, nota)
	local equipo, nivel, dif = ns.Extras:Llevas(s.link)
	nota = Limpia(nota):sub(1, 60)
	if self:Poner(s.sid, ns.Me(), clave, nota, equipo, nivel, dif) then ns.Red:ConsejoRespuesta(s, ns.Me(), s.resp[ns.Me()]) end
end
function C:Faltan(s)
	local l = {}
	for x, b in pairs(ns.Plantilla()) do if b.linea and not s.resp[x] then l[#l + 1] = x end end
	table.sort(l)
	return l
end
function C:CerrarRespuestas(s)
	if not s.abierta then return end
	s.abierta = false
	if not s.pasivo then ns.Red:ConsejoFinRespuestas(s) end
	if ns.Respuesta then ns.Respuesta:Mirar() end
	ns.Refrescar()
end
function C:Alargar(s, seg)
	if s.pasivo or s.cerrada then return end
	s.abierta, s.fin = true, max(s.fin, GetTime()) + seg
	s.duracion = max(s.duracion, s.fin - GetTime())
	reloj:Show(); ns.Red:Consejo(s); ns.Refrescar()
end

-- ---------------------------------------------------------------- votos

function C:Voto(sid, de, a)
	local s = self:Buscar(sid)
	if not s or s.cerrada or not self:EsConsejo(de, s) then return false end
	if a == "" then a = nil end
	if a and not s.resp[a] then return false end
	s.votos[de] = a
	ns.Refrescar()
	return true
end
function C:Votar(s, a)
	if not self:EsConsejo(ns.Me(), s) then ns.Print("no estás en el consejo de este objeto.") return end
	if s.votos[ns.Me()] == a then a = nil end
	if self:Voto(s.sid, ns.Me(), a) then ns.Red:ConsejoVoto(s, a) end
end

-- Candidatos, del más votado al que pasa. A igualdad de votos: lo que pide, menos fallos y más mejora
function C:Lista(s)
	local l = {}
	for nombre, r in pairs(s.resp) do
		local e = { nombre = nombre, r = r, clase = r.clase, v = C.POR[r.clave].v, votos = 0, quien = {}, fallos = ns.Fallos:Penalty(nombre) or 0, ganados = ns.Tiradas:Ganados(nombre) }
		for de, a in pairs(s.votos) do if a == nombre then e.votos = e.votos + 1; e.quien[#e.quien + 1] = de end end
		table.sort(e.quien)
		l[#l + 1] = e
	end
	table.sort(l, function(a, b)
		if a.votos ~= b.votos then return a.votos > b.votos end
		if a.v ~= b.v then return a.v < b.v end
		if a.fallos ~= b.fallos then return a.fallos < b.fallos end
		if (a.r.dif or 0) ~= (b.r.dif or 0) then return (a.r.dif or 0) > (b.r.dif or 0) end
		return a.nombre < b.nombre
	end)
	return l
end

-- ---------------------------------------------------------------- adjudicar

local function Cerrar(s, ganador)
	s.cerrada, s.abierta, s.ganador = true, false, ganador
	if not s.pasivo then ns.Red:ConsejoFin(s) end
	if C.vista == s then for _, x in ipairs(C.sesiones) do if not x.cerrada then C.vista = x break end end end
	if ns.Respuesta then ns.Respuesta:Mirar() end
	ns.Refrescar()
end
function C:Dar(s, nombre)
	if s.pasivo or s.cerrada or not nombre then return end
	local r, votos = s.resp[nombre], 0
	for _, a in pairs(s.votos) do if a == nombre then votos = votos + 1 end end
	local d, it = r and C.POR[r.clave], s.it
	it.consejo, it.estado = nil, "pendiente"
	local resto = ns.Tiradas:DarA(it, nombre, "consejo" .. (d and (": " .. d.nombre) or "") .. (votos > 0 and format(", %d voto%s", votos, votos == 1 and "" or "s") or ""), d and d.cat, true)
	if resto then      -- quedan copias: sigue la misma votación con los demás
		s.it = resto
		resto.estado, resto.consejo = "tirando", true
		s.resp[nombre] = nil
		for de, a in pairs(s.votos) do if a == nombre then s.votos[de] = nil end end
		ns.Red:ConsejoDado(s, nombre)
		ns.Refrescar()
	else Cerrar(s, nombre) end
end
function C:Anular(s)
	if s.pasivo or s.cerrada then return end
	if s.it then s.it.consejo, s.it.estado = nil, "pendiente" end
	ns.Decir("El consejo deja " .. s.link .. " sin repartir por ahora.", "RAID")
	Cerrar(s)
end
function C:Dado(sid, nombre) local s = self:Buscar(sid); if s and s.pasivo then s.resp[nombre] = nil; for de, a in pairs(s.votos) do if a == nombre then s.votos[de] = nil end end; ns.Refrescar() end end
function C:FinAjeno(sid, ganador) local s = self:Buscar(sid); if s and s.pasivo and not s.cerrada then Cerrar(s, ganador ~= "" and ganador or nil) end end

reloj:SetScript("OnUpdate", function(self)
	local vivas
	for _, s in ipairs(C.sesiones) do
		if s.abierta then
			vivas = true
			if GetTime() >= s.fin then C:CerrarRespuestas(s) end
		end
	end
	if not vivas then self:Hide() end
	if ns.RelojConsejo then ns.RelojConsejo() end
end)

-- ---------------------------------------------------------------- sin el addon: por el chat

-- La sesión mía de la que habla un mensaje: por el enlace, o la única que haya. Devuelve también otro enlace (lo que lleva puesto)
local function SesionDe(msg, abiertas)
	local s, otro
	for link in msg:gmatch(ns.LINK) do
		local id, esta = ns.IdDe(link), nil
		for _, x in ipairs(C.sesiones) do if not x.pasivo and not x.cerrada and x.id == id and (x.abierta or not abiertas) then esta = x end end
		if esta and not s then s = esta elseif not esta then otro = otro or link end
	end
	if s then return s, otro end
	local unica, cuantas = nil, 0
	for _, x in ipairs(C.sesiones) do if not x.pasivo and not x.cerrada and (x.abierta or not abiertas) then unica = x; cuantas = cuantas + 1 end end
	return cuantas == 1 and unica or nil, otro, cuantas
end
local function Susurro(a, t) if a ~= ns.Me() then SendChatMessage("[Consejo] " .. t, "WHISPER", nil, a) end end

local function AlChat(e, msg, autor)
	if not msg or C:Mias() == 0 then return end
	local texto = ns.Trim((msg:gsub(ns.LINK, " ")):gsub("%s+", " "))
	local susurro = e == "CHAT_MSG_WHISPER"
	local voto = susurro and texto:match("^![vV][oO][tT][oO]%s+(%S+)")
	if voto then
		local s = SesionDe(msg)
		voto = voto:sub(1, 1):upper() .. voto:sub(2):lower()
		if not s then Susurro(autor, "hay varios objetos: pon también el enlace.")
		elseif C:Voto(s.sid, autor, voto) then Susurro(autor, "voto apuntado: " .. voto); ns.Red:ConsejoVotoDe(s, autor, voto)
		else Susurro(autor, "no puedo apuntar ese voto (no estás en el consejo o " .. voto .. " no ha pedido).") end
		return
	end
	local p, nota = texto:match("^!?(%a+)%s*(.*)$")
	local clave = p and PALABRA[p:lower()]
	-- en la banda solo vale la palabra suelta: «os doy bufos» no es pedir de secundaria
	if not clave or (not susurro and nota ~= "") then return end
	local s, equipo, cuantas = SesionDe(msg, true)
	if not s then if susurro and (cuantas or 0) > 1 then Susurro(autor, "hay varios objetos: pon también el enlace del que pides.") end return end
	if C:Poner(s.sid, autor, clave, Limpia(nota):sub(1, 60), equipo) then
		ns.Red:ConsejoRespuesta(s, autor, s.resp[autor])
		if susurro then Susurro(autor, "apuntado: " .. C.POR[clave].nombre .. " por " .. s.link) end
	end
end
for _, e in ipairs({ "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_WHISPER" }) do ns.On(e, AlChat) end
