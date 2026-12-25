--[[ Raid Roll Remix - Motor/Reservas.lua
     Reservas de botín (soft reserve):
       · se importan pegando un texto (CSV de softres.it o líneas «Jugador: objeto, objeto»)
       · o los jugadores las piden susurrando «!sr [objeto]» mientras las reservas están abiertas
     Al tirar un objeto reservado solo cuentan los que lo reservaron y, si lo reservó uno solo que está en la
     banda, se le da directamente (las dos cosas se pueden apagar en Ajustes).
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local R = {}
ns.Reservas = R

local function cfg() return ns.db.reservas end
function R:Lista() return cfg().lista end

local function IdDe(texto)
	texto = tostring(texto or "")
	local id = tonumber(texto:match("item:(%d+)")) or tonumber(texto:match("^%s*#?(%d+)%s*$"))
	if id then return id end
	local _, link = GetItemInfo(ns.Trim(texto))
	return link and tonumber(link:match("item:(%d+)"))
end
R.IdDe = IdDe

local function Nombre(n)
	n = ns.Trim(n or "")
	if n == "" then return nil end
	return n:sub(1, 1):upper() .. n:sub(2)
end

-- Jugadores que reservaron un objeto (por ID)
function R:De(id)
	local out, visto = {}, {}
	if not id or ns.Reparto:Modo() ~= "reservas" then return out end
	for _, r in ipairs(self:Lista()) do
		if r.item == id and not visto[r.jugador] then visto[r.jugador] = true; out[#out + 1] = r.jugador end
	end
	table.sort(out)
	return out
end

-- De esos, los que están en la banda
function R:Presentes(it)
	local out, banda = {}, ns.Plantilla()
	if it.sinReserva then return out end
	for _, n in ipairs(self:De(it.id)) do if banda[n] or not ns.EnGrupo() then out[#out + 1] = n end end
	return out
end

function R:DeJugador(nombre)
	local out = {}
	for i, r in ipairs(self:Lista()) do if r.jugador == nombre then out[#out + 1] = { indice = i, r = r } end end
	return out
end

-- Devuelve true, o false y el motivo
function R:Anadir(jugador, id, deChat)
	jugador = Nombre(jugador)
	if not jugador or not id then return false, "falta el jugador o el objeto" end
	for _, r in ipairs(self:Lista()) do
		if r.jugador == jugador and r.item == id then return false, "ya estaba reservado" end
	end
	if deChat and #self:DeJugador(jugador) >= (cfg().porJugador or 2) then
		return false, "ya tienes " .. cfg().porJugador .. " reservas (escribe «!sr quitar» para empezar de nuevo)"
	end
	local nombre = GetItemInfo(id)
	table.insert(self:Lista(), { jugador = jugador, item = id, nombre = nombre, t = time() })
	ns.Refrescar()
	return true
end

function R:Quitar(i) table.remove(self:Lista(), i); ns.Refrescar() end
function R:Vaciar() wipe(self:Lista()); ns.Refrescar() end
function R:QuitarJugador(nombre)
	local l = self:Lista()
	for i = #l, 1, -1 do if l[i].jugador == nombre then table.remove(l, i) end end
	ns.Refrescar()
end

-- ---------------------------------------------------------------- importar

local function CamposCSV(linea)
	local out, campo, comillas = {}, {}, false
	for i = 1, #linea do
		local c = linea:sub(i, i)
		if c == '"' then comillas = not comillas
		elseif c == "," and not comillas then out[#out + 1] = table.concat(campo); campo = {}
		else campo[#campo + 1] = c end
	end
	out[#out + 1] = table.concat(campo)
	return out
end

-- Devuelve cuántas reservas entraron y cuántas líneas no se entendieron
function R:Importar(texto, reemplazar)
	texto = (texto or ""):gsub("\r", "")
	if reemplazar then wipe(self:Lista()) end
	local lineas = {}
	for l in (texto .. "\n"):gmatch("(.-)\n") do if ns.Trim(l) ~= "" then lineas[#lineas + 1] = l end end
	local ok, malas = 0, 0
	-- CSV de softres.it: cabecera con ItemId y Name
	local cab = lineas[1] and CamposCSV(lineas[1]:lower()) or {}
	local colId, colNombre
	for i, c in ipairs(cab) do
		c = ns.Trim(c)
		if c == "itemid" then colId = i elseif c == "name" then colNombre = i end
	end
	if colId and colNombre then
		for k = 2, #lineas do
			local f = CamposCSV(lineas[k])
			local id, jugador = tonumber(f[colId] or ""), f[colNombre]
			if id and jugador and self:Anadir(jugador, id) then ok = ok + 1 else malas = malas + 1 end
		end
		return ok, malas
	end
	-- líneas libres: «Jugador: objeto, objeto» · «Jugador - 50274» · «Jugador [enlace]»
	for _, l in ipairs(lineas) do
		local jugador = l:match("^%s*([^%s:%-,;%[|%d]+)")
		local alguno = false
		if jugador then
			for link in l:gmatch("|Hitem:(%d+)") do
				if self:Anadir(jugador, tonumber(link)) then ok = ok + 1 end
				alguno = true
			end
			if not alguno then
				for num in l:gmatch("(%d%d%d%d+)") do
					if self:Anadir(jugador, tonumber(num)) then ok = ok + 1 end
					alguno = true
				end
			end
		end
		if not alguno then malas = malas + 1 end
	end
	return ok, malas
end

function R:Exportar()
	local out = { "ItemId,Name,Item" }
	for _, r in ipairs(self:Lista()) do out[#out + 1] = ("%d,%s,\"%s\""):format(r.item, r.jugador, (GetItemInfo(r.item)) or r.nombre or "") end
	return table.concat(out, "\n")
end

-- ---------------------------------------------------------------- reservas por susurro

function R:Abrir(abrir)
	cfg().abiertas = abrir and true or false
	if abrir then
		ns.Decir(("Reservas abiertas: susurrad a %s «!sr [objeto]» (máximo %d por jugador). «!sr lista» para ver las vuestras."):format(ns.Me(), cfg().porJugador), "RAID")
	else
		ns.Decir("Reservas cerradas.", "RAID")
	end
	ns.Refrescar()
end

function R:Anunciar()
	local por = {}
	for _, r in ipairs(self:Lista()) do
		por[r.item] = por[r.item] or {}
		table.insert(por[r.item], r.jugador)
	end
	local n = 0
	for id, nombres in pairs(por) do
		local _, link = GetItemInfo(id)
		ns.Decir((link or ("objeto " .. id)) .. ": " .. table.concat(nombres, ", "), "RAID")
		n = n + 1
	end
	if n == 0 then ns.Print("no hay reservas.") end
end

local function Responder(a, msg) SendChatMessage("[Reservas] " .. msg, "WHISPER", nil, a) end

ns.On("CHAT_MSG_WHISPER", function(_, msg, autor)
	if not msg or not msg:lower():find("^%s*!sr") then return end
	local resto = ns.Trim(msg:gsub("^%s*![sS][rR]", "", 1))
	if resto:lower() == "lista" or resto == "" then
		local mias = R:DeJugador(autor)
		if #mias == 0 then Responder(autor, "no tienes reservas.") return end
		local t = {}
		for _, x in ipairs(mias) do local _, l = GetItemInfo(x.r.item); t[#t + 1] = l or ("objeto " .. x.r.item) end
		Responder(autor, "tus reservas: " .. table.concat(t, ", "))
		return
	end
	if resto:lower() == "quitar" then R:QuitarJugador(autor); Responder(autor, "reservas borradas."); return end
	if not cfg().abiertas then Responder(autor, "las reservas están cerradas.") return end
	local id = IdDe(resto)
	if not id then Responder(autor, "no encuentro ese objeto: pon su enlace (Mayús+clic) o su número.") return end
	local ok, err = R:Anadir(autor, id, true)
	local _, link = GetItemInfo(id)
	Responder(autor, ok and ("reservado: " .. (link or ("objeto " .. id))) or err)
end)
