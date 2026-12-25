--[[ Raid Roll Remix 7 - UI/Ajustes.lua · página «Ajustes», en tres columnas.
     Creado por Crok y Don Arequipa. ]]
local _, ns = ...
local UI = ns.UI
local W, C = UI.W, UI.C
local cols = {}

local L = ns.Letra
L.hayBarras = true
L:Init(function() if not ns.db then return nil end ns.db.letra = ns.db.letra or { escala = ns.db.escala or 1 }; return ns.db.letra end)
L:Add("RaidRollRemixPanel", { escala = true })
for _, n in ipairs({ "RaidRollRemixDados", "RaidRollRemixDadosTaberna", "RaidRollRemixVentanaBotin", "RaidRollRemixVentanaBotinTaberna", "RaidRollRemixCarta", "RaidRollRemixRespuesta", "RaidRollRemixPuja",
	"RaidRollRemixRegla", "RaidRollRemixReloj", "RaidRollRemixTrato", "RaidRollRemixMenuDados", "RaidRollRemixCopia" }) do L:Add(n) end

local function Columna(p, x, w)
	local c = W.Caja(p, x, 0, w, 520, C.tapete)
	c.y = -8; cols[#cols + 1] = c
	function c:Ti(t) self.y = self.y - 4; W.Rotulo(self, 12, self.y, t); self.y = self.y - 17 end
	function c:Ch(t, tabla, k, tip) W.Casilla(self, 12, self.y, t, function() return tabla()[k] end, function(v) tabla()[k] = v end, tip, w - 24); self.y = self.y - 20 end
	function c:Nu(t, tabla, k, a, b, tip) W.Campo(self, 12, self.y, w - 24, t, 52, function() return tabla()[k] end, function(v) tabla()[k] = v end, { a, b }, tip); self.y = self.y - 23 end
	function c:Tx(t, tabla, k, tip) W.Campo(self, 12, self.y, w - 24, t, 130, function() return tabla()[k] end, function(v) tabla()[k] = v end, nil, tip); self.y = self.y - 23 end
	function c:Gi(valores, tabla, k, fmt, tip) W.Giro(self, 12, self.y, w - 24, valores, function() return tabla()[k] end, function(v) tabla()[k] = v end, fmt, tip); self.y = self.y - 26 end
	return c
end

UI.Paginas.ajustes = { titulo = "Ajustes", sub = "Pasa el ratón por encima de cada uno para saber qué hace. Si agrandas la letra, /reload recoloca las ventanas.",
	crear = function(p)
		local d = function() return ns.db end
		local fx = function() return ns.Fallos:Cfg() end
		local da = function() return ns.db.dados end
		local a = Columna(p, 0, 268)
		a:Ti("CÓMO SE TIRA")
		a:Gi({ { "categorias", "una tirada, por categorías" }, { "rondas", "rondas: Principal y Secundaria" } }, d, "modo", "%s", "Categorías: el rango dice qué pides (/roll 100, 99, 98). Rondas: siempre /roll 100.")
		for i = 1, 3 do
			local c = function() return ns.db.categorias[i] end
			W.Casilla(a, 12, a.y - 2, "", function() return c().activa end, function(v) c().activa = v end, nil, 18)
			local e = W.Campo(a, 34, a.y, 134, "", 130, function() return c().nombre end, function(v) if v ~= "" then c().nombre = v:sub(1, 16) end end)
			e.e:SetMaxLetters(16)
			W.Campo(a, 172, a.y, 84, "/roll", 48, function() return c().max end, function(v) c().max = math.floor(v) end, { 2, 1000 })
			a.y = a.y - 23
		end
		a:Nu("Segundos para tirar", d, "duracion", 5, 120); a:Nu("Segundos del desempate", d, "duracionDesempate", 5, 60)
		a:Gi({ { "RAID_WARNING", "aviso de banda" }, { "RAID", "chat de banda" } }, d, "canal", "Anunciar por %s")
		a:Ch("Cuenta atrás 5-4-3-2-1", d, "cuentaChat"); a:Ch("Avisar a mitad de tiempo", d, "avisoMitad")
		a:Ch("Cerrar si ya han contestado todos", d, "cerrarSiTodos", "Cuenta los dados y los que pulsan «Paso».")
		a:Ch("Desempatar solo", d, "desempateAuto")
		a:Ti("QUIÉN CUENTA")
		a:Ch("Solo los de la banda", d, "soloBanda")
		a:Gi({ { "avisar", "solo avisar" }, { "excluir", "no cuenta" }, { "no", "no mirar" } }, d, "validarClase", "Clase que no lo usa: %s", "Mira las clases que permite el objeto y el tipo de armadura.")
		a:Ch("Quien ya ganó Principal va detrás", d, "prioridadNoGanadores"); a:Nu("Horas que dura la noche", d, "horasNoche", 1, 24)
		local su = function() return ns.db.suerte end
		a:Ch("Racha: perder suma para la próxima", su, "activa", "Cada Principal que pierdes suma puntos a tu siguiente dado de Principal. Al ganar, vuelve a cero. Solo la aplica quien reparte.")
		a:Nu("Puntos por perder", su, "paso", 1, 50); a:Nu("Tope de la racha", su, "tope", 1, 100)

		local b = Columna(p, 276, 268)
		b:Ti("FALLOS")
		b:Ch("Detectarlos solos", fx, "enabled"); b:Ch("Solo en banda de 25 heroica", fx, "solo25H", "En las demás bandas no se apuntan fallos ni se restan de los dados."); b:Ch("Restarlos de los dados", fx, "applyRolls"); b:Ch("Lo dudoso queda por revisar", fx, "review")
		b:Ch("Decir cada fallo en el chat", fx, "announce")
		b:Gi({ { "RAID", "banda" }, { "RAID_WARNING", "aviso de banda" }, { "OFFICER", "oficiales" } }, fx, "announceChan", "Fallos por: %s")
		b:Ch("Susurrárselo al jugador", fx, "whisper"); b:Ch("Compartirlos con la banda", fx, "sync"); b:Ch("Cobrarlos al ganar un objeto", fx, "consumeOnWin", "Al ganar, sus fallos quedan cobrados y vuelve a tirar limpio.")
		b:Ch("Sesión nueva en cada banda", fx, "autoSession", "Si la anterior tiene más de 6 horas.")
		b:Ti("DETECCIÓN")
		b:Nu("Wipe: contar muertes hasta el %", fx, "wipePct", 1, 100); b:Nu("Lady: daño al controlado", fx, "mcDamage", 0, 200000); b:Nu("Lady: golpe con arma", fx, "disarmSwing", 0, 200000)
		b:Nu("Reina: segundos del pacto", fx, "pactSeconds", 1, 60); b:Nu("Sindragosa: por contragolpe", fx, "backlashVictims", 1, 25); b:Nu("Sindragosa: cargas de Helado", fx, "chilledStacks", 1, 50)
		b:Ti("BOTÍN")
		b:Gi({ { 2, "poco común" }, { 3, "raro" }, { 4, "épico" }, { 5, "legendario" } }, d, "calidadMin", "A la mesa desde: %s")
		b:Tx("Desencantador", d, "desencantador"); b:Tx("Banco", d, "banco")

		local c = Columna(p, 552, 268)
		c:Ti("VENTANITA DE DADOS")
		c:Ch("Abrirla con el botín del jefe", d, "abrirSola", "Solo cuando repartes tú."); c:Ch("Abrirla al empezar una tirada", da, "abrirAlTirar"); c:Ch("Abrirla con los dados sueltos", da, "abrirSueltas")
		local function Rehacer() if ns.Dados.F and ns.Dados.F:IsShown() then ns.Dados.F:Hide(); ns.Dados:Abrir() end end
		W.Giro(c, 12, c.y, 244, { { "clasica", "clásico" }, { "taberna", "taberna" } }, function() return da().piel end, function(v) da().piel = v; Rehacer() end, "Aspecto: %s"); c.y = c.y - 26
		c:Gi({ { 5, "5" }, { 8, "8" }, { 10, "10" }, { 15, "15" } }, da, "filas", "Filas: %s")
		local pct = {}; for i = 70, 160, 10 do pct[#pct + 1] = { i / 100, i .. "%" } end
		W.Giro(c, 12, c.y, 244, pct, function() return da().escala end, function(v) da().escala = v; Rehacer() end, "Tamaño: %s"); c.y = c.y - 26
		c:Ti("TARJETAS")
		c:Ch("Mandarlas a la banda al tirar", d, "popupBanda"); c:Ch("Verlas cuando reparte otro", d, "verPopup"); c:Ch("Ver la mía cuando reparto yo", d, "cartaPropia")
		c:Ch("Seguir las tiradas de otros", d, "seguirAjenas", "También las que se anuncian por el chat sin addon."); c:Ch("Aceptar peticiones de ayudantes", d, "pedirAyudantes")
		local t = W.Boton(c, "Probar tarjeta", 118, 22, function() ns.Cartas:Prueba() end); t:SetPoint("TOPLEFT", 12, c.y - 2)
		local r = W.Boton(c, "Probar la red", 118, 22, function() ns.Red:Diagnostico() end, nil, "Comprueba si el servidor entrega los mensajes entre addons."); r:SetPoint("TOPLEFT", 138, c.y - 2); c.y = c.y - 28
		W.Casilla(c, 12, c.y, "Botón en el minimapa", function() return not d().minimapa.oculto end, function(v) d().minimapa.oculto = not v; ns.Minimapa:Actualizar() end); c.y = c.y - 24
		L:Controls(c, 12, c.y - 4, { texto = C.marfil, tenue = C.tenue, acento = C.laton, fondo = C.hondo, sinNota = true }, true, 244)
	end,
	pintar = function() for _, c in ipairs(cols) do UI.Actualizar(c) end end }
