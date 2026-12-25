--[[ Raid Roll Remix 7 - Nucleo.lua (WoW 3.3.5a)
     Datos guardados, utilidades, eventos y órdenes.
     Los datos de la 1.x (historial, reservas, fallos, GDKP, registro) se conservan tal cual.
     Creado por Crok y Don Arequipa. ]]
local ADDON, ns = ...
_G.RaidRollRemix = ns

ns.ADDON = ADDON
ns.VERSION = GetAddOnMetadata(ADDON, "Version") or "7.0.0"
ns.NOMBRE = "Raid Roll Remix"
ns.DEDICATORIA = "Creado por Crok y Don Arequipa"
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.LINK = "|c%x+|Hitem:.-|h.-|h|r"

ns.DEFAULTS = {
	reparto = "dados",         -- dados | reservas | gdkp | consejo (Motor/Reparto.lua)
	consejo = { miembros = {}, oficiales = true, duracion = 60, abrir = true },
	-- tiradas
	modo = "categorias",       -- categorias (el rango dice qué pides) | rondas (Principal y luego Secundaria)
	categorias = {             -- orden = prioridad
		{ clave = "MS", nombre = "Principal", max = 100, activa = true },
		{ clave = "OS", nombre = "Secundaria", max = 99, activa = true },
		{ clave = "CO", nombre = "Codicia", max = 98, activa = true },
	},
	duracion = 20, cuentaChat = true, avisoMitad = true, canal = "RAID_WARNING",
	soloBanda = true, aplicarDescuentos = true, desempateAuto = true, duracionDesempate = 10,
	prioridadNoGanadores = true, horasNoche = 6,
	cerrarSiTodos = true,      -- cerrar antes si ya han contestado todos
	validarClase = "avisar",   -- avisar | excluir | no: quien no puede usar el objeto
	seguirAjenas = true, calidadMin = 4, abrirSola = true, desencantador = "", banco = "",
	popupBanda = true, verPopup = true, cartaPropia = true, pedirAyudantes = true,
	suerte = { activa = false, paso = 5, tope = 25, puntos = {} },
	reservas = { activas = true, exclusivas = true, unicoGana = true, porJugador = 2, abiertas = false, lista = {} },
	-- la ventanita de dados (es la ventana principal; el panel grande solo se abre si se pide)
	dados = { activa = true, abrirAlTirar = true, abrirSueltas = true, sueltas = true, todas = false, piel = "clasica", filas = 5,
		grupo = true, categoria = true, botin = true, escala = 1 },
	-- comercio (2 horas)
	comercio = { ventana = true, marco = true, avisarYo = true, avisarBanda = false, destello = true, autoPoner = true, anunciar = false, m60 = false,
		m30 = true, m15 = true, m10 = true },
	bufos = {},
	historial = {}, escala = 1, minimapa = { angulo = 200, oculto = false },
}

-- ---------------------------------------------------------------- utilidades

function ns.Print(m) DEFAULT_CHAT_FRAME:AddMessage("|cffe6b34dRaid Roll|r: " .. tostring(m)) end
function ns.Me() return UnitName("player") end
function ns.EnBanda() return GetNumRaidMembers() > 0 end
function ns.EnGrupo() return GetNumRaidMembers() > 0 or GetNumPartyMembers() > 0 end
function ns.Trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function ns.IdDe(link) return tonumber(tostring(link or ""):match("item:(%d+)")) end
function ns.NombreDe(link) return tostring(link or ""):match("%[(.-)%]") or "?" end

