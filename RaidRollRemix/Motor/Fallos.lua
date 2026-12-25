--[[
    Raid Roll Remix - Motor/Fallos.lua  (fallos y descuentos, 1.1)
    * Todas las reglas se detectan solas. Cada una con su forma de detectarse:
        death    morir por un hechizo                   hit      recibir golpes de un hechizo (N en X s)
        count    golpes contados (uno de cada N)         aura     recibir un aura
        multi    un hechizo alcanza a N jugadores a la vez (culpa: todos, el portador, el objetivo, los que
                 no son tanque o los tanques)
        adds     un add pega a jugadores que no son tanque (culpa a los tanques)
        noadds   no pegar a los adds mientras tocaba
        pull     quién inició el combate: por habilidad, golpe o proximidad, y si fue antes de acabar la
                 cuenta de DBM (detección de pulls con informe, idea del PullTracker de Crok)
        parar    seguir pegando al jefe después de que el líder pida parar en el chat
        afk      irse AFK sin avisar o tardar más de lo avisado
        pull+2s  frasco, comida, bufos y estar listo al empezar
        custom   lógica propia del jefe
    * Puntos de normal y de heroico editables por regla, y los datos de cada regla (hechizos, golpes,
      ventana, víctimas...) también, desde la pestaña Reglas.
    * Lo dudoso entra «pendiente» para que el líder lo confirme o lo anule (opción).
    * Los descuentos de la sesión se restan a las tiradas de la mesa de botín.
    * Sincronización con la banda: manda el maestro despojador (o el líder si no hay botín de maestro).
    Creado por Crok y Don Arequipa.
]]
local _, ns = ...
local FX = {}
ns.Fallos = FX
RaidRollRemixFallos = FX
FX.PREFIX = "RRWF1"

local band = bit.band
local format, floor, max = string.format, math.floor, math.max
local PLAYER_FLAG = COMBATLOG_OBJECT_TYPE_PLAYER or 0x400
local PET_FLAG = COMBATLOG_OBJECT_TYPE_PET or 0x1000
local CONTROL_PLAYER = COMBATLOG_OBJECT_CONTROL_PLAYER or 0x100

local function Me() return UnitName("player") end
local function InRaid() return GetNumRaidMembers() > 0 end
local function InGroup() return GetNumRaidMembers() > 0 or GetNumPartyMembers() > 0 end
local function Print(m) DEFAULT_CHAT_FRAME:AddMessage("|cffd4a017Raid Roll Remix|r: " .. tostring(m)) end
FX.Print = Print

-------------------------------------------------------------------------------
-- Encuentros
-------------------------------------------------------------------------------
FX.ENCOUNTERS = {
    { key = "gen",      raid = "GEN", name = "Cualquier jefe" },
    { key = "extra",    raid = "GEN", name = "Extras de banda" },
    { key = "reparto",  raid = "GEN", name = "Reparto del botín" },
    { key = "marrow",   raid = "ICC", name = "Lord Tuétano",        npcs = { 36612 } },
    { key = "lady",     raid = "ICC", name = "Lady Susurramuerte",  npcs = { 36855 } },
    { key = "gunship",  raid = "ICC", name = "Batalla de naves",    npcs = { 36939, 36948, 37215, 37540 }, noPull = true },
    { key = "saurfang", raid = "ICC", name = "Libramorte",          npcs = { 37813 } },
    { key = "fester",   raid = "ICC", name = "Panzachancro",        npcs = { 36626 } },
    { key = "rot",      raid = "ICC", name = "Carapútrea",          npcs = { 36627 } },
    { key = "putri",    raid = "ICC", name = "Profesor Putricidio", npcs = { 36678 } },
    { key = "princes",  raid = "ICC", name = "Príncipes de sangre", npcs = { 37970, 37972, 37973 } },
    { key = "queen",    raid = "ICC", name = "Reina Lana'thel",     npcs = { 37955 } },
    { key = "vali",     raid = "ICC", name = "Valithria",           npcs = { 36789 }, noPull = true },
    { key = "sindra",   raid = "ICC", name = "Sindragosa",          npcs = { 36853 } },
    { key = "lk",       raid = "ICC", name = "Rey Exánime",         npcs = { 36597, 39166 } },
    { key = "baltharus",raid = "SR",  name = "Baltharus",           npcs = { 39751 } },
    { key = "saviana",  raid = "SR",  name = "Saviana",             npcs = { 39747 } },
    { key = "zarithrian",raid = "SR", name = "Zarithrian",          npcs = { 39746 } },
    { key = "halion",   raid = "SR",  name = "Halion",              npcs = { 39863, 40142, 40146 } },
    { key = "beasts",   raid = "TOC", name = "Bestias de Rasganorte", npcs = { 34796, 35144, 34799, 34797 } },
    { key = "jaraxxus", raid = "TOC", name = "Lord Jaraxxus",       npcs = { 34780 } },
    { key = "champions",raid = "TOC", name = "Campeones de facción", npcs = { 34441, 34444, 34445, 34447, 34448, 34449, 34450, 34451,
        34453, 34454, 34455, 34456, 34458, 34459, 34460, 34461, 34463, 34465, 34466, 34467, 34468, 34469, 34470, 34471, 34472, 34473,
        34474, 34475, 34476 } },
    { key = "twins",    raid = "TOC", name = "Gemelas Val'kyr",     npcs = { 34496, 34497 } },
    { key = "anub",     raid = "TOC", name = "Anub'arak",           npcs = { 34564 } },
}
FX.ENC = {}
local NPC_ENC = {}
for _, e in ipairs(FX.ENCOUNTERS) do
    FX.ENC[e.key] = e
    for _, id in ipairs(e.npcs or {}) do NPC_ENC[id] = e.key end
end
FX.NPC_ENC = NPC_ENC

-- Gritos de inicio: respaldo cuando el registro de combate no ve el primer golpe
local ENGAGES = {
    ["The Scourge will wash over this world as a swarm of death and destruction!"] = "marrow",
    ["¡La Plaga inundará este mundo como una nube de muerte y destrucción!"] = "marrow",
    ["You have found your way here, because you are among the few gifted with true vision in a world cursed with blindness."] = "lady",
    ["So, the Light's vaunted justice has finally arrived? Shall I lay down Frostmourne and throw myself at your mercy, Fordring?"] = "lk",
    ["¿Así que por fin ha llegado la tan cacareada justicia de la Luz?"] = "lk",
    ["Hailing from the deepest, darkest caverns of the Storm Peaks, Gormok the Impaler!"] = "beasts",
    ["Trifling gnome! Your arrogance will be your undoing!"] = "jaraxxus",
    ["¡Gnomo insignificante! ¡Tu arrogancia será tu perdición!"] = "jaraxxus",
    ["Your world teeters on the brink of annihilation."] = "halion",
    ["¡Vuestro mundo se tambalea al borde de la aniquilación!"] = "halion",
}

