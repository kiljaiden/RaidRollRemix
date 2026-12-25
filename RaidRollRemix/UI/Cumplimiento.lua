--[[ Raid Roll Remix 7 - UI/Cumplimiento.lua · página «Cumplimiento»: quién cumple y quién no.
       · izquierda: cada jugador, en cuántos jefes no ha fallado nada y si ha cumplido sus sanciones
       · derecha: intento por intento, regla por regla, quién cumplió y quién falló
     Todo sale solo de los fallos detectados: si anulas uno, aquí también cambia.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C, H, FX = UI.W, UI.C, UI.H, ns.Fallos
local V = {}

local function Pct(p) return (p >= 90 and H.verde or p >= 60 and H.naranja or H.rojo) .. p .. "%|r" end
local function Gente(ev) local n = 0; for _ in pairs(ev.gente) do n = n + 1 end return n end
local function Cuantos(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
local function Limpios(s, ev)
	local falla = {}
	for _, x in pairs(FX:Fallan(s, ev)) do for n in pairs(x) do if ev.gente[n] then falla[n] = true end end end
	local g = Gente(ev)
	return g - Cuantos(falla), g
end

UI.Paginas.cumplimiento = { titulo = "Cumplimiento", sub = "Quién cumple las reglas en cada jefe y quién ha cumplido ya sus sanciones",
	crear = function(p)
		V.j = W.Tabla(p, 0, 0, 392, 484, {
			{ t = "Jugador", f = function(x) return ns.Color(x.nombre, x.clase) end },
			{ t = "Jefes", w = 40, j = "RIGHT", f = function(x) return x.jefes end },
			{ t = "Limpios", w = 52, j = "RIGHT", f = function(x) return x.limpios end },
			{ t = "Cumple", w = 54, j = "RIGHT", s = 13, f = function(x) return x.pct and Pct(x.pct) or (H.tenue .. "-|r") end },
			{ t = "Sanciones", w = 104, j = "RIGHT", f = function(x)
				if x.fallos == 0 then return H.tenue .. "ninguna|r" end
				return H.verde .. x.si .. "|r / " .. (x.falta > 0 and H.naranja or H.tenue) .. x.falta .. "|r / " .. (x.no > 0 and H.rojo or H.tenue) .. x.no .. "|r"
			end },
		}, { vacio = "Se llenará solo en el primer jefe.", clic = function(_, x) V.quien = V.quien ~= x.nombre and x.nombre or nil; ns.Refrescar() end,
			tip = function(f, x)
				UI.Tip(f, x.nombre, "Sanciones: cumplidas / por cumplir / sin cumplir.")
				GameTooltip:AddDoubleLine("Cumplidas", x.si, 0.7, 0.7, 0.7, 0.5, 0.9, 0.5); GameTooltip:AddDoubleLine("Por cumplir", x.falta, 0.7, 0.7, 0.7, 1, 0.7, 0.3); GameTooltip:AddDoubleLine("Sin cumplir", x.no, 0.7, 0.7, 0.7, 1, 0.4, 0.35)
				GameTooltip:AddLine("Clic: ver sus reglas a la derecha", 0.5, 0.65, 0.55); GameTooltip:Show()
			end,
			pinta = function(r, x) if x.nombre == V.quien then UI.Marca(r, C.laton, 0.2) end end })
		V.e = W.Tabla(p, 402, 0, 418, 176, {
			{ t = "Hora", w = 46, f = function(e) return H.tenue .. date("%H:%M", e.t) .. "|r" end },
			{ t = "Jefe", f = function(e) return FX.ENC[e.key] and FX.ENC[e.key].name or e.key end },
			{ t = "Resultado", w = 76, f = function(e) return e.muerto and (H.verde .. "muerto|r") or e.wipe and (H.rojo .. "wipe|r") or (H.tenue .. "a medias|r") end },
			{ t = "Sin fallos", w = 70, j = "RIGHT", f = function(e) local l, g = Limpios(V.s, e); return l .. " de " .. g end },
		}, { vacio = "Aún no hay ningún jefe en esta sesión.", clic = function(_, e) V.ev = e; ns.Refrescar() end, pinta = function(r, e) if e == V.ev then UI.Marca(r, C.laton, 0.2) end end })
		V.r = W.Tabla(p, 402, -184, 418, 300, {
			{ t = "Regla", f = function(x) return x.r.name end },
			{ t = "Cumplen", w = 60, j = "RIGHT", f = function(x) return (x.mal == 0 and H.verde or H.naranja) .. x.bien .. "/" .. x.total .. "|r" end },
			{ t = "  Quién no", w = 160, f = function(x)
				if V.quien and V.ev and V.ev.gente[V.quien] then local n = x.quien[V.quien]; return n and ("  " .. H.rojo .. V.quien .. " falla" .. (n > 1 and (" x" .. n) or "") .. "|r") or ("  " .. H.verde .. V.quien .. " cumple|r") end
				return x.mal > 0 and ("  " .. H.rojo .. table.concat(x.lista, ", ") .. "|r") or ""
			end },
		}, { vacio = "Elige un jefe arriba.", tip = function(f, x)
			UI.Tip(f, x.r.name, x.r.desc)
			if x.mal > 0 then GameTooltip:AddLine("No cumplen: " .. table.concat(x.lista, ", "), 1, 0.4, 0.35, true); GameTooltip:Show() end
		end })
		local a = W.Boton(p, "Anunciar en la banda", 160, 26, function() FX:DecirCumplimiento(V.s) end, "oro"); a:SetPoint("TOPLEFT", 0, -492)
		local f = W.Boton(p, "Ver los fallos", 110, 26, function() ns.Abrir("fallos") end); f:SetPoint("TOPLEFT", 166, -492)
	end,
	pintar = function()
		local s = FX:Current()
		V.s = s
		V.j:Datos(FX:Cumplimiento(s))
		local evs, esta = s.eval or {}, false
		for _, e in ipairs(evs) do if e == V.ev then esta = true end end
		if not esta then V.ev = evs[1] end
		V.e:Datos(evs)
		local l, ev = {}, V.ev
		if ev then
			local fallan, g = FX:Fallan(s, ev), Gente(ev)
			for _, k in ipairs(ev.reglas) do
				local r = FX.RULE[k]
				if r then
					local x = { r = r, quien = fallan[k] or {}, lista = {}, total = g }
					for n in pairs(x.quien) do x.lista[#x.lista + 1] = n end
					table.sort(x.lista)
					x.mal = #x.lista; x.bien = math.max(0, g - x.mal)
					l[#l + 1] = x
				end
			end
			table.sort(l, function(a, b) if a.mal ~= b.mal then return a.mal > b.mal end return a.r.order < b.r.order end)
		end
		V.r:Datos(l)
	end }