function ns.Copiar(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = ns.Copiar(v) end
	return c
end

local function Rellenar(t, def)
	for k, v in pairs(def) do
		if t[k] == nil then t[k] = ns.Copiar(v)
		elseif type(v) == "table" and type(t[k]) == "table" and next(v) and v[1] == nil then Rellenar(t[k], v) end
	end
	return t
end

-- Quién está en la banda o el grupo: [nombre] = { grupo, clase, indice, linea, rango, unidad }
function ns.Plantilla()
	local r = {}
	if ns.EnBanda() then
		for i = 1, GetNumRaidMembers() do
			local name, rank, group, _, _, class, _, online = GetRaidRosterInfo(i)
			if name then r[name] = { grupo = group, clase = class, indice = i, linea = online and true or false, rango = rank, unidad = "raid" .. i } end
		end
	else
		r[ns.Me()] = { grupo = 1, clase = select(2, UnitClass("player")), linea = true, unidad = "player" }
		for i = 1, GetNumPartyMembers() do
			local u = "party" .. i
			local n = UnitName(u)
			if n then r[n] = { grupo = 1, clase = select(2, UnitClass(u)), linea = UnitIsConnected(u) and true or false, unidad = u } end
		end
	end
	return r
end

-- Habla por el canal pedido (aviso de banda si se puede); solo, lo escribe en tu chat
function ns.Decir(msg, canal)
	canal = canal or ns.db.canal
	if canal == "RAID_WARNING" and not (ns.EnBanda() and (IsRaidLeader() or IsRaidOfficer())) then canal = "RAID" end
	if canal == "RAID" and not ns.EnBanda() then canal = "PARTY" end
	if canal == "PARTY" and not ns.EnGrupo() then ns.Print(msg); return end
	SendChatMessage(msg, canal)
end

-- Una lista larga en varias líneas que quepan en el chat
function ns.DecirLista(cabecera, partes, canal, sep)
	sep = sep or ", "
	local linea, primero = cabecera, true
	for _, p in ipairs(partes) do
		if #linea + #p + #sep > 245 then ns.Decir(linea, canal); linea, primero = "... ", true end
		linea = linea .. (primero and "" or sep) .. p
		primero = false
	end
	ns.Decir(linea, canal)
end

-- ¿Reparto yo? (maestro despojador; si no hay botín de maestro, líder o ayudantes)
function ns.Mando()
	local metodo, mlGrupo, mlBanda = GetLootMethod()
	if metodo == "master" then
		if ns.EnBanda() then return mlBanda and mlBanda > 0 and UnitIsUnit("raid" .. mlBanda, "player") and true or false end
		return mlGrupo == 0
	end
	if ns.EnBanda() then return (IsRaidLeader() or IsRaidOfficer()) and true or false end
	return (not ns.EnGrupo() or IsPartyLeader()) and true or false
end

function ns.Hex(clase)
	local c = clase and RAID_CLASS_COLORS[clase]
	return c and ("%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "ece5d2"
end
function ns.ColorClase(clase) return "|cff" .. ns.Hex(clase) end
function ns.Color(nombre, clase) return "|cff" .. ns.Hex(clase) .. tostring(nombre) .. "|r" end

function ns.Tiempo(s)
	s = math.max(0, math.floor(s or 0))
	if s >= 3600 then return ("%d h %02d min"):format(math.floor(s / 3600), math.floor(s % 3600 / 60)) end
	if s >= 600 then return ("%d min"):format(math.floor(s / 60)) end
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local pend = {}
local relojes = CreateFrame("Frame")
local sucio
relojes:SetScript("OnUpdate", function()
	if sucio then
		sucio = nil
		if ns.RefrescarVentana then ns.RefrescarVentana() end
		if ns.Dados then ns.Dados:Pintar(); ns.Botin:Pintar() end
	end
	if #pend == 0 then return end
	local now = GetTime()
	for i = #pend, 1, -1 do
		local t = pend[i]
		if t and now >= t.at then table.remove(pend, i); t.fn() end
	end
end)
function ns.Despues(seg, fn) pend[#pend + 1] = { at = GetTime() + seg, fn = fn } end
-- Varios cambios seguidos se pintan una sola vez, en el siguiente fotograma
function ns.Refrescar() sucio = true end

-- Avisos para otros addons:  RaidRollRemix.Escuchar("ENTREGADO", function(datos) ... end)
--   GANA { link, id, ganador, tirada, catNombre, reservado }   ENTREGADO { link, id, ganador, reservado, fuente }
local oyentes = {}
function ns.Escuchar(que, fn) oyentes[que] = oyentes[que] or {}; table.insert(oyentes[que], fn) end
function ns.Avisar(que, datos) for _, fn in ipairs(oyentes[que] or {}) do pcall(fn, datos) end end

-- ---------------------------------------------------------------- eventos

local manejadores = {}
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, e, ...) for _, fn in ipairs(manejadores[e]) do fn(e, ...) end end)
function ns.On(e, fn)
	if not manejadores[e] then manejadores[e] = {}; ev:RegisterEvent(e) end
	table.insert(manejadores[e], fn)
end

ns.On("ADDON_LOADED", function(_, nombre)
	if nombre ~= ADDON then return end
	RaidRollRemixDB = RaidRollRemixDB or {}
	ns.db = Rellenar(RaidRollRemixDB, ns.DEFAULTS)
	if not ns.db.v2 then
		-- la ventana es otra: se centra una vez en lugar de heredar el sitio de la 1.x
		ns.db.v2, ns.db.pos, ns.db.posPopup, ns.db.posPuja = true, nil, nil, nil
	end
	if not ns.db.v71 then
		-- 7.1: hay un modo de reparto; quien ya usaba reservas sigue con ellas. Los fallos pasan a ser todos automáticos
		ns.db.v71 = true
		if ns.db.reservas.activas and #ns.db.reservas.lista > 0 then ns.db.reparto = "reservas" end
		local fc = ns.Fallos:Cfg()
		fc.enabled, fc.review = true, false
	end
end)

ns.On("PLAYER_LOGIN", function()
	ns.Tiradas:Recuperar()
	ns.Red:Iniciar()
	ns.Minimapa:Crear()
	ns.Fallos.OnChange = ns.Refrescar
	ns.Registro.OnChange = ns.Refrescar
	ns.Print("v" .. ns.VERSION .. " · /rr la ventanita · /rr mesa el panel grande · /rr ayuda. " .. ns.DEDICATORIA .. ".")
	if IsAddOnLoaded("RaidRoll") then
		ns.Print("|cffff8c26la versión 6 (carpeta RaidRoll) también está encendida|r: las dos usan /rr y anotarían las mismas tiradas. Deja solo una; esta abre siempre con /dados.")
	end
end)

-- ---------------------------------------------------------------- órdenes

local AYUDA = {
	"/rr o /dados · la ventanita de dados", "/rr mesa · el panel grande", "/rr [objeto] · tirada por ese objeto (x2 al final si hay dos)",
	"/rr ms, os o codicia [objeto] · solo esa tirada", "/rr raid [objeto] · Raid Roll: sale uno al azar", "/rr grupo [objeto] · lo mismo, solo en tu grupo", "/rr fin · cierra la tirada ya",
	"/rr mas · 10 segundos más", "/rr anular · anula la tirada", "/rr faltan · dice quién falta por tirar",
	"/rr modo dados | reservas | gdkp | consejo · cómo se reparte", "/rr consejo · /rr cumplimiento", "/rr reservas · /fallos · /rrt (comercio) · /rr banda · /rr ajustes", "/rr todo · reparte seguido todo lo pendiente", "/rr quiero [objeto] · lista de deseos", "/rr suerte · salón de los dados", "/rr acta · resumen para Discord",
	"/rr mostrar · enseña el botín a la banda",
	"/rr reglas · explica a la banda cómo se reparte", "/rr quien · quién lleva el addon", "/rr red · comprueba si el servidor entrega los mensajes",
}
local PAGINAS = { reservas = "reservas", fallos = "fallos", banda = "banda", ajustes = "ajustes", opciones = "ajustes", comercio = "comercio",
	gdkp = "gdkp", consejo = "consejo", cumplimiento = "cumplimiento", historial = "historial", registro = "registro", pulls = "pulls", mesa = "mesa" }

local function Orden(msg, soloAyuda)
	msg = ns.Trim(msg)
	local low = msg:lower()
	local link = msg:match(ns.LINK)
	local T = ns.Tiradas
	local pal = low:match("^(%S+)") or ""
	if link and pal == "quiero" then ns.Extras:Quiero(link)
	elseif low == "" and not soloAyuda then ns.Dados:Alternar()
	elseif link then
		local n = tonumber(low:match("x%s*(%d+)%s*$")) or 1
		local it = T:Anadir(link, "A mano", { cantidad = n })
		if not it then return end
		if pal == "raid" then T:RaidRoll(it) elseif pal == "grupo" then T:RaidRoll(it, true) elseif pal == "ms" then T:Empezar(it, "MS")
		elseif pal == "os" then T:Empezar(it, "OS") elseif pal == "codicia" then T:Empezar(it, "CO") else ns.Reparto:Lanzar(it) end
	elseif PAGINAS[pal] then ns.Abrir(PAGINAS[pal])
	elseif pal == "modo" then
		local m = low:match("^modo%s+(%a+)")
		if m == "sr" or m == "softreserve" then m = "reservas" elseif m == "lc" or m == "council" then m = "consejo" end
		if m and ns.Reparto.POR[m] then ns.Reparto:Poner(m) else ns.Print("se reparte por: " .. ns.Reparto:Datos().largo .. ". Para cambiarlo: /rr modo dados, reservas, gdkp o consejo.") end
	elseif pal == "fin" then T:Terminar()
	elseif pal == "mas" or pal == "más" then T:Alargar(10)
	elseif pal == "anular" then T:Anular()
	elseif pal == "faltan" then T:DecirFaltan()
	elseif pal == "mostrar" then T:MostrarBotin()
	elseif pal == "todo" then ns.Extras:RepartirTodo()
	elseif pal == "suerte" then ns.Extras:DecirSalon()
	elseif pal == "acta" then ns.UI.Copiar("Acta de la noche", ns.Extras:Acta())
	elseif pal == "reglas" then T:DecirReglas()
	elseif pal == "dados" then ns.Dados:Alternar()
	elseif pal == "quien" or pal == "quién" then ns.Red:Buscar(true)
	elseif pal == "red" then ns.Red:Diagnostico()
	elseif (pal == "raid" or pal == "grupo") and T:Elegido() then T:RaidRoll(T:Elegido(), pal == "grupo")
	else
		ns.Print("órdenes:")
		for _, l in ipairs(AYUDA) do DEFAULT_CHAT_FRAME:AddMessage("   |cffece5d2" .. l .. "|r") end
	end
end

SLASH_RAIDROLLREMIX1, SLASH_RAIDROLLREMIX2, SLASH_RAIDROLLREMIX3 = "/rr", "/raidroll", "/botin"
SlashCmdList["RAIDROLLREMIX"] = function(m) Orden(m) end
SLASH_RAIDROLLREMIXW1 = "/rrw"
SlashCmdList["RAIDROLLREMIXW"] = function(m) Orden(m, true) end
SLASH_RAIDROLLREMIXFALLOS1 = "/fallos"
SlashCmdList["RAIDROLLREMIXFALLOS"] = function() ns.Abrir("fallos") end
SLASH_RAIDROLLREMIXDADOS1 = "/dados"
SlashCmdList["RAIDROLLREMIXDADOS"] = function() ns.Dados:Alternar() end
SLASH_RAIDROLLREMIXRRT1 = "/rrt"
SlashCmdList["RAIDROLLREMIXRRT"] = function() ns.Reloj:Alternar() end