-------------------------------------------------------------------------------
-- Reglas
--   pts = heroico, ptsN = normal (si falta, el mismo). Los campos de datos (spells, npcs, minHits, window,
--   victims, every..., carrier, cast, minLife, minDamage, secs) se pueden cambiar desde la pestaña Reglas.
--   doubt = entra pendiente de revisión si la opción está activa
-------------------------------------------------------------------------------
FX.RULES = {
    -- Cualquier jefe
    { key = "gen_death", enc = "gen", name = "Morir en un jefe", pts = 10, auto = "custom",
      desc = "Muerte durante un jefe. En un wipe solo cuentan las primeras muertes (ver Ajustes). No se suma si la muerte ya tiene un fallo concreto." },
    { key = "gen_pull", enc = "gen", name = "Pullear con una habilidad sin ser tanque", pts = 30, auto = "pull",
      desc = "El primero que golpea o lanza algo dañino al jefe no es tanque. Redirección y Secretos del oficio no cuentan; el cazador con Redirección reciente tampoco." },
    { key = "gen_pull_body", enc = "gen", name = "Pullear por proximidad (body pull)", pts = 30, auto = "pull",
      desc = "El jefe ataca primero a un jugador que no es tanque: se acercó demasiado." },
    { key = "gen_pull_early", enc = "gen", name = "Pullear antes de acabar la cuenta de DBM", pts = 20, auto = "pull", secs = 1,
      desc = "Empieza el combate cuando a la cuenta del pull de DBM le quedan más segundos de los indicados. Cuenta también para tanques." },
    { key = "gen_stopdps", enc = "gen", name = "No parar el dps cuando lo pide el líder", pts = 20, auto = "parar", secs = 6, grace = 2,
      words = "stop,parad,para dps,parar dps,stop dps,no pegar,no pegueis,dejad de pegar,deja de pegar,parad dps",
      desc = "El líder o un asistente escribe en banda una de las palabras; quien siga pegando al jefe después del margen, mientras dura la orden, se lleva el fallo. Las heridas periódicas no cuentan." },
    { key = "gen_flask", enc = "gen", name = "No tener frasco", pts = 20, auto = "custom",
      desc = "Al empezar cada jefe se miran los frascos de la banda (vale elixir de batalla + guardián). Como mucho uno por jugador y hora." },
    { key = "gen_food", enc = "gen", name = "No tener comida", pts = 10, auto = "custom",
      desc = "Al empezar cada jefe se mira «Bien alimentado». Como mucho uno por jugador y hora." },
    { key = "gen_need", enc = "gen", name = "Dar necesidad a un objeto verde o azul", pts = 20, auto = "custom",
      desc = "Mensaje de botín «ha elegido Necesidad» para un objeto poco común o raro dentro de la banda." },
    { key = "gen_dice", enc = "gen", name = "Perder el tiempo con dados troll", pts = 10, auto = "custom", doubt = true,
      desc = "Tirar varias veces o con otro rango durante una tirada que lanzas tú desde la mesa de botín." },
    -- Reparto del botín (los ve quien reparte)
    { key = "rep_reserva", enc = "reparto", name = "Tirar por algo reservado por otros", pts = 10, auto = "reparto",
      desc = "En modo Reservas: tira por un objeto que él no reservó mientras tiran quienes sí lo hicieron." },
    { key = "rep_clase", enc = "reparto", name = "Pedir de Principal algo que su clase no usa", pts = 10, auto = "reparto", doubt = true,
      desc = "Mira las clases que permite el objeto y el tipo de armadura." },
    { key = "rep_gdkp", enc = "reparto", name = "No pagar a tiempo lo ganado en la subasta", pts = 30, auto = "reparto", mins = 15,
      desc = "En GDKP: pasan los minutos indicados sin pagar. A mitad del plazo se le recuerda por susurro y, en cuanto paga, el fallo queda cumplido y deja de restar." },
    -- Extras (todo automático)
    { key = "afk_noaviso", enc = "extra", name = "Irse AFK sin avisar", pts = 30, auto = "afk", secs = 60,
      desc = "Lleva la marca AFK más de los segundos indicados dentro de la banda sin haber escrito antes «afk», «brb» o «vuelvo» en el chat de banda o grupo." },
    { key = "afk_demora", enc = "extra", name = "Irse AFK avisando y tardar más de lo acordado", pts = 20, auto = "afk", secs = 5,
      desc = "Avisó con un número de minutos («afk 5») o, si no dio número, con los minutos indicados aquí; vuelve más de un minuto tarde." },
    { key = "traps", enc = "extra", name = "Pisar las trampas (alarmas de espíritu)", pts = 20, auto = "hit", minHits = 1, window = 6,
      spells = { 70536, 70545, 70546, 70547 }, desc = "Recibe una alarma de espíritu de las trampas de la ciudadela." },
    { key = "notready", enc = "extra", name = "No estar listo al empezar (muerto, lejos o desconectado)", pts = 20, auto = "custom", doubt = true,
      desc = "Dos segundos después del pull: muerto, desconectado o tan lejos que el juego no lo ve." },
    { key = "nobuff", enc = "extra", name = "No bufear a la banda", pts = 20, auto = "custom", doubt = true, pct = 30,
      desc = "Al empezar: si a más del porcentaje de la banda le falta el bufo de una clase (Entereza, Marca, Intelecto o Bendiciones), se apunta a los de esa clase." },

    -- Lord Tuétano
    { key = "marrow_fire", enc = "marrow", name = "Morir absurdamente en el fuego (Llama fría)", pts = 30, auto = "death",
      spells = { 69146, 70823, 70824, 70825 } },
    { key = "marrow_spike", enc = "marrow", name = "Cazador que no pega a la púa de otro", pts = 30, auto = "custom", doubt = true,
      npcs = { 36619, 38711, 38712 }, minLife = 4,
      desc = "Una púa ósea vive más de los segundos indicados y un cazador vivo de la banda no le hizo ningún daño." },
    -- Lady
    { key = "lady_adds", enc = "lady", name = "No pegar a los adds en la primera fase", pts = 20, auto = "noadds", doubt = true, minDamage = 50000,
      npcs = { 37949, 37890, 38010, 38009, 38135, 38136 },
      desc = "Fase 1 (hasta que cae la Barrera de maná): jugadores que hicieron más daño que el mínimo y nada a los adds. Los tanques no cuentan." },
    { key = "lady_disarm", enc = "lady", name = "No desarmarse (controlado pegando con arma)", pts = 30, auto = "custom", doubt = true,
      desc = "Estando bajo Dominar mente, un golpe cuerpo a cuerpo suyo pasa del umbral de Ajustes." },
    { key = "lady_mc", enc = "lady", name = "Matar o hacer más de 13k de daño al controlado", pts = 30, auto = "custom",
      desc = "Daño de un jugador a otro bajo Dominar mente por encima del umbral de Ajustes, o darle el golpe mortal." },
    { key = "lady_shade", enc = "lady", name = "No esquivar el espíritu vengativo", pts = 10, auto = "count",
      srcNpc = 38222, everyH = 1, everyN = 2, everyTank = 3, dedupe = "src",
      desc = "Por intento: en heroico cada explosión; en normal cada 2; tanques cada 3." },
    -- Naves
    { key = "gun_side", enc = "gunship", name = "Pasar por el mismo lado del tanque y morir", pts = 20, auto = "custom", doubt = true,
      desc = "Morir durante la batalla de naves (en la nave enemiga o al caer)." },
    -- Libramorte
    { key = "saur_beasts", enc = "saurfang", name = "Tanques: no aturdir y/o no agrear las bestias", pts = 20, auto = "adds", doubt = true,
      npcs = { 38508 }, minHits = 3,
      desc = "Una bestia de sangre golpea las veces indicadas a jugadores que no son tanque: se apunta a los tanques." },
    -- Panzachancro
    { key = "fester_spore", enc = "fester", name = "Tener espora y no juntarse con la banda", pts = 30, auto = "custom", victims = 3,
      desc = "Al explotar su Espora de gas, menos jugadores de los indicados reciben Inoculación." },
    { key = "fester_blight", enc = "fester", name = "Morir por Añublo acre", pts = 30, auto = "death",
      spells = { 69195, 71219, 73031, 73032 } },
    -- Carapútrea
    { key = "rot_vomit", enc = "rot", name = "Vomitar a los melés (Gas vil)", pts = 30, auto = "multi", doubt = true, victims = 3, window = 1.5,
      blame = "todos", spells = { 69240, 71218, 73019, 73020, 72272, 72273 },
      desc = "Un mismo Gas vil alcanza a los jugadores indicados o más." },
    { key = "rot_explosion", enc = "rot", name = "Morir por la explosión del moco (no correr)", pts = 30, auto = "death",
      spells = { 69839, 69832, 69833, 73029, 73030 } },
    -- Putricidio
    { key = "putri_dps", enc = "putri", name = "No parar el dps cuando se indica", pts = 30, auto = "parar",
      desc = "Como «No parar el dps» de cualquier jefe, pero en Putricidio." },
    { key = "putri_plague", enc = "putri", name = "Morir por Peste desatada", pts = 30, auto = "death",
      spells = { 70911, 72854, 72855, 72856 } },
    { key = "putri_vars", enc = "putri", name = "No pegar a las variables durante el cambio de fase", pts = 30, auto = "noadds", doubt = true,
      minDamage = 20000, secs = 25, npcs = { 37697, 37562 }, cast = { 71621, 72850, 72851, 72852, 71893, 73121, 73122, 73123 },
      desc = "Desde que lanza el brebaje (cambio de fase) durante los segundos indicados: quien hizo daño pero nada al moco volátil ni a la nube de gas." },
    { key = "putri_goo", enc = "putri", name = "No esquivar el moco maleable", pts = 20, auto = "count",
      spells = { 72295, 72615, 74280, 74281, 70853, 72458, 72873, 72874 }, everyH = 2, everyN = 3, dedupe = 2,
      desc = "Por intento: un descuento cada 2 golpes en heroico y cada 3 en normal." },
    { key = "putri_bomb", enc = "putri", name = "Melés: no esquivar las botellas de gas", pts = 20, auto = "count",
      spells = { 71279, 72459, 72621, 72622 }, everyH = 2, everyN = 3, dedupe = 2,
      desc = "Explosión de la bomba de gas asfixiante. Por intento: cada 2 golpes en heroico y cada 3 en normal." },
    { key = "putri_p3", enc = "putri", name = "Fase 3: casters alcanzados por moco maleable", pts = 30, auto = "custom", doubt = true,
      spells = { 72295, 72615, 74280, 74281, 70853, 72458, 72873, 72874 },
      desc = "En la fase 3 (tras el segundo cambio), un lanzador de hechizos recibe moco maleable: no estaba con el marcado." },
    -- Príncipes
    { key = "pr_vortex", enc = "princes", name = "Mandar a volar al tanque por no separarse", pts = 30, ptsN = 10, auto = "multi", doubt = true,
      victims = 2, window = 1, blame = "noTanques", spells = { 72037, 72039, 73037, 73038, 73039 },
      desc = "Un vórtice de choque alcanza a un tanque junto con otros jugadores: se apunta a los que no son tanque." },
    { key = "pr_flames", enc = "princes", name = "No separarse con las llamas potenciadas", pts = 30, auto = "multi", doubt = true,
      victims = 4, window = 1.5, blame = "todos", spells = { 71393, 72789, 72790, 72791 },
      desc = "La explosión de la bola de llamas alcanza a los jugadores indicados o más." },
    { key = "pr_keleseth", enc = "princes", name = "Morir por quitarle el agro a Keleseth", pts = 30, auto = "custom",
      desc = "Un jugador que no es tanque muere por un golpe de Keleseth." },
    { key = "pr_kinetic", enc = "princes", name = "Dejar caer la bomba cinética", pts = 30, auto = "multi", doubt = true,
      victims = 1, window = 2, blame = "todos", spells = { 72052, 72800, 72801, 72802 },
      desc = "La bomba cinética toca el suelo y explota: se apunta a los alcanzados (revísalo y deja solo al que la tenía asignada)." },
    -- Reina
    { key = "bq_pact", enc = "queen", name = "Tardar más de 5 s en juntar el lazo (Pacto)", pts = 30, auto = "custom", doubt = true,
      desc = "El Pacto de los Caídos dura más de los segundos de Ajustes." },
    { key = "bq_fire", enc = "queen", name = "Dejar pésimo el fuego (Sombras enjambradas)", pts = 30, auto = "multi", doubt = true,
      victims = 4, window = 8, blame = "portador", spells = { 71267, 72635, 72636, 72637 }, carrier = { 71264, 71265, 72888, 72889, 72890 },
      desc = "El rastro de Sombras enjambradas quema a los jugadores indicados o más: se apunta al que lo llevaba." },
    { key = "bq_mc", enc = "queen", name = "Dejarse controlar (Frenesí incontrolable)", pts = 30, auto = "aura",
      spells = { 70923 } },
    -- Valithria
    { key = "vali_orbs", enc = "vali", name = "Entrar al sueño y no coger orbes", pts = 30, auto = "custom", doubt = true,
      desc = "Sale del Estado de sueño sin haber recibido Vigor esmeralda." },
    -- Sindragosa
    { key = "sin_cold", enc = "sindra", name = "No esquivar el Frío virulento", pts = 30, auto = "hit",
      spells = { 70123, 71047, 71048, 71049 }, window = 6 },
    { key = "sin_bomb", enc = "sindra", name = "No cubrirse de la bomba de escarcha", pts = 30, auto = "hit",
      spells = { 69845, 71053, 71054, 71055 }, window = 6 },
    { key = "sin_chilled", enc = "sindra", name = "Morir por Helado hasta los huesos", pts = 30, auto = "custom",
      desc = "Morir con más acumulaciones de Helado hasta los huesos que las de Ajustes." },
    { key = "sin_backlash", enc = "sindra", name = "Acumular magia desencadenada y dañar a la banda", pts = 30, auto = "custom",
      desc = "Su Contragolpe golpea a tantos jugadores como diga Ajustes o más." },
    { key = "sin_freeze", enc = "sindra", name = "Congelar a la banda (tumba con gente al lado)", pts = 30, auto = "custom", doubt = true,
      desc = "Su tumba de hielo atrapa a un jugador sin baliza: se apunta al de la baliza que tenía más cerca." },
    { key = "sin_tombpos", enc = "sindra", name = "Posicionar mal la tumba de hielo", pts = 30, auto = "custom", doubt = true, dist = 4,
      desc = "Dos balizas de escarcha quedan más cerca que la distancia indicada (en % del mapa) al caer las tumbas." },
    { key = "sin_tombextra", enc = "sindra", name = "Congelarse con el marcado (tumba sin baliza)", pts = 30, auto = "custom",
      desc = "Queda en una tumba de hielo sin haber tenido Baliza de escarcha." },
    -- Rey Exánime
    { key = "lk_plague_pass", enc = "lk", name = "No pasar la peste", pts = 30, auto = "custom", doubt = true,
      desc = "La Peste necrótica se le acaba (sin disipar) y salta a otro jugador en vez de a un add." },
    { key = "lk_plague_dispel", enc = "lk", name = "Limpiar mal la peste 2 veces o más", pts = 30, auto = "custom", doubt = true,
      desc = "Disipa la peste y salta a un jugador; a la segunda vez en el mismo intento." },
    { key = "lk_trap", enc = "lk", name = "Pisar la trampa de las Sombras", pts = 30, auto = "hit",
      spells = { 73539, 73529 }, window = 6 },
    { key = "lk_trap_tank", enc = "lk", name = "Tanque que no aparta al jefe de la trampa", pts = 30, auto = "multi", doubt = true,
      victims = 3, window = 1.5, blame = "tanques", spells = { 73539, 73529 },
      desc = "Una trampa de las Sombras alcanza a los jugadores indicados o más a la vez: se apunta a los tanques." },
    { key = "lk_orb", enc = "lk", name = "No moverse estando marcado por la esfera", pts = 30, auto = "multi", doubt = true,
      victims = 1, window = 1.5, blame = "todos", spells = { 69108, 73776, 73777, 73778 },
      desc = "La esfera de hielo llega y explota: se apunta a los alcanzados." },
    { key = "lk_spirit", enc = "lk", name = "Morir por agro de los espíritus", pts = 30, auto = "death",
      spells = { 70503, 73805, 73806, 73807 } },
    { key = "lk_defile", enc = "lk", name = "Quedarse dentro de Profanar", pts = 30, auto = "hit",
      spells = { 72754, 73708, 73709, 73710 }, window = 6, minHits = 3,
      desc = "3 golpes o más de Profanar en 6 segundos." },
    { key = "lk_defile_bad", enc = "lk", name = "Dejar mal Profanar", pts = 30, auto = "custom", doubt = true, victims = 4,
      spells = { 72754, 73708, 73709, 73710 }, cast = { 72762 },
      desc = "El Profanar lanzado sobre él acaba alcanzando a los jugadores indicados o más." },
    { key = "lk_valkyr", enc = "lk", name = "No salvarse de la Val'kyr (guerrero, mago, brujo)", pts = 30, auto = "custom",
      desc = "Un guerrero, mago o brujo muere por la caída (lo soltó la Val'kyr): podía salvarse." },
    { key = "lk_valkpos", enc = "lk", name = "Pésima posición en la fase de Val'kyrs", pts = 30, auto = "custom", doubt = true,
      desc = "Otra clase muere por la caída en la fase de Val'kyrs." },
    { key = "lk_redirect", enc = "lk", name = "No redireccionar los espíritus", pts = 30, auto = "adds", doubt = true,
      npcs = { 36701 }, minHits = 3,
      desc = "Un espíritu furioso golpea las veces indicadas a jugadores que no son tanque: se apunta a los tanques." },

    -- Sagrario Rubí
    { key = "hal_meteor", enc = "halion", name = "Pisar el fuego del meteoro", pts = 20, auto = "hit",
      spells = { 74648, 75877, 75878, 75879, 74641 }, window = 6, minHits = 2,
      desc = "2 golpes o más del fuego del meteoro en 6 segundos." },
    { key = "hal_cutter", enc = "halion", name = "Cortado por el Cortador crepuscular", pts = 30, auto = "hit",
      spells = { 74769, 77844, 77845, 77846 }, window = 6 },
    { key = "hal_combustion", enc = "halion", name = "No sacar la Combustión / el Consumo de la banda", pts = 30, auto = "custom", doubt = true,
      desc = "Al quitársele la marca, la explosión golpea a 3 jugadores o más." },
    { key = "hal_realm", enc = "halion", name = "Cambiar de reino de más", pts = 20, auto = "custom", doubt = true, minHits = 3,
      desc = "Entra o sale del reino crepuscular más veces de las indicadas en un intento." },
    { key = "sr_adds", enc = "zarithrian", name = "No controlar a los adds de Zarithrian", pts = 20, auto = "adds", doubt = true,
      npcs = { 39814 }, minHits = 3,
      desc = "Un add golpea las veces indicadas a jugadores que no son tanque: se apunta a los tanques." },
    { key = "sr_conflag", enc = "saviana", name = "No separarse con la Conflagración", pts = 20, auto = "multi", doubt = true,
      victims = 2, window = 2, blame = "portador", spells = { 74454, 74455, 74456, 74457 }, carrier = { 74452, 74453 },
      desc = "La Conflagración alcanza a otros jugadores: se apunta al que la llevaba." },
    { key = "sr_split", enc = "baltharus", name = "No pegar al clon de Baltharus", pts = 20, auto = "noadds", doubt = true, minDamage = 20000,
      npcs = { 39899 },
      desc = "Mientras vive el clon: quien hizo daño pero nada al clon." },
}
FX.RULE = {}
for i, r in ipairs(FX.RULES) do r.order = i; FX.RULE[r.key] = r end

