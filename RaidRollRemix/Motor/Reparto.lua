--[[ Raid Roll Remix 7 - Motor/Reparto.lua
     EL MODO DE REPARTO: dados normales, reservas (SoftReserve), GDKP o consejo (Loot Council).
     Quien reparte lo cambia con un clic desde el botín, la ventanita o el panel; la banda se entera y los que llevan el addon ven
     el mismo modo. Los botones de cada objeto salen de aquí, así que son los mismos en todas las ventanas.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local R = {}
ns.Reparto = R

R.MODOS = {
	{ clave = "dados", nombre = "Dados", largo = "Dados normales", tip = "Se tira: Principal (MS), Secundaria (OS) o Codicia. Gana el dado más alto, con los descuentos por fallos.",
		aviso = "por dados: Principal (MS), Secundaria (OS) y Codicia" },
	{ clave = "reservas", nombre = "Reservas", largo = "Reservas (SoftReserve)", tip = "Lo reservado solo lo tiran quienes lo reservaron; el resto va por dados.",
		aviso = "con reservas (SoftReserve): lo reservado es de quien lo reservó y el resto va por dados" },
	{ clave = "gdkp", nombre = "GDKP", largo = "GDKP (subasta por oro)", tip = "Cada objeto se subasta por oro y el bote se reparte al final.",
		aviso = "por GDKP: cada objeto se subasta por oro y el bote se reparte" },
	{ clave = "consejo", nombre = "Consejo", largo = "Consejo (Loot Council)", tip = "Cada uno dice qué pide y el consejo vota a quién se le da.",
		aviso = "por consejo (Loot Council): decid qué pedís y el consejo decide" },
}
R.POR = {}
for _, m in ipairs(R.MODOS) do R.POR[m.clave] = m end

-- El modo que vale ahora: el último que hayan elegido el líder, un ayudante o quien reparte; si nadie ha dicho nada, el mío
function R:Modo()
	if self.ajeno and ns.EnGrupo() and ns.Fallos:CanEdit(self.de) then return self.ajeno end
	return R.POR[ns.db.reparto] and ns.db.reparto or "dados"
end
function R:Datos() return R.POR[self:Modo()] end

function R:Poner(clave)
	if not R.POR[clave] then return end
	if not ns.Mando() then ns.Print("el modo lo elige quien reparte.") return end
	if clave == self:Modo() then return end
	local a = ns.Tiradas:Activa()
	if (a and not a.pasivo) or ns.GDKP:Subasta() or ns.Consejo:Mias() > 0 then ns.Print("termina antes lo que está en marcha y luego cambia el modo.") return end
	ns.db.reparto, self.ajeno, self.de = clave, nil, nil
	if ns.EnGrupo() then ns.Decir("[Reparto] A partir de ahora se reparte " .. R.POR[clave].aviso .. ".", "RAID")
	else ns.Print("modo de reparto: " .. R.POR[clave].largo .. ".") end
	ns.Red:Modo()
	ns.Refrescar()
end
function R:Ajeno(de, clave) if R.POR[clave] then self.de, self.ajeno = de, clave; ns.Refrescar() end end

function R:Menu(ancla)
	local m = { { "¿Cómo se reparte?", titulo = true } }
	for _, x in ipairs(R.MODOS) do m[#m + 1] = { x.largo, function() R:Poner(x.clave) end, marca = x.clave == R:Modo(), tip = x.tip } end
	ns.UI.Menu(ancla, m, 220)
end

-- Lo normal en cada modo («Repartir todo» y las peticiones pasan por aquí)
function R:Lanzar(it, cat)
	local modo = self:Modo()
	if modo == "gdkp" and not cat then ns.GDKP:Empezar(it) elseif modo == "consejo" and not cat then ns.Consejo:Empezar(it) else ns.Tiradas:Empezar(it, cat) end
end

local CORTO = { MS = "MS", OS = "OS" }
-- Botones de un objeto pendiente: { corto, largo, ancho corto, ancho largo, función, explicación }
function R:Botones(it)
	local T, modo, b = ns.Tiradas, self:Modo(), {}
	if modo == "gdkp" then
		b[1] = { "Subastar", "Subastar", 66, 86, function() ns.GDKP:Empezar(it) end, "Empieza la subasta con la puja mínima de siempre (" .. ns.GDKP.Oro(ns.GDKP:Cfg().minPuja) .. ")." }
		b[2] = { "Desde...", "Subastar desde...", 60, 120, function()
			ns.UI.Pide("Puja mínima en oro para " .. it.nombre .. ":", ns.GDKP:Cfg().minPuja, function(t) local n = tonumber(t); if n and n > 0 then ns.GDKP:Empezar(it, math.floor(n)) end end)
		end, "Elige la puja mínima solo para este objeto." }
	elseif modo == "consejo" then
		b[1] = { "Al consejo", "Llevar al consejo", 78, 128, function() ns.Consejo:Empezar(it) end, "La banda dice qué pide y el consejo vota." }
	elseif #ns.Reservas:Presentes(it) > 0 then
		b[1] = { "Reserva", "Tirar la reserva", 62, 120, function() T:Empezar(it) end, "Solo entre quienes lo reservaron: " .. table.concat(ns.Reservas:Presentes(it), ", ") }
	else
		local n = 0
		for _, c in ipairs(ns.db.categorias) do
			if c.activa then
				n = n + 1
				b[#b + 1] = { CORTO[c.clave] or c.nombre:sub(1, 9), c.nombre, CORTO[c.clave] and 32 or 56, 84, function() T:Empezar(it, c.clave) end,
					"Lanza la tirada de " .. c.nombre .. " (/roll 100)." }
			end
		end
		if ns.db.modo ~= "rondas" and n > 1 then
			b[#b + 1] = { "Todas", "Todas", 46, 56, function() T:Empezar(it) end, "Una sola tirada con todas: " .. T:TextoCategorias() .. "." }
		end
	end
	if modo ~= "gdkp" and modo ~= "consejo" then b[#b + 1] = { "Raid", "Raid Roll", 40, 76, function() T:RaidRoll(it) end, "Raid Roll: sale uno al azar entre los conectados." } end
	return b
end
