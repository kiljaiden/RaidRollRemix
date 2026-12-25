--[[ Raid Roll Remix 7 - UI/Pulls.lua · página «Pulls»: quién empezó cada combate y cómo.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, H, FX = UI.W, UI.H, ns.Fallos
local CANALES = { { "RAID", "Banda" }, { "RAID_WARNING", "Aviso de banda" }, { "PARTY", "Grupo" }, { "OFFICER", "Oficiales" }, { "GUILD", "Hermandad" }, { "SAY", "Decir" }, { "SELF", "Solo yo" } }
local T
UI.Paginas.pulls = { titulo = "Pulls", sub = "Quién empezó cada combate, con qué y si se adelantó a la cuenta",
	crear = function(p)
		local c = function() return FX:Cfg() end
		W.Giro(p, 0, 0, 200, CANALES, function() return c().pullChan end, function(v) c().pullChan = v end, "En vivo: %s")
		W.Giro(p, 206, 0, 200, CANALES, function() return c().pullReportChan end, function(v) c().pullReportChan = v end, "Informes: %s")
		W.Casilla(p, 420, -2, "Decirlo al momento", function() return c().pullAnnounce end, function(v) c().pullAnnounce = v end, "Solo lo dice quien lleva los fallos de la banda.", 160)
		W.Casilla(p, 590, -2, "Usar también los gritos del jefe", function() return c().pullYell end, function(v) c().pullYell = v end, "Si no se ve el primer golpe, se apunta por el grito, sin culpable.", 230)
		T = W.Tabla(p, 0, -32, 820, 452, {
			{ t = "Cuándo", w = 86, f = function(x) return H.tenue .. date("%d/%m %H:%M", x.t) .. "|r" end },
			{ t = "Jefe", w = 170, f = function(x) return x.jefe end },
			{ t = "Quién", w = 140, f = function(x) return x.quien and (ns.Color(x.quien, x.clase) .. (x.tanque and (H.tenue .. " tanque|r") or "")) or "-" end },
			{ t = "Cómo", f = function(x)
				local s = x.como == "proximidad" and (H.naranja .. "se acercó demasiado|r") or x.como == "grito" and (H.tenue .. "evento del jefe|r") or x.como == "golpe" and "un golpe" or (x.sid and GetSpellLink(x.sid)) or x.sname or "una habilidad"
				return s .. (x.mascota and (H.tenue .. " (mascota " .. x.mascota .. ")|r") or "")
			end },
			{ t = "Cuenta atrás", w = 120, f = function(x) return x.dbm and (H.rojo .. ("%.1f s antes"):format(x.dbm) .. "|r") or "" end },
		}, { vacio = "Aún no hay pulls.\nSe apuntan solos en la Ciudadela, el Sagrario Rubí y la Prueba del Cruzado.",
			clic = function(_, x) FX:ReportPull(x) end, tip = function(f, x) UI.Tip(f, "Clic: contarlo por el canal de informes", FX.PullText(x)) end })
		local a = W.Boton(p, "Contar el último", 130, 26, function() FX:ReportPull(FX:Pulls()[1], 1) end, "oro"); a:SetPoint("TOPLEFT", 0, -492)
		local b = W.Boton(p, "Probar", 80, 26, function() FX:Test() end, nil, "Apunta un pull de mentira a tu nombre, sin fallos."); b:SetPoint("TOPLEFT", 136, -492)
		local x = W.Boton(p, "Borrar todo", 110, 26, function() UI.Confirma("¿Borrar todos los pulls guardados?", function() wipe(FX:Pulls()) end) end, "rojo"); x:SetPoint("TOPLEFT", 710, -492)
	end,
	pintar = function() T:Datos(FX:Pulls()) end }