-- Parámetros que se pueden cambiar en cada regla: clave = { texto, tipo }
FX.PARAMS = {
    { "spells", "Hechizos (IDs separados por comas)", "lista" },
    { "npcs", "PNJ (IDs separados por comas)", "lista" },
    { "carrier", "Aura del portador (IDs)", "lista" },
    { "cast", "Lanzamiento que lo activa (IDs)", "lista" },
    { "minHits", "Golpes necesarios", "num" },
    { "window", "Ventana (segundos)", "num" },
    { "victims", "Jugadores alcanzados", "num" },
    { "secs", "Segundos", "num" },
    { "mins", "Minutos", "num" },
    { "grace", "Margen (segundos)", "num" },
    { "minLife", "Vida mínima (segundos)", "num" },
    { "minDamage", "Daño mínimo para contar", "num" },
    { "pct", "Porcentaje de la banda", "num" },
    { "dist", "Distancia (% del mapa)", "num" },
    { "everyH", "Uno de cada N golpes (heroico)", "num" },
    { "everyN", "Uno de cada N golpes (normal)", "num" },
    { "everyTank", "Uno de cada N golpes (tanques)", "num" },
    { "words", "Palabras del líder (separadas por comas)", "texto" },
    { "blame", "A quién se apunta", "culpa" },
}
FX.BLAME = { { "todos", "Todos los alcanzados" }, { "portador", "El portador" }, { "noTanques", "Los que no son tanque" }, { "tanques", "Los tanques" } }

local SET = {
    plague      = { 70337, 73912, 73913, 73914, 70338, 73785, 73786, 73787 },
    fury        = { 72350, 72351 },
    backlash    = { 69770, 71044, 71045, 71046 },
    combustExpl = { 74630, 75882, 75883, 75884, 74802, 75874, 75875, 75876 },
    inoculated  = { 69291, 72101, 72102, 72103 },
    dream       = { 70766 },
    vigor       = { 70873, 71941 },
    twilight    = { 74807 },
    manaBarrier = { 70842 },
}
local function BuildSet(ids)
    local s = {}
    for _, id in ipairs(ids or {}) do
        s[id] = true
        local n = GetSpellInfo(id)
        if n then s[n] = true end
    end
    return s
end
for k, ids in pairs(SET) do SET[k] = BuildSet(ids) end
local MC_AURA, PACT_AURA, CHILLED, BEACON, TOMB = 71289, 71340, 70106, 70126, 70157
local GAS_SPORE = 69279
local COMBUSTION = { [74562] = true, [74792] = true }
local MD_SPELLS = { [34477] = true, [35079] = true, [57934] = true, [59628] = true }
local FLASKS = {
    [53755] = true, [53758] = true, [53760] = true, [54212] = true, [53752] = true, [62380] = true,
    [67016] = true, [67017] = true, [67018] = true, [17626] = true, [17627] = true, [17628] = true, [17629] = true,
    [28518] = true, [28519] = true, [28520] = true, [28521] = true, [28540] = true, [42735] = true, [46837] = true, [46839] = true,
}
local ELIX_BATTLE = BuildSet({ 53748, 53749, 53746, 60340, 60341, 60344, 60345, 60346, 33721, 28497, 54452 })
local ELIX_GUARD = BuildSet({ 53751, 53763, 53764, 60343, 60347, 53747, 39627, 39628, 28509, 28514 })
local FOOD = BuildSet({ 57399, 57079, 57111, 57325, 57327, 57329, 57332, 57334, 57356, 57358, 57360, 57363, 57365, 57367, 57371, 57373, 59230, 65247, 66623, 43722 })
-- bufos de clase: proveedor = { conjunto }
local BUFFS = {
    PRIEST = BuildSet({ 48161, 48162, 69377 }),
    DRUID = BuildSet({ 48469, 48470, 69381 }),
    MAGE = BuildSet({ 42995, 43002, 61316, 61024 }),
    PALADIN = BuildSet({ 20217, 25898, 48932, 48934, 48936, 48938, 20911, 25899 }),
}
local BUFF_TEXT = { PRIEST = "Entereza", DRUID = "Marca de lo Salvaje", MAGE = "Intelecto Arcano", PALADIN = "Bendiciones" }
local TANK_AURAS = { [71] = true, [5487] = true, [9634] = true, [48263] = true, [25780] = true }
local NEED_EXCEPT = { [43102] = true }   -- Orbe congelado
local CASTERS = { MAGE = true, WARLOCK = true, PRIEST = true }
-- hechizos y eventos que no cuentan como pull (bufos, redirecciones, rituales...)
local PULL_IGNORE = BuildSet({ 53338, 1130, 14323, 14324, 14325, 57934, 34477, 48934, 48938, 25898, 48932, 20217, 48469, 48470, 42995,
    43002, 48161, 48162, 48073, 48074, 43015, 43017, 47440, 47436, 25899, 20911, 53601, 54646, 10060, 29166, 2825, 32182, 29893,
    43987, 698, 818, 73510, 73816 })
local PULL_EVENTS = { SWING_DAMAGE = true, SWING_MISSED = true, RANGE_DAMAGE = true, RANGE_MISSED = true, SPELL_DAMAGE = true,
    SPELL_MISSED = true, SPELL_PERIODIC_DAMAGE = true, SPELL_BUILDING_DAMAGE = true, DAMAGE_SHIELD = true, DAMAGE_SPLIT = true,
    SPELL_CAST_START = true, SPELL_CAST_SUCCESS = true, SPELL_AURA_APPLIED = true }

-------------------------------------------------------------------------------
-- Datos guardados
-------------------------------------------------------------------------------

local CFG_DEFAULTS = {
    enabled = true, solo25H = true, applyRolls = true, announce = true, announceChan = "RAID", whisper = false, sync = true,
    review = false, consumeOnWin = false, autoSession = true, wipePct = 20, mcDamage = 13000, pactSeconds = 5,
    backlashVictims = 4, chilledStacks = 6, disarmSwing = 4000, seq = 0,
    -- pulls
    pullAnnounce = true, pullChan = "RAID", pullReportChan = "RAID", pullYell = true,
}
function FX:DB()
    RaidRollRemixDB = RaidRollRemixDB or {}
    RaidRollRemixDB.fallos = RaidRollRemixDB.fallos or {}
    local d = RaidRollRemixDB.fallos
    d.cfg = d.cfg or {}
    for k, v in pairs(CFG_DEFAULTS) do if d.cfg[k] == nil then d.cfg[k] = v end end
    d.rules = d.rules or {}
    d.sessions = d.sessions or {}
    d.tanks = d.tanks or {}
    d.pulls = d.pulls or {}
    return d
end
function FX:Cfg() return self:DB().cfg end

function FX:RuleOn(key)
    local o = self:DB().rules[key]
    if o and o.on ~= nil then return o.on end
    return true
end
function FX:SetRuleOn(key, v)
    local d = self:DB(); d.rules[key] = d.rules[key] or {}; d.rules[key].on = v
end
-- Puntos: pts = heroico, ptsN = normal (por defecto el mismo que heroico)
function FX:RulePts(key, heroic)
    local r = FX.RULE[key]; if not r then return 0 end
    local o = self:DB().rules[key] or {}
    if not heroic then return o.ptsN or r.ptsN or r.pts end
    return o.pts or r.pts
end
function FX:SetRulePts(key, v, normal)
    local d = self:DB(); d.rules[key] = d.rules[key] or {}
    if normal then d.rules[key].ptsN = v else d.rules[key].pts = v end
end
function FX:ResetRules() wipe(self:DB().rules); wipe(FX.setCache) end
function FX:ResetRule(key) self:DB().rules[key] = nil; FX.setCache[key] = nil end

-- Datos de una regla con lo que haya cambiado el jugador
function FX:Param(r, k)
    if not r then return nil end
    local o = self:DB().rules[r.key]
    if o and o[k] ~= nil then return o[k] end
    return r[k]
end
function FX:SetParam(key, k, v)
    local d = self:DB(); d.rules[key] = d.rules[key] or {}; d.rules[key][k] = v
    FX.setCache[key] = nil
end
-- Conjuntos (por ID y por nombre del hechizo) de las listas de una regla
FX.setCache = {}
local function MakeSet(ids, conNombre)
    local s = {}
    for _, id in ipairs(ids or {}) do
        s[id] = true
        if conNombre then local n = GetSpellInfo(id); if n then s[n] = true end end
    end
    return s
end
local function CachedSet(r, k, conNombre)
    local c = FX.setCache[r.key]
    if not c then c = {}; FX.setCache[r.key] = c end
    if not c[k] then c[k] = MakeSet(FX:Param(r, k), conNombre) end
    return c[k]
end
function FX:SpellSet(r) return CachedSet(r, "spells", true) end
function FX:NpcSet(r) return CachedSet(r, "npcs", false) end
function FX:CarrierSet(r) return CachedSet(r, "carrier", true) end
function FX:CastSet(r) return CachedSet(r, "cast", false) end

