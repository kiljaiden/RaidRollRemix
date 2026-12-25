--[[ Raid Roll Remix 7 - Motor/Bufos.lua
     Quién pone cada bufo de banda, a quién le falta y quién responde si falta al empezar un jefe (regla «No bufear a la
     banda» de Fallos: con alguien asignado, solo él se lleva el fallo).
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local B = {}
ns.Bufos = B

local function Set(...) local s = {}; for i = 1, select("#", ...) do local n = GetSpellInfo((select(i, ...))); if n then s[n] = true end end return s end
B.LISTA = {
	{ clave = "fort", nombre = "Entereza", clase = "PRIEST", ids = { 48161, 48162, 69377 } },
	{ clave = "espiritu", nombre = "Espíritu divino", clase = "PRIEST", ids = { 48073, 48074 } },
	{ clave = "sombras", nombre = "Protección contra las Sombras", clase = "PRIEST", ids = { 48169, 48170 } },
	{ clave = "marca", nombre = "Marca de lo Salvaje", clase = "DRUID", ids = { 48469, 48470, 69381 } },
	{ clave = "intelecto", nombre = "Intelecto Arcano", clase = "MAGE", ids = { 42995, 43002, 61316, 61024 }, mana = true },
	{ clave = "bendi", nombre = "Bendiciones", clase = "PALADIN", ids = { 20217, 25898, 48932, 48934, 48936, 48938, 20911, 25899 } },
}
local PRINCIPAL = { PRIEST = "fort", DRUID = "marca", MAGE = "intelecto", PALADIN = "bendi" }
local MANA = { MAGE = true, WARLOCK = true, PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true, HUNTER = true }

function B:Asignado(clave) return ns.db.bufos[clave] end
function B:Asignar(clave, quien) ns.db.bufos[clave] = quien; ns.Refrescar() end

-- La regla de Fallos pregunta aquí: { nombre } o nil (entonces responden todos los de la clase)
function B:Responsables(clase)
	local q = PRINCIPAL[clase] and ns.db and ns.db.bufos[PRINCIPAL[clase]]
	return q and ns.Plantilla()[q] and { q } or nil
end

-- A quién le falta cada bufo (solo los que se ven)
function B:Comprobar()
	local banda, res = ns.Plantilla(), {}
	for _, b in ipairs(self.LISTA) do
		b.set = b.set or Set(unpack(b.ids))
		local r = { bufo = b, faltan = {}, hay = false }
		for _, p in pairs(banda) do if p.clase == b.clase and p.linea then r.hay = true end end
		for n, p in pairs(banda) do
			if UnitIsVisible(p.unidad) and not UnitIsDeadOrGhost(p.unidad) and (not b.mana or MANA[p.clase]) then
				local tiene
				for i = 1, 40 do
					local a = UnitBuff(p.unidad, i)
					if not a then break end
					if b.set[a] then tiene = true break end
				end
				if not tiene then r.faltan[#r.faltan + 1] = n end
			end
		end
		table.sort(r.faltan)
		res[#res + 1] = r
	end
	self.ultimo, self.cuando = res, time()
	return res
end

function B:Decir()
	local algo
	for _, r in ipairs(self:Comprobar()) do
		if r.hay and #r.faltan > 0 then
			algo = true
			local q = ns.db.bufos[r.bufo.clave]
			ns.Decir(r.bufo.nombre .. (q and (" (" .. q .. ")") or "") .. ": falta a " .. (#r.faltan > 8 and (#r.faltan .. " jugadores") or table.concat(r.faltan, ", ")), "RAID")
		end
	end
	if not algo then ns.Decir("Bufos de banda completos.", "RAID") end
end
function B:DecirReparto()
	local l = {}
	for _, b in ipairs(self.LISTA) do if ns.db.bufos[b.clave] then l[#l + 1] = b.nombre .. ": " .. ns.db.bufos[b.clave] end end
	if #l == 0 then ns.Print("aún no hay nadie asignado.") return end
	ns.DecirLista("Bufos: ", l, "RAID", " · ")
end
