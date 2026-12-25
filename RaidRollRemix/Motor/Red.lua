--[[ Raid Roll Remix 7 - Motor/Red.lua
     Lo que se cuentan entre sí los que llevan el addon. Mismo prefijo que la 1.x, así que se entienden las dos versiones.
       S sid segundos categorías enlace   empieza (o se alarga) una tirada      V sid nombres   quiénes pueden tirar
       E sid ganador categoría            terminó                               N sid copias    cuántas copias hay
       X sid                              «paso»                                R modo enlace   un ayudante pide una tirada
       GA / GB / GE                       subasta GDKP: empieza, puja, termina
       P / Y versión                      ¿quién lo lleva? / yo                 T señal         prueba de que el servidor los entrega
       M modo                              cómo se reparte (dados, reservas, gdkp, consejo)
       CA / CM / CS / CG / CE              consejo: empieza, quién vota, fin de respuestas, una copia dada, termina
       CR / CP / CV / CW                   consejo: mi respuesta, la de quien no lleva el addon, mi voto, el voto susurrado de otro
     Solo se hace caso a quien reparte, al líder y a los ayudantes.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local N = { conocidos = {} }
ns.Red = N
local PREFIJO, sid = "RRWT", 0

local function Canal()
	if ns.EnBanda() then return "RAID" end
	if GetNumPartyMembers() > 0 then return "PARTY" end
end
local function Mandar(msg, a)
	msg = msg:sub(1, 250)
	if a then SendAddonMessage(PREFIJO, msg, "WHISPER", a) return end
	local c = Canal()
	if c then SendAddonMessage(PREFIJO, msg, c) end
end

-- ---------------------------------------------------------------- lo manda quien reparte

local function Contar(h, a)
	local cats = {}
	if h.desempate then cats[1] = "DES:Desempate:100"
	else for _, c in ipairs(h.cats) do cats[#cats + 1] = c.clave .. ":" .. c.nombre:gsub("[:,\t]", " ") .. ":" .. c.max end end
	Mandar(table.concat({ "S", h.sid, math.max(1, math.ceil(h.fin - GetTime())), table.concat(cats, ","), h.link }, "\t"), a)
	if (h.plazas or 1) > 1 then Mandar("N\t" .. h.sid .. "\t" .. h.plazas, a) end
	local solo = h.desempate and h.desempate.lista or h.reservado
	if solo then Mandar(table.concat({ "V", h.sid, table.concat(solo, ",") }, "\t"), a) end
end
function N:Inicio(h)
	local ronda = h.desempate or h
	if not h.sid or h.sidDe ~= ronda then
		sid = sid + 1
		h.sid, h.sidDe = ns.Me() .. (time() % 10000) .. "x" .. sid, ronda
	end
	if ns.db.popupBanda then Contar(h) end
	-- quien reparte también ve su tarjeta, para tirar sin escribir /roll
	if ns.db.verPopup and ns.db.cartaPropia then
		ns.Cartas:Mostrar({ sid = h.sid, de = ns.Me(), duracion = math.max(1, h.fin - GetTime()), link = h.link, hoja = h, copias = h.plazas,
			cats = h.desempate and { { clave = "DES", nombre = "Desempate", max = 100 } } or h.cats })
		local solo = h.desempate and h.desempate.lista or h.reservado
		if solo then local s = {}; for _, n in ipairs(solo) do s[n] = true end; ns.Cartas:Solo(h.sid, s) end
	end
end
function N:Fin(h)
	if not h.sid then return end
	local n = {}
	for _, g in ipairs(h.ganadores) do n[#n + 1] = g.nombre end
	ns.Cartas:Fin(h.sid, table.concat(n, ", "))
	if ns.db.popupBanda then Mandar(table.concat({ "E", h.sid, table.concat(n, ", "), h.ganadores[1] and h.ganadores[1].cat or "" }, "\t")) end
	h.sidDe = nil
end
function N:Pasar(id, de) if de and de ~= ns.Me() then Mandar("X\t" .. id, de) else ns.Tiradas:Pasa(ns.Me(), id) end end

function N:SubastaInicio(sub)
	if not ns.db.popupBanda then return end
	sid = sid + 1
	sub.sid = ns.Me() .. "g" .. sid
	Mandar(table.concat({ "GA", sub.sid, math.ceil(sub.fin - GetTime()), sub.min, sub.subida, sub.link }, "\t"))
end
function N:SubastaPuja(sub)
	if not ns.db.popupBanda or not sub.sid or not sub.top then return end
	Mandar(table.concat({ "GB", sub.sid, sub.top.oro, sub.top.nombre, ns.GDKP:Minimo(), math.ceil(sub.fin - GetTime()) }, "\t"))
end
function N:SubastaFin(sub)
	if not ns.db.popupBanda or not sub.sid then return end
	Mandar(table.concat({ "GE", sub.sid, sub.top and sub.top.nombre or "", sub.top and sub.top.oro or 0 }, "\t"))
end

-- ---- modo y consejo
-- al cambiarlo lo dice quien lo cambia; a quien pregunta solo le contesta quien reparte
function N:Modo(a) if ns.Mando() and (not a or ns.Fallos:IsAuthority()) then Mandar("M\t" .. ns.Reparto:Modo(), a) end end
function N:Consejo(s, a)
	Mandar(table.concat({ "CA", s.sid, math.max(1, math.ceil(s.fin - GetTime())), s.link }, "\t"), a)
	local l = {}
	for n in pairs(s.miembros) do l[#l + 1] = n end
	Mandar(table.concat({ "CM", s.sid, table.concat(l, ",") }, "\t"), a)
end
function N:ConsejoRespuesta(s, nombre, r)
	local mia = nombre == ns.Me()
	Mandar(table.concat({ mia and "CR" or "CP", s.sid, mia and r.clave or (nombre .. ":" .. r.clave), (r.nivel or "") .. ":" .. (r.dif or ""), r.nota or "", r.equipo or "" }, "\t"))
end
function N:ConsejoFinRespuestas(s) Mandar("CS\t" .. s.sid) end
function N:ConsejoVoto(s, a) Mandar("CV\t" .. s.sid .. "\t" .. (a or "")) end
function N:ConsejoVotoDe(s, de, a) Mandar(table.concat({ "CW", s.sid, de, a or "" }, "\t")) end
function N:ConsejoDado(s, nombre) Mandar("CG\t" .. s.sid .. "\t" .. nombre) end
function N:ConsejoFin(s) Mandar("CE\t" .. s.sid .. "\t" .. (s.ganador or "")) end

-- Un ayudante propone tirar un objeto a quien reparte
function N:Pedir(link, modo)
	local a = ns.Fallos:Authority()
	if not a or a == ns.Me() then return end
	Mandar(table.concat({ "R", modo or "tirar", link }, "\t"), a)
	ns.Print("petición enviada a " .. a .. (N.conocidos[a] and "." or " (si no lleva Raid Roll Remix 2 no la verá)."))
end

-- ---------------------------------------------------------------- quién lo lleva y si llegan los mensajes

function N:Buscar(avisar)
	Mandar("P")
	if IsInGuild() then SendAddonMessage(PREFIJO, "P", "GUILD") end
	if avisar then
		ns.Despues(3, function()
			local t = {}
			for n, c in pairs(N.conocidos) do t[#t + 1] = n .. (c.version and (" " .. c.version) or "") end
			table.sort(t)
			ns.Print(#t > 0 and ("con el addon: " .. table.concat(t, ", ")) or "nadie más con el addon a la vista.")
		end)
	end
end
function N:Diagnostico()
	if not Canal() then ns.Print("entra en un grupo o banda para probar los mensajes.") return end
	N.senal, N.oida = tostring(math.random(100000, 999999)), nil
	Mandar("T\t" .. N.senal)
	ns.Despues(4, function()
		local otros = 0
		for n in pairs(ns.Plantilla()) do if N.conocidos[n] then otros = otros + 1 end end
		ns.Print(N.oida and "el servidor entrega los mensajes: la ventana de la banda y los fallos se comparten bien."
			or "|cffff8c26mi propio mensaje no ha vuelto|r: este servidor no reparte los mensajes de addon. Las tiradas por el chat funcionan igual.")
		ns.Print(otros .. " de la banda llevan el addon.")
	end)
end

-- ---------------------------------------------------------------- lo que llega

local function Fiable(de) return ns.Fallos:Authority() == de or ns.Fallos:CanEdit(de) end

local function AlRecibir(msg, de)
	local tipo, a, b, c, d = strsplit("\t", msg, 5)
	if tipo == "P" then
		local nuevo = not N.conocidos[de]
		N.conocidos[de] = N.conocidos[de] or { visto = time() }
		Mandar("Y\t" .. ns.VERSION, de)
		-- quien entra tarde o recarga recibe la tirada en marcha
		local h = ns.Tiradas:Activa()
		if h and not h.pasivo and h.sid and ns.Plantilla()[de] then Contar(h, de) end
		if ns.EnGrupo() and ns.Plantilla()[de] then
			N:Modo(de)
			for _, s in ipairs(ns.Consejo.sesiones) do if not s.pasivo and s.abierta then N:Consejo(s, de) end end
		end
		if nuevo then ns.Refrescar() end
		return
	elseif tipo == "Y" then N.conocidos[de] = { version = a, visto = time() }; ns.Refrescar() return
	elseif tipo == "X" then ns.Tiradas:Pasa(de, a) return
	elseif tipo == "R" then
		if ns.db.pedirAyudantes and ns.Mando() and Fiable(de) and b and b:match(ns.LINK) then ns.Cartas:Peticion(de, a, b:match(ns.LINK)) end
		return
	elseif tipo == "CR" then
		local nivel, dif = (c or ""):match("^(%-?%d*):(%-?%d*)$")
		local nota, equipo = strsplit("\t", d or "", 2)
		ns.Consejo:Poner(a, de, b, nota, equipo and equipo:match(ns.LINK), tonumber(nivel), tonumber(dif))
		return
	elseif tipo == "CV" then ns.Consejo:Voto(a, de, b) return
	end
	if not Fiable(de) then return end
	if tipo == "M" then ns.Reparto:Ajeno(de, a) return
	elseif tipo:sub(1, 1) == "C" then
		-- una vez abierto, el consejo solo lo lleva quien lo abrió
		local s = ns.Consejo:Buscar(a)
		if s and (not s.pasivo or s.de ~= de) then return end
		if tipo == "CA" then local l = c and c:match(ns.LINK); if a and l then ns.Consejo:Ajena(a, math.max(1, math.min(600, tonumber(b) or 60)), l, de) end
		elseif tipo == "CM" then ns.Consejo:PonMiembros(a, b)
		elseif tipo == "CP" then
			local quien, clave = (b or ""):match("^([^:]+):(%u+)$")
			local nota, equipo = strsplit("\t", d or "", 2)
			if quien then ns.Consejo:Poner(a, quien, clave, nota, equipo and equipo:match(ns.LINK)) end
		elseif tipo == "CW" then ns.Consejo:Voto(a, b, c)
		elseif tipo == "CS" then if s then ns.Consejo:CerrarRespuestas(s) end
		elseif tipo == "CG" then ns.Consejo:Dado(a, b)
		elseif tipo == "CE" then ns.Consejo:FinAjeno(a, b or "") end
		return
	end
	if tipo == "S" then
		N.conocidos[de] = N.conocidos[de] or { visto = time() }
		local cats = {}
		for x in (c or ""):gmatch("[^,]+") do
			local clave, nombre, m = x:match("^([^:]+):([^:]*):(%d+)$")
			if clave then cats[#cats + 1] = { i = #cats + 1, clave = clave, nombre = nombre, max = tonumber(m) } end
		end
		if #cats == 0 or not d or not d:match(ns.LINK) then return end
		local seg = math.max(1, math.min(300, tonumber(b) or 20))
		-- si la mesa fallara, la tarjeta con los botones para tirar sale igual
		local h
		if ns.db.seguirAjenas then
			local bien, r = pcall(ns.Tiradas.Ajena, ns.Tiradas, { sid = a, de = de, link = d, cats = cats, duracion = seg })
			if bien then h = r else geterrorhandler()(r) end
		end
		if ns.db.verPopup then ns.Cartas:Mostrar({ sid = a, de = de, duracion = seg, cats = cats, link = d, hoja = h or nil }) end
	elseif tipo == "V" then
		local solo, l = {}, {}
		for n in (b or ""):gmatch("[^,]+") do solo[n] = true; l[#l + 1] = n end
		local h = ns.Tiradas:PorSid(a)
		if h and h.pasivo then h.solo = l end
		ns.Cartas:Solo(a, solo)
	elseif tipo == "N" then
		local h, n = ns.Tiradas:PorSid(a), tonumber(b)
		if h and h.pasivo and n then h.plazas = math.max(1, math.min(25, n)) end
		ns.Cartas:Copias(a, n)
		ns.Refrescar()
	elseif tipo == "E" then
		local h = ns.Tiradas:PorSid(a)
		if h and h.pasivo then
			h.estado, h.cerrada, h.ganadores = "terminada", GetTime(), {}
			for n in (b or ""):gmatch("[^,%s]+") do h.ganadores[#h.ganadores + 1] = { nombre = n, cat = c, final = h.tiradas[n] and h.tiradas[n].roll } end
			ns.Refrescar()
		end
		ns.Cartas:Fin(a, b, c)
	elseif tipo == "GA" then
		local sube, link = strsplit("\t", d or "", 2)
		if ns.db.verPopup and link then ns.Cartas:Subasta({ sid = a, de = de, duracion = tonumber(b) or 30, min = tonumber(c) or 0, subida = tonumber(sube) or 0, link = link }) end
	elseif tipo == "GB" then
		local sig, resta = strsplit("\t", d or "", 2)
		ns.Cartas:SubastaPuja(a, tonumber(b) or 0, c, tonumber(sig), tonumber(resta))
	elseif tipo == "GE" then ns.Cartas:SubastaFin(a, b, tonumber(c)) end
end

function N:Iniciar()
	ns.On("CHAT_MSG_ADDON", function(_, prefijo, msg, _, de)
		if prefijo ~= PREFIJO or not msg or not de then return end
		if de == ns.Me() then if N.senal and msg == "T\t" .. N.senal then N.oida = true end return end
		AlRecibir(msg, de)
	end)
	ns.Despues(8, function() N:Buscar(false) end)
	local antes = ns.EnGrupo()
	local function Cambio()
		local ahora = ns.EnGrupo()
		if ahora and not antes then ns.Despues(3, function() N:Buscar(false) end) end
		antes = ahora
	end
	ns.On("RAID_ROSTER_UPDATE", Cambio)
	ns.On("PARTY_MEMBERS_CHANGED", Cambio)
end