-------------------------------------------------------------------------------
-- Planificador simple
-------------------------------------------------------------------------------
local timers = {}
local function After(delay, fn) timers[#timers + 1] = { GetTime() + delay, fn } end
FX.After = After

-------------------------------------------------------------------------------
-- Banda
-------------------------------------------------------------------------------
local roster = {}
FX.roster = roster
FX.petOwner = {}
local function UpdateRoster()
    wipe(roster)
    wipe(FX.petOwner)
    if InRaid() then
        for i = 1, GetNumRaidMembers() do
            local name, rank, group, _, _, class, _, online = GetRaidRosterInfo(i)
            if name then
                roster[name] = { unit = "raid" .. i, rank = rank, group = group, class = class, online = online }
                local pg = UnitGUID("raidpet" .. i)
                if pg then FX.petOwner[pg] = name end
            end
        end
    else
        roster[Me()] = { unit = "player", rank = IsPartyLeader() and 2 or 0, group = 1, class = select(2, UnitClass("player")), online = true }
        local pg = UnitGUID("pet")
        if pg then FX.petOwner[pg] = Me() end
        for i = 1, GetNumPartyMembers() do
            local n = UnitName("party" .. i)
            if n then
                roster[n] = { unit = "party" .. i, rank = 0, group = 1, class = select(2, UnitClass("party" .. i)), online = UnitIsConnected("party" .. i) }
                local pg = UnitGUID("partypet" .. i)
                if pg then FX.petOwner[pg] = n end
            end
        end
    end
end
local function RaidSize() local n = 0 for _ in pairs(roster) do n = n + 1 end return max(1, n) end
local function IsMember(name, flags)
    return name and roster[name] and (not flags or band(flags, PLAYER_FLAG) > 0)
end
function FX:ClassOf(name) return roster[name] and roster[name].class or select(2, UnitClass(name or "")) end

local tankCache = {}
function FX:TankOverride(name) return self:DB().tanks[name] end
function FX:CycleTank(name)
    local t = self:DB().tanks
    if t[name] == nil then t[name] = true elseif t[name] == true then t[name] = false else t[name] = nil end
    tankCache[name] = nil
    return t[name]
end
function FX:IsTank(name)
    local o = self:DB().tanks[name]
    if o ~= nil then return o end
    local r = roster[name]
    if not r then return false end
    if r.unit and GetPartyAssignment and GetPartyAssignment("MAINTANK", r.unit) then return true end
    local c = tankCache[name]
    if c and GetTime() - c.t < 20 then return c.v end
    local v = false
    if r.unit and UnitExists(r.unit) then
        for i = 1, 40 do
            local n, _, _, _, _, _, _, _, _, _, id = UnitAura(r.unit, i, "HELPFUL")
            if not n then break end
            if TANK_AURAS[id] and (id ~= 25780 or r.class == "PALADIN") then v = true break end
        end
    end
    tankCache[name] = { t = GetTime(), v = v }
    return v
end

function FX:Authority()
    if InRaid() then
        local method, _, mlRaid = GetLootMethod()
        if method == "master" and mlRaid then local n = GetRaidRosterInfo(mlRaid); if n then return n end end
        for i = 1, GetNumRaidMembers() do local n, rank = GetRaidRosterInfo(i); if rank == 2 then return n end end
    elseif GetNumPartyMembers() > 0 then
        local method, mlParty = GetLootMethod()
        if method == "master" and mlParty then
            if mlParty == 0 then return Me() end
            return UnitName("party" .. mlParty)
        end
        if IsPartyLeader() then return Me() end
        local li = GetPartyLeaderIndex and GetPartyLeaderIndex()
        if li and li > 0 then return UnitName("party" .. li) end
    end
    return Me()
end
function FX:IsAuthority() return self:Authority() == Me() end
function FX:CanEdit(name)
    name = name or Me()
    if not InGroup() then return name == Me() end
    if self:Authority() == name then return true end
    local r = roster[name]
    if InRaid() then return r and (r.rank or 0) >= 1 end
    return r and r.rank == 2
end

-------------------------------------------------------------------------------
-- Zona y dificultad
-------------------------------------------------------------------------------
local function InstanceKind()
    local name, itype, diff, _, maxPlayers, dyn, isDyn = GetInstanceInfo()
    if itype ~= "raid" or not name then return nil end
    local low = name:lower()
    local heroic = (diff and diff >= 3) or (isDyn and dyn == 1) or false
    if low:find("corona de hielo", 1, true) or low:find("icecrown", 1, true) then return "ICC", heroic, maxPlayers end
    if low:find("rub", 1, true) then return "SR", heroic, maxPlayers end
    if low:find("cruzado", 1, true) or low:find("crusader", 1, true) then return "TOC", heroic, maxPlayers end
    return nil
end
FX.InstanceKind = InstanceKind
-- Los fallos son solo de banda de 25 heroica (se puede quitar en Ajustes)
function FX:Vale25H() return not self:Cfg().solo25H or ns.Registro:CurrentDiff() == "h25" end
-- ¿Se restan ahora? En otra banda no; fuera de una banda sí, por si el botín se reparte después
function FX:Cuentan()
    local c = self:Cfg()
    if not c.applyRolls then return false end
    local dif = c.solo25H and ns.Registro:CurrentDiff()
    return not dif or dif == "h25"
end
local function IsHeroic() local _, h = InstanceKind(); return h and true or false end

-------------------------------------------------------------------------------
-- Sesiones y entradas
-------------------------------------------------------------------------------
-- estados: ok (cuenta), pending (pendiente), void (anulado), paid (cobrado al ganar)
local function NewId()
    local c = FX:Cfg(); c.seq = (c.seq or 0) + 1
    return Me() .. "-" .. time() % 100000 .. "-" .. c.seq
end
function FX:FindSession(sid)
    for _, s in ipairs(self:DB().sessions) do if s.id == sid then return s end end
end
function FX:Current()
    local d = self:DB()
    local s = d.cur and self:FindSession(d.cur)
    if not s then s = self:NewSession(true) end
    return s
end
function FX:SessionTitle()
    local kind, heroic, size = InstanceKind()
    if kind then return format("%s %d%s", kind, size or 10, heroic and "H" or "N") end
    local z = GetRealZoneText()
    return (z and z ~= "") and z or "Sesión"
end
function FX:NewSession(silent, sid, start, title, by)
    local d = self:DB()
    local s = { id = sid or NewId(), start = start or time(), title = title or self:SessionTitle(), by = by or Me(), list = {}, flask = {} }
    table.insert(d.sessions, 1, s)
    while #d.sessions > 30 do table.remove(d.sessions) end
    d.cur = s.id
    if not silent then
        self:Broadcast(format("N^%s^%d^%s", s.id, s.start, s.title))
        Print("Nueva sesión de fallos: " .. s.title .. ". Los descuentos empiezan de cero.")
    end
    self:Changed()
    return s
end
function FX:FindEntry(s, id)
    for _, e in ipairs(s.list) do if e.id == id then return e end end
end

function FX:Penalty(name, s)
    if not self:Cuentan() then return 0 end
    s = s or self:Current()
    local p = 0
    for _, e in ipairs(s.list) do if e.player == name and e.state == "ok" then p = p + (e.pts or 0) end end
    return p
end
function FX:Totals(s)
    s = s or self:Current()
    local by, list = {}, {}
    for _, e in ipairs(s.list) do
        local t = by[e.player]
        if not t then t = { name = e.player, class = e.class, n = 0, pts = 0, pending = 0, paid = 0 }; by[e.player] = t; list[#list + 1] = t end
        if e.state == "ok" then t.n = t.n + 1; t.pts = t.pts + (e.pts or 0)
        elseif e.state == "pending" then t.pending = t.pending + 1
        elseif e.state == "paid" then t.paid = t.paid + (e.pts or 0) end
    end
    table.sort(list, function(a, b) if a.pts ~= b.pts then return a.pts > b.pts end return a.name < b.name end)
    return list
end
function FX:PendingCount(s)
    s = s or self:Current()
    local n = 0
    for _, e in ipairs(s.list) do if e.state == "pending" then n = n + 1 end end
    return n
end

-- ---- ¿Cumple cada uno lo que dice su fallo? e.cumple: nil (por cumplir), "si" o "no"; e.cnota: cuándo y cómo
local function Marcar(s, e, v, nota)
    e.cumple, e.cnota = v, nota
    if FX:CanEdit() then FX:Broadcast(format("C^%s^%s^%s^%s", s.id, e.id, v, tostring(nota or ""):gsub("[%^|\n]", " "):sub(1, 90))) end
end
function FX:Cumplir(name, nota)
    local s, n = self:Current(), 0
    for _, e in ipairs(s.list) do if e.player == name and e.state == "ok" and e.cumple ~= "si" then n = n + 1; Marcar(s, e, "si", nota) end end
    if n > 0 then self:Changed() end
end
function FX:Incumplir(name, nota)
    if not InGroup() then return end
    local s, pts = self:Current(), 0
    if self:Penalty(name, s) <= 0 then return end
    for _, e in ipairs(s.list) do if e.player == name and e.state == "ok" and not e.cumple then pts = pts + (e.pts or 0); Marcar(s, e, "no", nota) end end
    if pts > 0 then self:Decir(format("[Fallo] %s aún no ha cumplido su descuento (-%d): %s", name, pts, nota or "")); self:Changed() end
end
-- Ha arreglado lo que hizo mal (p. ej. pagar tarde): deja de restar
function FX:Saldar(id, nota)
    for _, s in ipairs(self:DB().sessions) do
        local e = self:FindEntry(s, id)
        if e then
            Marcar(s, e, "si", nota)
            self:Decir(format("[Fallo] %s ya ha cumplido: %s.", e.player, nota or ""))
            if e.state == "ok" or e.state == "pending" then self:SetState(s, e, "paid") else self:Changed() end
            return
        end
    end
end

function FX:Changed() if self.OnChange then self.OnChange() end end

-- avisos al chat (con cola para no saturar)
local chatQueue, lastChat = {}, 0
local function QueueChat(msg, chan, target) chatQueue[#chatQueue + 1] = { msg, chan, target } end
local function AnnounceEntry(e)
    local c = FX:Cfg()
    local r = FX.RULE[e.rule]
    local txt = format("[Fallo] %s: %s (-%d)%s. Descuento total: -%d", e.player, r and r.name or e.rule, e.pts or 0,
        (e.note and e.note ~= "") and (" - " .. e.note) or "", FX:Penalty(e.player))
    if c.announce and InGroup() and ((e.src == "auto" and FX:IsRecorder()) or (e.src ~= "auto" and e.by == Me() and FX:CanEdit())) then
        local chan = c.announceChan
        if chan == "RAID" and not InRaid() then chan = "PARTY" end
        QueueChat(txt, chan)
    end
    if c.whisper and e.player ~= Me() and roster[e.player] then QueueChat("Raid Roll Remix: " .. txt, "WHISPER", e.player) end
end

function FX:Decir(txt)
    local c = self:Cfg()
    if not c.announce or not InGroup() or not self:IsRecorder() then return end
    QueueChat(txt, c.announceChan == "RAID" and not InRaid() and "PARTY" or c.announceChan)
end

local function Clean(s) return (tostring(s or ""):gsub("[%^|\n]", " ")) end
local function EntryMsg(sid, e)
    return format("A^%s^%s^%s^%s^%s^%d^%s^%d^%s^%s^%s", sid, e.id, e.player, e.class or "", e.rule, e.pts or 0,
        e.enc or "", e.t or time(), e.state, e.src or "", Clean(e.note):sub(1, 80))
end

-- Añadir un fallo. opts: note, src ("auto"/"manual"), enc, pts, doubt
function FX:Add(player, ruleKey, opts)
    opts = opts or {}
    local r = FX.RULE[ruleKey]
    if not r or not player then return end
    local c = self:Cfg()
    if opts.src == "auto" then
        if not c.enabled or not self:RuleOn(ruleKey) or not self:CanDetect() or not self:Vale25H() then return end
    end
    local s = self:Current()
    local heroic = IsHeroic()
    local e = {
        id = NewId(), player = player, class = self:ClassOf(player), rule = ruleKey,
        pts = opts.pts or self:RulePts(ruleKey, heroic), enc = opts.enc or (self.enc and self.enc.key) or r.enc,
        t = time(), note = opts.note, src = opts.src or "manual", by = Me(),
        state = (opts.src == "auto" and r.doubt and c.review) and "pending" or "ok",
    }
    table.insert(s.list, e)
    if (e.src == "auto" and self:IsRecorder()) or (e.src ~= "auto" and self:CanEdit()) then self:Broadcast(EntryMsg(s.id, e)) end
    if e.state == "ok" then AnnounceEntry(e)
    elseif opts.src == "auto" then Print(format("Fallo pendiente de revisar: |cffffd140%s|r - %s", player, r.name)) end
    self:Changed()
    return e
end
function FX:AutoAdd(player, ruleKey, note) return self:Add(player, ruleKey, { src = "auto", note = note }) end

function FX:SetState(s, e, state)
    if not e or e.state == state then return end
    local wasPending = e.state == "pending"
    if state == "x" then
        for i, x in ipairs(s.list) do if x == e then table.remove(s.list, i) break end end
    else
        e.state = state
    end
    if self:CanEdit() then self:Broadcast(format("S^%s^%s^%s", s.id, e.id, state)) end
    if wasPending and state == "ok" then AnnounceEntry(e) end
    self:Changed()
end

-- cambiar los puntos de un fallo ya apuntado
function FX:SetPts(s, e, v)
    if not e or not v then return end
    e.pts = math.max(0, math.floor(v))
    if self:CanEdit() then self:Broadcast(EntryMsg(s.id, e)) end
    self:Changed()
end

-- cobrar los descuentos al ganar un objeto (opción)
function FX:OnWin(name)
    if not self:Cfg().consumeOnWin or not name or not self:Cuentan() then return end
    local s = self:Current()
    for _, e in ipairs(s.list) do if e.player == name and e.state == "ok" then self:SetState(s, e, "paid") end end
end

-- anunciar la lista de descuentos
function FX:AnnounceTotals(s)
    s = s or self:Current()
    local t = self:Totals(s)
    local chan = InRaid() and "RAID" or (InGroup() and "PARTY") or nil
    local parts = {}
    for _, x in ipairs(t) do if x.pts > 0 then parts[#parts + 1] = x.name .. " -" .. x.pts end end
    if #parts == 0 then
        if chan then QueueChat("[Descuentos] Nadie tiene descuentos en esta sesión.", chan) else Print("Nadie tiene descuentos.") end
        return
    end
    local line = "[Descuentos " .. (s.title or "") .. "] "
    for _, p in ipairs(parts) do
        if #line + #p + 2 > 250 then
            if chan then QueueChat(line, chan) else Print(line) end
            line = "[Descuentos] "
        end
        line = line .. p .. "  "
    end
    if chan then QueueChat(line, chan) else Print(line) end
end
function FX:WhisperList(name, s)
    s = s or self:Current()
    local n = 0
    for _, e in ipairs(s.list) do
        if e.player == name and e.state == "ok" then
            n = n + 1
            local r = FX.RULE[e.rule]
            QueueChat(format("Raid Roll Remix: %s (-%d)%s", r and r.name or e.rule, e.pts, e.note and e.note ~= "" and (" - " .. e.note) or ""), "WHISPER", name)
        end
    end
    QueueChat(format("Raid Roll Remix: descuento total -%d (%d fallos).", self:Penalty(name, s), n), "WHISPER", name)
end

-------------------------------------------------------------------------------
-- Sincronización
-------------------------------------------------------------------------------
local sendQueue = {}
local lastHB, lastHBFrom, lastQ, lastMyHB = 0, nil, 0, 0
function FX:Broadcast(msg)
    if not self:Cfg().sync or not InGroup() then return end
    sendQueue[#sendQueue + 1] = msg
end
-- se fía del que manda (maestro despojador o líder) y del líder de banda
function FX.Trusted(name)
    if not name then return false end
    if name == FX:Authority() then return true end
    local r = roster[name]
    return r and r.rank == 2 and true or false
end
function FX:SyncActive()
    if self:IsAuthority() then return false end
    return lastHBFrom and lastHBFrom ~= Me() and FX.Trusted(lastHBFrom) and GetTime() - lastHB < 150 and self:Cfg().sync and true or false
end
function FX:SyncSource() if self:SyncActive() then return lastHBFrom end end
-- quien envía y anuncia los fallos automáticos: el que manda, o el líder si el que manda no tiene el addon
function FX:IsRecorder()
    if not InGroup() then return true end
    if self:IsAuthority() then return true end
    return not self:SyncActive() and InRaid() and IsRaidLeader() and true or false
end
function FX:CanDetect()
    if not InGroup() then return true end
    if self:SyncActive() then return false end
    return true
end
function FX:FullDump()
    local s = self:Current()
    sendQueue[#sendQueue + 1] = format("N^%s^%d^%s", s.id, s.start, Clean(s.title))
    for _, e in ipairs(s.list) do
        sendQueue[#sendQueue + 1] = EntryMsg(s.id, e)
        if e.cumple then sendQueue[#sendQueue + 1] = format("C^%s^%s^%s^%s", s.id, e.id, e.cumple, Clean(e.cnota):sub(1, 90)) end
    end
end

local function Split(msg)
    local t = {}
    for f in (msg .. "^"):gmatch("([^%^]*)%^") do t[#t + 1] = f end
    return t
end
local function OnAddon(msg, sender)
    if sender == Me() then return end
    local f = Split(msg)
    local cmd = f[1]
    if cmd == "H" then
        if not FX.Trusted(sender) or FX:IsAuthority() then return end
        lastHB, lastHBFrom = GetTime(), sender
        local sid = f[2]
        local d = FX:DB()
        if d.cur ~= sid then
            if FX:FindSession(sid) and tonumber(f[3]) == #FX:FindSession(sid).list then d.cur = sid; FX:Changed()
            elseif GetTime() - lastQ > 20 then lastQ = GetTime(); FX:Broadcast("Q") end
        end
    elseif cmd == "Q" then
        if FX:IsRecorder() then FX:FullDump() end
    elseif cmd == "N" then
        if not FX.Trusted(sender) then return end
        local s = FX:FindSession(f[2])
        if s then FX:DB().cur = s.id else FX:NewSession(true, f[2], tonumber(f[3]), f[4], sender) end
        FX:Changed()
    elseif cmd == "A" then
        if not FX:CanEdit(sender) then return end
        local s = FX:FindSession(f[2])
        if not s then
            if not FX.Trusted(sender) then return end
            s = FX:NewSession(true, f[2], time(), "Sesión de " .. sender, sender)
        end
        local e = FX:FindEntry(s, f[3])
        if not e then
            e = { id = f[3] }
            table.insert(s.list, e)
        end
        e.player, e.class, e.rule, e.pts, e.enc = f[4], (f[5] ~= "" and f[5] or nil), f[6], tonumber(f[7]) or 0, f[8]
        e.t, e.state, e.src, e.note, e.by = tonumber(f[9]) or time(), f[10], f[11], (f[12] ~= "" and f[12] or nil), sender
        FX:Changed()
    elseif cmd == "C" then
        if not FX:CanEdit(sender) then return end
        local s = FX:FindSession(f[2])
        local e = s and FX:FindEntry(s, f[3])
        if e then e.cumple, e.cnota = f[4] == "si" and "si" or "no", f[5] ~= "" and f[5] or nil; FX:Changed() end
    elseif cmd == "S" then
        if not FX:CanEdit(sender) then return end
        local s = FX:FindSession(f[2])
        local e = s and FX:FindEntry(s, f[3])
        if not e then return end
        if f[4] == "x" then
            for i, x in ipairs(s.list) do if x == e then table.remove(s.list, i) break end end
        else
            e.state = f[4]
        end
        FX:Changed()
    end
end


-------------------------------------------------------------------------------
-- Encuentro en curso
-------------------------------------------------------------------------------
local enc            -- { key, start, heroic, counters, deaths, bossDead, pull }
local lastDamage = {} -- [guid] = { name, id, srcGUID, srcName, srcNpc, t, env }
local hitState, countDedupe = {}, {}
local mc, pact, chilled, beacon, backlash, combust, lastMD, lastDispel = {}, {}, {}, {}, {}, {}, {}, {}
local multi, carriers, addHits, addBlame, addWin = {}, {}, {}, {}, {}
local spikes, impaled, spores, realm, dream, flagged = {}, {}, {}, {}, {}, {}
local stopCall, defile
local transitions, lastTransition = 0, 0
local outOfCombat = 0
local dbm = { fin = 0 }
local afk, avisos = {}, {}

local function NpcId(guid)
    if not guid then return end
    local tp = tonumber(guid:sub(5, 5), 16)
    tp = tp and tp % 8
    if tp == 3 or tp == 5 then return tonumber(guid:sub(9, 12), 16) end
end
FX.NpcId = NpcId

-- Dueño de una acción: el jugador, o el dueño de la mascota
local function Owner(guid, name, flags)
    if not flags or band(flags, CONTROL_PLAYER) == 0 then return nil end
    if band(flags, PLAYER_FLAG) > 0 then return roster[name] and name end
    if band(flags, PET_FLAG) > 0 then return FX.petOwner[guid] end
end

local function AnyInCombat()
    if UnitAffectingCombat("player") then return true end
    if InRaid() then
        for i = 1, GetNumRaidMembers() do if UnitAffectingCombat("raid" .. i) then return true end end
    else
        for i = 1, GetNumPartyMembers() do if UnitAffectingCombat("party" .. i) then return true end end
    end
    return false
end
local function DeadCount()
    local n = 0
    for _, r in pairs(roster) do if r.unit and UnitIsDeadOrGhost(r.unit) then n = n + 1 end end
    return n
end
local function Usable(u) return u and UnitExists(u) and UnitIsConnected(u) and UnitIsVisible(u) and not UnitIsDeadOrGhost(u) end
local function EncName(key) return FX.ENC[key] and FX.ENC[key].name or key or "" end

local function HasAura(u, set)
    for i = 1, 40 do
        local n, _, _, _, _, _, _, _, _, _, id = UnitAura(u, i, "HELPFUL")
        if not n then return false end
        if set[id] or set[n] then return true end
    end
end

-- Una sola vez por jugador, regla e intento
local function Once(name, key)
    local k = key .. "\001" .. name
    if flagged[k] then return false end
    flagged[k] = true
    return true
end

-------------------------------------------------------------------------------
-- Al empezar: frasco, comida, bufos y estar listo
-------------------------------------------------------------------------------
local function ReadyCheck()
    if not enc then return end
    local s = FX:Current()
    s.flask = s.flask or {}
    s.food = s.food or {}
    local zone = EncName(enc.key)
    local total, missing, providers = 0, {}, {}
    for name, r in pairs(roster) do
        local u = r.unit
        if r.class and BUFFS[r.class] then providers[r.class] = providers[r.class] or {}; table.insert(providers[r.class], name) end
        if not Usable(u) then
            if FX:RuleOn("notready") and u and UnitExists(u) then
                local why = (not UnitIsConnected(u) and "desconectado") or (UnitIsDeadOrGhost(u) and "muerto") or "lejos"
                FX:AutoAdd(name, "notready", why .. " al empezar " .. zone)
            end
        else
            total = total + 1
            local flask, battle, guard, food = false, false, false, false
            for i = 1, 40 do
                local n, _, _, _, _, _, _, _, _, _, id = UnitAura(u, i, "HELPFUL")
                if not n then break end
                if FLASKS[id] then flask = true end
                if ELIX_BATTLE[id] or ELIX_BATTLE[n] then battle = true end
                if ELIX_GUARD[id] or ELIX_GUARD[n] then guard = true end
                if FOOD[id] or FOOD[n] then food = true end
            end
            if FX:RuleOn("gen_flask") and not flask and not (battle and guard) and (not s.flask[name] or time() - s.flask[name] >= 3600) then
                s.flask[name] = time()
                FX:AutoAdd(name, "gen_flask", "sin frasco al empezar " .. zone)
            end
            if FX:RuleOn("gen_food") and not food and (not s.food[name] or time() - s.food[name] >= 3600) then
                s.food[name] = time()
                FX:AutoAdd(name, "gen_food", "sin comida al empezar " .. zone)
            end
            for class, set in pairs(BUFFS) do
                if not HasAura(u, set) then missing[class] = (missing[class] or 0) + 1 end
            end
        end
    end
    if FX:RuleOn("nobuff") and total >= 5 then
        local pct = FX:Param(FX.RULE.nobuff, "pct") or 30
        for class, n in pairs(missing) do
            if providers[class] and n * 100 / total > pct then
                -- (2.0) si el bufo está asignado en la página Banda, responde solo el asignado
                for _, name in ipairs(ns.Bufos and ns.Bufos:Responsables(class) or providers[class]) do
                    FX:AutoAdd(name, "nobuff", format("%s falta a %d de %d en %s", BUFF_TEXT[class], n, total, zone))
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Ventanas «no pegar a los adds»
-------------------------------------------------------------------------------
local function OpenAdds(key)
    local r = FX.RULE[key]
    if not r or not FX:RuleOn(key) or addWin[key] then return end
    local secs = FX:Param(r, "secs")
    addWin[key] = { start = GetTime(), ends = (r.cast and secs) and (GetTime() + secs) or nil, set = FX:NpcSet(r), dmgAdds = {}, dmgAll = {} }
end
local function CloseAdds(key)
    local w = addWin[key]
    if not w then return end
    addWin[key] = nil
    local r = FX.RULE[key]
    local minD = FX:Param(r, "minDamage") or 0
    for name, d in pairs(w.dmgAll) do
        if d >= minD and not w.dmgAdds[name] and not FX:IsTank(name) then
            FX:AutoAdd(name, key, format("%d de daño, nada a los adds", d))
        end
    end
end

-------------------------------------------------------------------------------
-- Pulls (quién empieza el combate y cómo)
-------------------------------------------------------------------------------
local function DBMRest()
    local r = dbm.fin - GetTime()
    if r > 0 then return r end
end
FX.DBMRest = DBMRest

local function PullText(p)
    local how
    if p.como == "proximidad" then how = "por proximidad"
    elseif p.como == "grito" then how = "por evento del jefe"
    elseif p.como == "golpe" then how = "con un golpe"
    else how = "con " .. ((p.sid and GetSpellLink(p.sid)) or p.sname or "una habilidad") end
    local txt = format("%s inició %s %s%s", p.quien or "?", p.jefe or "?", how, p.mascota and (" (mascota " .. p.mascota .. ")") or "")
    if p.dbm then txt = txt .. format(" · %.1f s antes del pull de DBM", p.dbm) end
    return txt
end
FX.PullText = PullText

function FX:Pulls() return self:DB().pulls end

local function ChatOut(msg, chan)
    if chan == "SELF" then Print(msg) return end
    if (chan == "RAID" or chan == "RAID_WARNING") and not InRaid() then chan = InGroup() and "PARTY" or "SELF" end
    if chan == "RAID_WARNING" and not (IsRaidLeader() or IsRaidOfficer()) then chan = "RAID" end
    if chan == "SELF" then Print(msg) return end
    SendChatMessage(msg, chan)
end

-- Informe de un pull guardado (por el canal de informes)
function FX:ReportPull(p, i)
    if not p then Print("no hay pulls guardados.") return end
    ChatOut(format("%02d. %s · %s · %s", i or 1, date("%d/%m %H:%M", p.t), p.zona or "", PullText(p)), self:Cfg().pullReportChan)
end

local function RecordPull(key, quien, como, sid, sname, mascota, prueba)
    local e = FX.ENC[key]
    local p = { t = time(), zona = e and e.raid or "", jefe = EncName(key), boss = key, quien = quien, clase = FX:ClassOf(quien),
                como = como, sid = sid, sname = sname, mascota = mascota, dbm = DBMRest(), tanque = quien and FX:IsTank(quien) or false }
    local list = FX:DB().pulls
    table.insert(list, 1, p)
    while #list > 100 do table.remove(list) end
    dbm.fin = 0
    if enc then enc.pull = p end
    local c = FX:Cfg()
    if c.pullAnnounce and FX:IsRecorder() then ChatOut("[Pull] " .. PullText(p), c.pullChan) end
    -- fallos
    if como ~= "grito" and quien and not prueba and not (e and e.noPull) then
        local early = FX:Param(FX.RULE.gen_pull_early, "secs") or 1
        if p.dbm and p.dbm > early then FX:AutoAdd(quien, "gen_pull_early", format("%.1f s antes del pull de %s", p.dbm, p.jefe)) end
        if not p.tanque and not (lastMD[quien] and GetTime() - lastMD[quien] < 30) then
            if como == "proximidad" then FX:AutoAdd(quien, "gen_pull_body", "se acercó a " .. p.jefe)
            else FX:AutoAdd(quien, "gen_pull", (sname and (sname .. " a ") or "golpe a ") .. p.jefe) end
        end
    end
    FX:Changed()
    return p
end

-------------------------------------------------------------------------------
-- Empezar y acabar
-------------------------------------------------------------------------------
local function StartEncounter(key)
    enc = { key = key, start = GetTime(), t = time(), heroic = IsHeroic(), counters = {}, deaths = {}, bossDead = false }
    for _, t in ipairs({ hitState, countDedupe, mc, pact, chilled, beacon, backlash, combust, multi, carriers, addHits, addBlame,
        addWin, spikes, impaled, spores, realm, dream, flagged }) do wipe(t) end
    stopCall, defile = nil, nil
    transitions, lastTransition = 0, 0
    outOfCombat = 0
    FX.enc = enc
    if key == "lady" then OpenAdds("lady_adds") end
    After(2, ReadyCheck)
    FX:Changed()
end

local function EvalSpike(guid, now)
    local sp = spikes[guid]
    spikes[guid] = nil
    if not sp or not FX:RuleOn("marrow_spike") then return end
    if now - sp.first < (FX:Param(FX.RULE.marrow_spike, "minLife") or 4) then return end
    for name, r in pairs(roster) do
        if r.class == "HUNTER" and not sp.dmg[name] and not impaled[name] and r.unit and Usable(r.unit) then
            FX:AutoAdd(name, "marrow_spike", format("la púa vivió %.0f s", now - sp.first))
        end
    end
end

local function EndEncounter()
    if not enc then return end
    for k in pairs(addWin) do CloseAdds(k) end
    local now = GetTime()
    for g in pairs(spikes) do EvalSpike(g, now) end
    local e = enc
    enc = nil
    FX.enc = nil
    local size = RaidSize()
    local wiped = not e.bossDead and DeadCount() >= size * 0.5
    local allow = wiped and max(1, floor(size * (FX:Cfg().wipePct or 20) / 100)) or 999
    local counted = 0
    for _, d in ipairs(e.deaths) do
        counted = counted + 1
        if counted <= allow and not d.covered and not d.excluded then
            FX:AutoAdd(d.name, "gen_death", (wiped and "wipe en " or "en ") .. EncName(e.key))
        end
    end
    FX.lastEncounter = { key = e.key, wiped = wiped, t = time() }
    -- se apunta quién estaba y qué reglas se miraban: lo demás (quién cumple y quién no) sale de los fallos
    if now - e.start >= 15 and FX:Vale25H() then
        local ev = { t = e.t, fin = time(), key = e.key, wipe = wiped or nil, muerto = e.bossDead or nil, heroico = e.heroic or nil, gente = {}, reglas = {} }
        for name, r in pairs(roster) do if r.online then ev.gente[name] = r.class or "" end end
        for _, r in ipairs(FX.RULES) do
            if (r.enc == e.key or (r.enc == "gen" and r.key ~= "gen_need" and r.key ~= "gen_dice")) and FX:RuleOn(r.key) then ev.reglas[#ev.reglas + 1] = r.key end
        end
        local s = FX:Current()
        s.eval = s.eval or {}
        table.insert(s.eval, 1, ev)
        while #s.eval > 40 do table.remove(s.eval) end
    end
    FX:Changed()
end

local function Counter(name, key)
    enc.counters[key] = enc.counters[key] or {}
    enc.counters[key][name] = (enc.counters[key][name] or 0) + 1
    return enc.counters[key][name]
end

local cacheRules = {}
local function Rules(kind)
    local k = (enc and enc.key or "") .. kind
    if not cacheRules[k] then
        local out = {}
        for _, r in ipairs(FX.RULES) do
            if r.auto == kind and (r.enc == (enc and enc.key) or r.enc == "gen" or r.enc == "extra") then out[#out + 1] = r end
        end
        cacheRules[k] = out
    end
    return cacheRules[k]
end

local function Matches(r, id, name, srcNpc)
    if r.srcNpc then return srcNpc == r.srcNpc end
    local set = FX:SpellSet(r)
    return set[id] or (name and set[name])
end

-------------------------------------------------------------------------------
-- Golpes recibidos
-------------------------------------------------------------------------------
local function OnHit(dName, id, spell, srcGUID, now)
    local srcNpc = NpcId(srcGUID)
    for _, r in ipairs(Rules("hit")) do
        if Matches(r, id, spell, srcNpc) then
            local k = r.key .. dName
            local st = hitState[k]
            if not st or now - st.first > (FX:Param(r, "window") or 6) then st = { first = now, n = 0 }; hitState[k] = st end
            st.n = st.n + 1
            local need = FX:Param(r, "minHits") or 1
            if st.n >= need and not st.fired then
                st.fired = true
                FX:AutoAdd(dName, r.key, need > 1 and (st.n .. " golpes") or nil)
            end
        end
    end
    for _, r in ipairs(Rules("count")) do
        if Matches(r, id, spell, srcNpc) then
            local dk = r.key .. dName .. (r.dedupe == "src" and (srcGUID or "") or "")
            local last = countDedupe[dk]
            local window = (r.dedupe == "src") and 9999 or (r.dedupe or 1.5)
            if not last or now - last > window then
                countDedupe[dk] = now
                local n = Counter(dName, r.key)
                local every = (FX:IsTank(dName) and FX:Param(r, "everyTank")) or (enc.heroic and FX:Param(r, "everyH")) or FX:Param(r, "everyN") or 1
                if n % every == 0 then FX:AutoAdd(dName, r.key, n .. " golpes en este intento") end
            end
        end
    end
    -- un hechizo que alcanza a varios a la vez
    for _, r in ipairs(Rules("multi")) do
        if Matches(r, id, spell, srcNpc) then
            local g = multi[r.key]
            if not g or now - g.t > (FX:Param(r, "window") or 1.5) then g = { t = now, v = {}, list = {} }; multi[r.key] = g end
            if not g.v[dName] then
                g.v[dName] = true
                g.list[#g.list + 1] = dName
                local blame = FX:Param(r, "blame") or "todos"
                local need = FX:Param(r, "victims") or 2
                if #g.list >= need then
                    local note = format("alcanzó a %d jugadores", #g.list)
                    if blame == "todos" then
                        if not g.fired then for _, n in ipairs(g.list) do FX:AutoAdd(n, r.key, note) end
                        else FX:AutoAdd(dName, r.key, note) end
                    elseif not g.fired then
                        if blame == "portador" then
                            local best, bt
                            for n, t in pairs(carriers[r.key] or {}) do if (not bt or t > bt) and now - t < 30 then best, bt = n, t end end
                            if best then FX:AutoAdd(best, r.key, note) end
                        elseif blame == "tanques" then
                            for n in pairs(roster) do if FX:IsTank(n) then FX:AutoAdd(n, r.key, note) end end
                        elseif blame == "noTanques" then
                            local tank
                            for _, n in ipairs(g.list) do if FX:IsTank(n) then tank = n end end
                            if tank then for _, n in ipairs(g.list) do if not FX:IsTank(n) then FX:AutoAdd(n, r.key, "también alcanzó a " .. tank) end end end
                        end
                    end
                    g.fired = true
                end
            end
        end
    end
    -- Putricidio fase 3: lanzadores alcanzados por moco maleable
    if enc.key == "putri" and transitions >= 2 and CASTERS[FX:ClassOf(dName) or ""] and FX:RuleOn("putri_p3")
        and Matches(FX.RULE.putri_p3, id, spell) and Once(dName, "putri_p3") then
        FX:AutoAdd(dName, "putri_p3")
    end
    -- Profanar mal dejado
    if defile and now - defile.t < 15 and Matches(FX.RULE.lk_defile_bad, id, spell) and not defile.v[dName] then
        defile.v[dName] = true
        defile.n = defile.n + 1
        if defile.n >= (FX:Param(FX.RULE.lk_defile_bad, "victims") or 4) and not defile.fired then
            defile.fired = true
            FX:AutoAdd(defile.target, "lk_defile_bad", format("su Profanar alcanzó a %d", defile.n))
        end
    end
end

local function DamageEvent(sGUID, sName, sFlags, dGUID, dName, dFlags, id, spell, amount, now, swing, periodic)
    -- daño de la banda a PNJ: adds, púas, orden de parar
    local who = Owner(sGUID, sName, sFlags)
    if who and amount and amount > 0 then
        local npc = NpcId(dGUID)
        for _, w in pairs(addWin) do
            w.dmgAll[who] = (w.dmgAll[who] or 0) + amount
            if npc and w.set[npc] then w.dmgAdds[who] = (w.dmgAdds[who] or 0) + amount end
        end
        local sp = spikes[dGUID]
        if sp then sp.dmg[who] = true end
        if stopCall and not periodic and now >= stopCall.start and now <= stopCall.ends and npc and NPC_ENC[npc] == enc.key
            and Once(who, stopCall.rule .. stopCall.start) then
            FX:AutoAdd(who, stopCall.rule, "siguió pegando tras la orden de parar")
        end
    end
    -- adds que pegan a quien no es tanque
    if swing and IsMember(dName, dFlags) then
        local npc = NpcId(sGUID)
        if npc then
            for _, r in ipairs(Rules("adds")) do
                if FX:NpcSet(r)[npc] and not FX:IsTank(dName) then
                    local k = r.key .. sGUID
                    addHits[k] = (addHits[k] or 0) + 1
                    if addHits[k] >= (FX:Param(r, "minHits") or 3) and (not addBlame[r.key] or now - addBlame[r.key] > 20) then
                        addBlame[r.key] = now
                        for n in pairs(roster) do if FX:IsTank(n) then FX:AutoAdd(n, r.key, "un add pegó a " .. dName) end end
                    end
                end
            end
        end
    end
    -- último daño recibido por cada jugador de la banda
    if IsMember(dName, dFlags) then
        lastDamage[dGUID] = { name = spell, id = id, srcGUID = sGUID, srcName = sName, srcNpc = NpcId(sGUID), t = now }
        if not periodic or id then OnHit(dName, id, spell, sGUID, now) end
    end
    -- Lady: daño al controlado y controlado armado
    local m = mc[dName]
    if m and sName ~= dName and IsMember(sName, sFlags) and amount and amount > 0 then
        m.dmg[sName] = (m.dmg[sName] or 0) + amount
        if m.dmg[sName] > (FX:Cfg().mcDamage or 13000) and not m.flagged[sName] then
            m.flagged[sName] = true
            FX:AutoAdd(sName, "lady_mc", format("%d de daño a %s controlado", m.dmg[sName], dName))
        end
    end
    if swing and mc[sName] and not mc[sName].armed and amount and amount >= (FX:Cfg().disarmSwing or 4000) and IsMember(dName, dFlags) then
        mc[sName].armed = true
        FX:AutoAdd(sName, "lady_disarm", format("golpe de %d estando controlado", amount))
    end
    -- Sindragosa: contragolpe
    if spell and SET.backlash[spell] and IsMember(sName) and sName ~= dName and IsMember(dName, dFlags) then
        local b = backlash[sName]
        if not b or now - b.t > 2 then b = { t = now, v = {}, n = 0 }; backlash[sName] = b end
        if not b.v[dName] then b.v[dName] = true; b.n = b.n + 1 end
        if b.n >= (FX:Cfg().backlashVictims or 4) and not b.fired then
            b.fired = true
            FX:AutoAdd(sName, "sin_backlash", format("golpeó a %d jugadores", b.n))
        end
    end
    -- Halion: explosión de combustión / consumo
    if spell and SET.combustExpl[spell] and not periodic and IsMember(dName, dFlags) then
        local best
        for carrier, cb in pairs(combust) do
            if carrier ~= dName and now - cb.t < 1.5 and (not best or cb.t > combust[best].t) then best = carrier end
        end
        if best then
            local cb = combust[best]
            if not cb.v[dName] then cb.v[dName] = true; cb.n = cb.n + 1 end
            if cb.n >= 3 and not cb.fired then
                cb.fired = true
                FX:AutoAdd(best, "hal_combustion", format("la explosión golpeó a %d jugadores", cb.n))
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Sindragosa: posiciones en el mapa (para tumbas)
-------------------------------------------------------------------------------
local function Pos(name)
    local r = roster[name]
    if not r or not r.unit then return end
    local x, y = GetPlayerMapPosition(r.unit)
    if not x or (x == 0 and y == 0) then return end
    return x, y
end
local function Dist(a, b)
    local ax, ay = Pos(a)
    local bx, by = Pos(b)
    if not ax or not bx then return end
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) * 100
end
local function MapReady()
    if WorldMapFrame and WorldMapFrame:IsShown() then return false end
    SetMapToCurrentZone()
    return true
end

local function CheckBeacons()
    if not enc or not FX:RuleOn("sin_tombpos") or not MapReady() then return end
    local now, list = GetTime(), {}
    for n, t in pairs(beacon) do if now - t < 7 then list[#list + 1] = n end end
    local lim = FX:Param(FX.RULE.sin_tombpos, "dist") or 4
    for i = 1, #list do
        for j = i + 1, #list do
            local d = Dist(list[i], list[j])
            if d and d < lim then
                for _, n in ipairs({ list[i], list[j] }) do
                    if Once(n, "sin_tombpos" .. floor(now / 10)) then FX:AutoAdd(n, "sin_tombpos", format("baliza a %.1f%% de %s", d, n == list[i] and list[j] or list[i])) end
                end
            end
        end
    end
end

local function ScanPlague(except)
    for name, r in pairs(roster) do
        if name ~= except and r.unit and UnitExists(r.unit) then
            for i = 1, 40 do
                local n = UnitDebuff(r.unit, i)
                if not n then break end
                if SET.plague[n] then return name end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Muertes
-------------------------------------------------------------------------------
local function OnDeath(dGUID, dName, now)
    if not enc then return end
    local ld = lastDamage[dGUID]
    if ld and now - ld.t > 5 then ld = nil end
    local d = { name = dName, t = now, covered = false, excluded = false }
    if enc.bossDead then d.excluded = true end
    if ld and ld.name and SET.fury[ld.name] then d.excluded = true end
    if mc[dName] then
        d.excluded = true
        local killer = ld and ld.srcName
        if killer and killer ~= dName and IsMember(killer) and not mc[dName].flagged[killer] then
            mc[dName].flagged[killer] = true
            FX:AutoAdd(killer, "lady_mc", "mató a " .. dName .. " controlado")
        end
    end
    if not d.excluded then
        for _, r in ipairs(Rules("death")) do
            if ld and Matches(r, ld.id, ld.name, ld.srcNpc) then
                d.covered = true
                FX:AutoAdd(dName, r.key)
                break
            end
        end
        if not d.covered and enc.key == "sindra" and (chilled[dName] or 0) >= (FX:Cfg().chilledStacks or 6) and FX:RuleOn("sin_chilled") then
            d.covered = true
            FX:AutoAdd(dName, "sin_chilled", chilled[dName] .. " acumulaciones")
        end
        if not d.covered and enc.key == "princes" and ld and ld.srcNpc == 37972 and not FX:IsTank(dName) and FX:RuleOn("pr_keleseth") then
            d.covered = true
            FX:AutoAdd(dName, "pr_keleseth")
        end
        if not d.covered and enc.key == "gunship" and FX:RuleOn("gun_side") then
            d.covered = true
            FX:AutoAdd(dName, "gun_side")
        end
        if not d.covered and enc.key == "lk" and (not ld or ld.env == "FALLING") then
            local class = FX:ClassOf(dName)
            local key = (class == "WARRIOR" or class == "MAGE" or class == "WARLOCK") and "lk_valkyr" or "lk_valkpos"
            if FX:RuleOn(key) then
                d.covered = true
                FX:AutoAdd(dName, key, ld and "muerte por caída" or "muerte sin daño previo (caída)")
            end
        end
    end
    enc.deaths[#enc.deaths + 1] = d
    FX:Changed()
end

-------------------------------------------------------------------------------
-- Registro de combate
-------------------------------------------------------------------------------
local DAMAGE = { SPELL_DAMAGE = 1, SPELL_PERIODIC_DAMAGE = 2, RANGE_DAMAGE = 1, SWING_DAMAGE = 3, ENVIRONMENTAL_DAMAGE = 4,
                 DAMAGE_SHIELD = 1, SPELL_BUILDING_DAMAGE = 1 }

local function TryPull(ev, sGUID, sName, sFlags, dGUID, dName, dFlags, a1, a2, a4)
    if not PULL_EVENTS[ev] then return end
    local sKey, dKey = NPC_ENC[NpcId(sGUID) or 0], NPC_ENC[NpcId(dGUID) or 0]
    local spellEv = not ev:find("^SWING")
    if not (sKey or dKey) then return end
    if spellEv and a1 and (PULL_IGNORE[a1] or (a2 and PULL_IGNORE[a2])) then return "ignorar" end
    if ev == "SPELL_AURA_APPLIED" and a4 ~= "DEBUFF" then return "ignorar" end
    if dKey then
        local who = Owner(sGUID, sName, sFlags)
        if who then
            local pet = band(sFlags, PET_FLAG) > 0 and sName or nil
            StartEncounter(dKey)
            RecordPull(dKey, who, spellEv and "habilidad" or "golpe", spellEv and a1 or nil, spellEv and a2 or nil, pet)
            return true
        end
    elseif sKey then
        local who = Owner(dGUID, dName, dFlags)
        if who then
            StartEncounter(sKey)
            RecordPull(sKey, who, "proximidad", spellEv and a1 or nil, spellEv and a2 or nil, band(dFlags, PET_FLAG) > 0 and dName or nil)
            return true
        end
    end
end

local function OnCLEU(_, ev, sGUID, sName, sFlags, dGUID, dName, dFlags, a1, a2, a3, a4, a5)
    local now = GetTime()
    if ev == "SPELL_CAST_SUCCESS" and MD_SPELLS[a1] and sName then lastMD[sName] = now end

    -- inicio del encuentro: un jefe y alguien de la banda implicados
    if not enc then
        local res = TryPull(ev, sGUID, sName, sFlags, dGUID, dName, dFlags, a1, a2, a4)
        if res == "ignorar" then return end
        if not res then
            local sKey, dKey = NPC_ENC[NpcId(sGUID) or 0], NPC_ENC[NpcId(dGUID) or 0]
            local key = (dKey and IsMember(sName, sFlags) and dKey) or (sKey and IsMember(dName, dFlags) and sKey)
            if not key or ev == "UNIT_DIED" then return end
            StartEncounter(key)
        end
    end
    if not enc then return end

    -- púas de Tuétano y clon de Baltharus: se ven aparecer
    if enc.key == "marrow" then
        for _, g in ipairs({ sGUID, dGUID }) do
            local id = NpcId(g)
            if id and FX:NpcSet(FX.RULE.marrow_spike)[id] and not spikes[g] then spikes[g] = { first = now, dmg = {} } end
        end
    elseif enc.key == "baltharus" and not addWin.sr_split then
        for _, g in ipairs({ sGUID, dGUID }) do
            local id = NpcId(g)
            if id and FX:NpcSet(FX.RULE.sr_split)[id] then OpenAdds("sr_split") end
        end
    end
    -- cambios de fase de Putricidio
    if (ev == "SPELL_CAST_START" or ev == "SPELL_CAST_SUCCESS") and enc.key == "putri" and FX:CastSet(FX.RULE.putri_vars)[a1] then
        if now - lastTransition > 15 then
            lastTransition = now
            transitions = transitions + 1
            OpenAdds("putri_vars")
        end
    end
    if (ev == "SPELL_CAST_SUCCESS" or ev == "SPELL_CAST_START") and enc.key == "lk" and FX:CastSet(FX.RULE.lk_defile_bad)[a1] and IsMember(dName) then
        defile = { target = dName, t = now, v = {}, n = 0 }
    end

    local dmg = DAMAGE[ev]
    if dmg then
        if dmg == 3 then
            DamageEvent(sGUID, sName, sFlags, dGUID, dName, dFlags, nil, nil, a1, now, true)
        elseif dmg == 4 then
            if IsMember(dName, dFlags) then lastDamage[dGUID] = { name = a1, env = a1, t = now } end
        else
            DamageEvent(sGUID, sName, sFlags, dGUID, dName, dFlags, a1, a2, a4, now, false, dmg == 2)
        end
        return
    end
    if ev == "SPELL_MISSED" or ev == "SPELL_PERIODIC_MISSED" or ev == "RANGE_MISSED" then
        if a4 == "ABSORB" and IsMember(dName, dFlags) then OnHit(dName, a1, a2, sGUID, now) end
        return
    end
    if ev == "SPELL_AURA_APPLIED" or ev == "SPELL_AURA_APPLIED_DOSE" or ev == "SPELL_AURA_REFRESH" then
        if not IsMember(dName, dFlags) then return end
        local id = a1
        if ev == "SPELL_AURA_APPLIED" then
            for _, r in ipairs(Rules("aura")) do if Matches(r, id, a2) then FX:AutoAdd(dName, r.key) end end
            for _, r in ipairs(Rules("multi")) do
                if r.carrier and FX:CarrierSet(r)[id] then carriers[r.key] = carriers[r.key] or {}; carriers[r.key][dName] = now end
            end
            if id == 69065 then impaled[dName] = true end
            if SET.dream[id] then dream[dName] = { vigor = false } end
            if SET.twilight[id] then
                realm[dName] = (realm[dName] or 0) + 1
                if realm[dName] > (FX:Param(FX.RULE.hal_realm, "minHits") or 3) and Once(dName, "hal_realm") then
                    FX:AutoAdd(dName, "hal_realm", realm[dName] .. " cambios de reino")
                end
            end
        end
        if (SET.vigor[id] or SET.vigor[a2 or ""]) and dream[dName] then dream[dName].vigor = true end
        if SET.inoculated[id] then
            for _, sp in pairs(spores) do if now - sp.t < 1.5 then sp.n = sp.n + 1 end end
        end
        if id == MC_AURA then mc[dName] = mc[dName] or { dmg = {}, flagged = {} }
        elseif id == PACT_AURA and ev == "SPELL_AURA_APPLIED" then pact[dName] = now
        elseif id == CHILLED then chilled[dName] = (ev == "SPELL_AURA_APPLIED_DOSE" and a5) or (ev == "SPELL_AURA_APPLIED" and 1) or chilled[dName]
        elseif id == BEACON then
            local first = true
            for _, t in pairs(beacon) do if now - t < 1.5 then first = false end end
            beacon[dName] = now
            if first then After(5.5, CheckBeacons) end
        elseif id == TOMB and ev == "SPELL_AURA_APPLIED" then
            if not beacon[dName] or now - beacon[dName] > 12 then
                FX:AutoAdd(dName, "sin_tombextra")
                if FX:RuleOn("sin_freeze") and MapReady() then
                    local best, bd
                    for n, t in pairs(beacon) do
                        if n ~= dName and now - t < 12 then
                            local dd = Dist(n, dName)
                            if dd and (not bd or dd < bd) then best, bd = n, dd end
                        end
                    end
                    if best then FX:AutoAdd(best, "sin_freeze", "su tumba atrapó a " .. dName) end
                end
            end
        end
        return
    end
    if ev == "SPELL_AURA_REMOVED" then
        local id = a1
        if SET.manaBarrier[id] and enc.key == "lady" then CloseAdds("lady_adds") return end
        if not IsMember(dName, dFlags) then return end
        for _, r in ipairs(Rules("multi")) do
            if r.carrier and carriers[r.key] and carriers[r.key][dName] and FX:CarrierSet(r)[id] then
                local who = dName
                After(3, function() if carriers[r.key] then carriers[r.key][who] = nil end end)
            end
        end
        if id == 69065 then impaled[dName] = nil end
        if SET.dream[id] and dream[dName] then
            if not dream[dName].vigor and FX:RuleOn("vali_orbs") then FX:AutoAdd(dName, "vali_orbs", "salió del sueño sin Vigor esmeralda") end
            dream[dName] = nil
        end
        if SET.twilight[id] then
            realm[dName] = (realm[dName] or 0) + 1
            if realm[dName] > (FX:Param(FX.RULE.hal_realm, "minHits") or 3) and Once(dName, "hal_realm") then
                FX:AutoAdd(dName, "hal_realm", realm[dName] .. " cambios de reino")
            end
        end
        if id == GAS_SPORE and FX:RuleOn("fester_spore") then
            local who = dName
            local sp = { t = now, n = 0 }
            spores[who] = sp
            After(1.6, function()
                if spores[who] ~= sp then return end
                spores[who] = nil
                local same = 1
                for _, o in pairs(spores) do if math.abs(o.t - sp.t) < 0.6 then same = same + 1 end end
                local got = sp.n / same
                if got < (FX:Param(FX.RULE.fester_spore, "victims") or 3) then
                    FX:AutoAdd(who, "fester_spore", format("su espora solo inoculó a %.0f", got))
                end
            end)
        end
        if id == MC_AURA then
            local who = dName
            After(1, function() mc[who] = nil end)
        elseif id == PACT_AURA and pact[dName] then
            local dt, who = now - pact[dName], dName
            pact[dName] = nil
            if dt > (FX:Cfg().pactSeconds or 5) + 0.5 then
                After(0.4, function()
                    local r = roster[who]
                    if r and r.unit and not UnitIsDeadOrGhost(r.unit) then FX:AutoAdd(who, "bq_pact", format("%.1f s para juntarse", dt)) end
                end)
            end
        elseif id == CHILLED then chilled[dName] = 0
        elseif COMBUSTION[id] then combust[dName] = { t = now, v = {}, n = 0 }
        elseif a2 and SET.plague[a2] and enc.key == "lk" then
            local who = dName
            After(1.3, function()
                if lastDispel[who] and GetTime() - lastDispel[who] < 2 then return end
                local to = ScanPlague(who)
                if to then FX:AutoAdd(who, "lk_plague_pass", "la peste saltó a " .. to) end
            end)
        end
        return
    end
    if ev == "SPELL_DISPEL" then
        if a5 and SET.plague[a5] and IsMember(sName) and IsMember(dName) then
            lastDispel[dName] = now
            local dispeller, from = sName, dName
            After(1.3, function()
                if not enc then return end
                local to = ScanPlague(from)
                if to then
                    local n = Counter(dispeller, "lk_plague_dispel")
                    if n == 2 then FX:AutoAdd(dispeller, "lk_plague_dispel", "disipada a " .. from .. ", saltó a " .. to) end
                end
            end)
        end
        return
    end
    if ev == "UNIT_DIED" then
        if IsMember(dName, dFlags) then OnDeath(dGUID, dName, now)
        else
            if spikes[dGUID] then EvalSpike(dGUID, now) end
            local id = NpcId(dGUID)
            if id and addWin.sr_split and FX:NpcSet(FX.RULE.sr_split)[id] then CloseAdds("sr_split") end
            local k = NPC_ENC[id or 0]
            if k and k == enc.key then enc.bossDead = true end
        end
    end
end

-------------------------------------------------------------------------------
-- Chat: orden de parar, avisos de AFK, gritos de inicio, necesidad a verdes/azules
-------------------------------------------------------------------------------
local function ToPattern(s)
    if not s then return nil end
    s = s:gsub("([%(%)%.%-%+%[%]%^%$%?%*])", "%%%1")
    s = s:gsub("%%%d%%%$s", "(.+)"):gsub("%%s", "(.+)")
    return "^" .. s .. "$"
end
local NEED_PAT = ToPattern(LOOT_ROLL_NEED)
local NEED_SELF_PAT = ToPattern(LOOT_ROLL_NEED_SELF)
local function OnLootMsg(msg)
    if not FX:RuleOn("gen_need") or not InstanceKind() then return end
    local who, link
    if NEED_PAT then who, link = msg:match(NEED_PAT) end
    if not who and NEED_SELF_PAT then link = msg:match(NEED_SELF_PAT); if link then who = Me() end end
    if not who or not link then return end
    local color = link:match("|c(%x+)|H")
    local itemId = tonumber(link:match("item:(%d+)") or "")
    if itemId and NEED_EXCEPT[itemId] then return end
    local q
    if color == "ff1eff00" then q = 2 elseif color == "ff0070dd" then q = 3 end
    if not q and itemId then q = select(3, GetItemInfo(itemId)) end
    if q == 2 or q == 3 then FX:AutoAdd(who, "gen_need", link:match("%[(.-)%]")) end
end

local function Words(r)
    local out = {}
    for w in tostring(FX:Param(r, "words") or ""):gmatch("[^,]+") do
        w = w:gsub("^%s+", ""):gsub("%s+$", ""):lower()
        if w ~= "" then out[#out + 1] = w end
    end
    return out
end

local function OnChat(event, msg, sender)
    if not msg or not sender then return end
    local low = msg:lower()
    -- avisos de AFK
    if low:find("afk", 1, true) or low:find("brb", 1, true) or low:find("vuelvo", 1, true) or low:find("ausente", 1, true) then
        avisos[sender] = { t = GetTime(), mins = tonumber(low:match("(%d+)")) }
    end
    -- orden de parar del líder o un asistente
    if enc and (event == "CHAT_MSG_RAID_WARNING" or event == "CHAT_MSG_RAID_LEADER" or event == "CHAT_MSG_RAID") then
        local r = roster[sender]
        if r and (r.rank or 0) >= 1 then
            local gr = FX.RULE.gen_stopdps
            for _, w in ipairs(Words(gr)) do
                if low:find(w, 1, true) then
                    local now = GetTime()
                    local key = enc.key == "putri" and "putri_dps" or "gen_stopdps"
                    if FX:RuleOn(key) then
                        stopCall = { start = now + (FX:Param(gr, "grace") or 2), ends = now + (FX:Param(gr, "secs") or 6), rule = key }
                    end
                    break
                end
            end
        end
    end
end

-- AFK: se mira cada pocos segundos
local function CheckAFK()
    if not InGroup() or not InstanceKind() then wipe(afk) return end
    local now = GetTime()
    for name, r in pairs(roster) do
        local u = r.unit
        if u and UnitExists(u) and UnitIsAFK(u) then
            local a = afk[name]
            if not a then a = { since = now }; afk[name] = a end
            local av = avisos[name]
            if av and (av.t < a.since - 300 or av.t > a.since + 60) then av = nil end
            local dur = now - a.since
            if not av then
                if not a.done and dur >= (FX:Param(FX.RULE.afk_noaviso, "secs") or 60) then
                    a.done = true
                    FX:AutoAdd(name, "afk_noaviso", format("AFK %.0f s sin avisar", dur))
                end
            else
                local mins = av.mins or FX:Param(FX.RULE.afk_demora, "secs") or 5
                if not a.done and dur > mins * 60 + 60 then
                    a.done = true
                    FX:AutoAdd(name, "afk_demora", format("avisó %d min y lleva %d", mins, floor(dur / 60)))
                end
            end
        else
            afk[name] = nil
        end
    end
end

-- ---- Cumplimiento: por jefe y por jugador
-- fallan[regla][jugador] = veces, en ese intento
function FX:Fallan(s, ev)
    local out, mira = {}, {}
    for _, k in ipairs(ev.reglas) do mira[k] = true end
    for _, e in ipairs(s.list) do
        if mira[e.rule] and e.state ~= "void" and e.t and e.t >= ev.t - 5 and e.t <= ev.fin + 4 then
            out[e.rule] = out[e.rule] or {}
            out[e.rule][e.player] = (out[e.rule][e.player] or 0) + 1
        end
    end
    return out
end
-- lista de { nombre, clase, jefes, limpios, fallos, si, no, falta } (si/no/falta: sus sanciones)
function FX:Cumplimiento(s)
    s = s or self:Current()
    local por, l = {}, {}
    local function De(n, c)
        local p = por[n]
        if not p then p = { nombre = n, clase = c, jefes = 0, limpios = 0, fallos = 0, si = 0, no = 0, falta = 0 }; por[n] = p; l[#l + 1] = p end
        return p
    end
    for _, ev in ipairs(s.eval or {}) do
        local falla = {}
        for _, x in pairs(self:Fallan(s, ev)) do for n in pairs(x) do falla[n] = true end end
        for n, c in pairs(ev.gente) do local p = De(n, c); p.jefes = p.jefes + 1; if not falla[n] then p.limpios = p.limpios + 1 end end
    end
    for _, e in ipairs(s.list) do
        if e.state == "ok" or e.state == "paid" then
            local p = De(e.player, e.class)
            p.fallos = p.fallos + 1
            if e.cumple == "si" or e.state == "paid" then p.si = p.si + 1 elseif e.cumple == "no" then p.no = p.no + 1 else p.falta = p.falta + 1 end
        end
    end
    for _, p in ipairs(l) do p.pct = p.jefes > 0 and floor(p.limpios * 100 / p.jefes + 0.5) or nil end
    table.sort(l, function(a, b)
        if (a.pct or 101) ~= (b.pct or 101) then return (a.pct or 101) < (b.pct or 101) end
        if a.fallos ~= b.fallos then return a.fallos > b.fallos end
        return a.nombre < b.nombre
    end)
    return l
end
function FX:DecirCumplimiento(s)
    s = s or self:Current()
    local malos, l = {}, self:Cumplimiento(s)
    if #(s.eval or {}) == 0 then Print("aún no hay ningún jefe apuntado en esta sesión.") return end
    local limpios = 0
    for _, p in ipairs(l) do
        if p.pct == 100 then limpios = limpios + 1 elseif p.pct then malos[#malos + 1] = p.nombre .. " " .. p.pct .. "%" end
    end
    ns.Decir(format("[Cumplimiento %s] %d intentos · %d jugadores sin un solo fallo.", s.title or "", #s.eval, limpios), "RAID")
    if #malos > 0 then ns.DecirLista("Jefes limpios: ", malos, "RAID") end
end

-- fallos del reparto, los apunta quien reparte
function FX:Reparto(name, rule, note)
    if not InRaid() then return end
    return self:AutoAdd(name, rule, note)
end
-- llamado desde la mesa de botín
function FX:Dice(name, note)
    if not InRaid() then return end
    self:AutoAdd(name, "gen_dice", note)
end

-------------------------------------------------------------------------------
-- Cuenta del pull de DBM (mensajes de DBM y /dbm pull)
-------------------------------------------------------------------------------
local function DBMStart(secs)
    secs = tonumber(secs)
    if not secs then return end
    if secs <= 0 then dbm.fin = 0 else dbm.fin = GetTime() + math.min(secs, 120) end
    FX:Changed()
end
local function OnDBM(prefix, msg)
    if prefix == "DBMv4-PT" then
        DBMStart((strsplit("\t", msg or "")))
    elseif prefix == "DBMv4-Pizza" then
        local secs, text = strsplit("\t", msg or "")
        text = (text or ""):lower()
        if text:find("pull", 1, true) or text:find("ataque", 1, true) or text:find("iniciando", 1, true) then DBMStart(secs) end
    end
end
local function HookDBM()
    local key = SlashCmdList and ((SlashCmdList.DEADLYBOSSMODS and "DEADLYBOSSMODS") or (SlashCmdList.DBM and "DBM"))
    if not key or FX.dbmHooked then return end
    FX.dbmHooked = true
    local orig = SlashCmdList[key]
    SlashCmdList[key] = function(msg, ...)
        local secs = tostring(msg or ""):lower():match("^%s*pull%s+([%d%.]+)")
        if secs then DBMStart(secs) end
        return orig(msg, ...)
    end
end

-------------------------------------------------------------------------------
-- Eventos
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "RAID_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED",
    "UNIT_PET", "COMBAT_LOG_EVENT_UNFILTERED", "CHAT_MSG_ADDON", "CHAT_MSG_LOOT", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_MONSTER_YELL", "ADDON_LOADED" }) do
    ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        OnCLEU(...)
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, msg, _, sender = ...
        if prefix == FX.PREFIX and msg and sender then OnAddon(msg, sender)
        elseif prefix and prefix:find("^DBM") then OnDBM(prefix, msg) end
    elseif event == "CHAT_MSG_LOOT" then
        OnLootMsg((...) or "")
    elseif event == "CHAT_MSG_MONSTER_YELL" then
        local msg = ...
        local key = msg and ENGAGES[msg]
        if key and FX:Cfg().pullYell and InstanceKind() then
            local last = FX:DB().pulls[1]
            if not (last and time() - last.t < 15) then RecordPull(key, nil, "grito") end
        end
    elseif event:find("^CHAT_MSG_") then
        OnChat(event, ...)
    elseif event == "ADDON_LOADED" then
        local name = ...
        if name and name:find("^DBM") then HookDBM() end
    elseif event == "PLAYER_LOGIN" then
        FX:DB()
        UpdateRoster()
        HookDBM()
    elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" or event == "UNIT_PET" then
        UpdateRoster()
        if event ~= "UNIT_PET" then FX:Changed() end
    else
        UpdateRoster()
        dbm.fin = 0
        -- sesión nueva al entrar en la banda si la anterior es de hace más de 6 horas
        After(5, function()
            local kind = InstanceKind()
            if not kind or not FX:Cfg().autoSession or FX:SyncActive() then return end
            local s = FX:Current()
            local lastT = s.start
            for _, e in ipairs(s.list) do if e.t and e.t > lastT then lastT = e.t end end
            if time() - lastT > 6 * 3600 or (#s.list == 0 and s.title ~= FX:SessionTitle()) then FX:NewSession(not FX:CanEdit()) end
        end)
    end
end)

local acc, accAFK = 0, 0
ev:SetScript("OnUpdate", function(_, el)
    local now = GetTime()
    for i = #timers, 1, -1 do
        local t = timers[i]
        if t and now >= t[1] then table.remove(timers, i); t[2]() end
    end
    -- cola de mensajes de addon
    if #sendQueue > 0 and InGroup() then
        local chan = InRaid() and "RAID" or "PARTY"
        for _ = 1, 2 do
            local m = table.remove(sendQueue, 1)
            if not m then break end
            SendAddonMessage(FX.PREFIX, m, chan)
        end
    elseif #sendQueue > 0 then wipe(sendQueue) end
    -- cola de chat
    if #chatQueue > 0 and now - lastChat > 0.8 then
        lastChat = now
        local m = table.remove(chatQueue, 1)
        SendChatMessage(m[1], m[2], nil, m[3])
    end
    acc = acc + el
    accAFK = accAFK + el
    if accAFK >= 5 then accAFK = 0; CheckAFK() end
    if acc < 1 then return end
    acc = 0
    -- ventanas de adds con tiempo
    for k, w in pairs(addWin) do if w.ends and now > w.ends then CloseAdds(k) end end
    if stopCall and now > stopCall.ends then stopCall = nil end
    -- fin del encuentro: nadie de la banda en combate durante 3 segundos
    if enc then
        if AnyInCombat() then outOfCombat = 0 else
            outOfCombat = outOfCombat + 1
            if outOfCombat >= 3 then EndEncounter() end
        end
    end
    -- latido del que manda
    if FX:Cfg().sync and InGroup() and FX:IsRecorder() and now - lastMyHB > 60 then
        lastMyHB = now
        local s = FX:Current()
        SendAddonMessage(FX.PREFIX, format("H^%s^%d", s.id, #s.list), InRaid() and "RAID" or "PARTY")
    end
end)

function FX:InEncounter() return enc and FX.ENC[enc.key] end
function FX:Test(como)
    RecordPull("lady", Me(), como or "habilidad", 48638, GetSpellInfo(48638), nil, true)
end
