-- Pint's Dungeon Journal: dungeons new in WoW Forever, from what was published about the Forever beta (boss loot by item id;
-- bosses and drops may still change). Added to the journal like the original dungeons.
-- (Where the game's map number isn't known yet - a negative number here - the dungeon is found by its name when you're inside.)
local JD = PintsJournalData
if not JD then return end
-- each one goes in among the original dungeons by level, so the menu and Prev / Next dungeon keep their order
local function Add(d)
	local list = JD.dungeons
	for i, x in ipairs(list) do
		if x[6] == d[6] and x[4] > d[4] then table.insert(list, i, d); return end
		if x[6] > d[6] then table.insert(list, i, d); return end
	end
	list[#list + 1] = d
end
local function Item(id, inv, cls, req, q, name) if not JD.items[id] then JD.items[id] = { inv, cls, req, q, 0, name } end end

Add({ 2999, "Ruins of Lordaeron", "Tirisfal Glades", 15, 22, 0, { "Rath'mael" },
	"Above the Undercity lie the shattered streets of Lordaeron's old capital. Spiders, ghouls, abominations and restless spirits now walk its alleys and market square, and somewhere among the graves the lich Rath'mael gathers the dead.",
	{
		{ "Witherfang", 17, { 271201, 33, 271202, 33, 271203, 33 } },
		{ "The Butcher", 17, { 271204, 33, 271205, 33, 271206, 33 } },
		{ "Viktor the Vile", "?", { 271211, 33, 271212, 33, 271218, 33 } },
		{ "The Abandoned", "?", { 271207, 33, 271208, 33, 271216, 33 } },
		{ "Bjork", "?", { 271209, 33, 271210, 33, 271217, 33 } },
		{ "Rath'mael", "?", { 271213, 33, 271214, 33, 271215, 33 } },
	} })
-- items[id] = { inventoryType, class*100+subclass, requiredLevel, quality, classMask, name }
Item(271201, 6, 403, 15, 3, "Atrophic Girdle")
Item(271202, 9, 402, 15, 3, "Witherbite Bracers")
Item(271203, 17, 210, 15, 3, "Segmented Spider Leg")
Item(271204, 13, 215, 15, 3, "Meathook Slicer")
Item(271205, 5, 403, 15, 3, "Abomination Bones")
Item(271206, 20, 401, 15, 3, "Leftover Abomination Skin")
Item(271211, 8, 403, 17, 3, "Vilewalkers")
Item(271212, 5, 402, 17, 3, "Bloodied Chestwraps")
Item(271218, 13, 207, 17, 3, "Vileblood Scimitar")
Item(271207, 7, 401, 17, 3, "Rotmender's Leggings")
Item(271208, 10, 403, 17, 3, "Grip of Fear")
Item(271216, 21, 204, 17, 3, "Scepter of the Abandoned")
Item(271209, 7, 403, 16, 3, "Bonerust Leggings")
Item(271210, 6, 401, 16, 3, "Tuskwrap Belt")
Item(271217, 17, 201, 16, 3, "Corpse Chopper")
Item(271213, 14, 406, 19, 3, "Mirror of Rath'mael")
Item(271214, 8, 401, 19, 3, "Rotmender's Treads")
Item(271215, 17, 210, 19, 3, "Coldspire Staff")

Add({ -1002, "City of Dalaran", "Alterac Mountains", 28, 35, 0, { "Shade of the Archmage" },
	"Behind its violet dome the city of the Kirin Tor has gone wrong. Unstable magic leaks through the sewers and streets, constructs and anomalies run loose, a fel grove has taken root, and something wearing an archmage's shadow waits at its heart. Reached through the sewer gate on the city's northwest side.",
	{
		{ "Atrexis the Grave Knight", 29, { 273036, 35, 273032, 36, 273033, 29 } },
		{ "Lyn the Ignored", "? (secret)", { 273053, 33, 273054, 33, 273055, 33 } },
		{ "Arcane Anomaly", "?", { 273031, 33, 273034, 33, 273035, 33 } },
		{ "Arcanic Enigma", "?", { 273043, 33, 273044, 33, 273045, 33 } },
		{ "Unstable Sentinel", "?", { 273046, 33, 273047, 33, 273048, 33 } },
		{ "Fel Ancient", "?", { 273037, 33, 273038, 33, 273039, 33 } },
		{ "Mana Devourer", "?", { 273040, 33, 273041, 33, 273042, 33 } },
		{ "Shade of the Archmage", "?", { 273049, 33, 273051, 33, 273052, 33 } },
	} })
Item(273036, 9, 401, 0, 3, "Graveweave Bindings")
Item(273032, 11, 400, 0, 3, "Bonebinder's Signet")
Item(273033, 26, 218, 0, 3, "Gravespike Repeater")
Item(273053, 21, 215, 0, 3, "Tendonscraper Dagger")
Item(273054, 10, 402, 0, 3, "Cartilage Shapers")
Item(273055, 14, 406, 0, 3, "Bonepile Gaze")
Item(273031, 11, 400, 0, 3, "Runemender's Seal")
Item(273034, 10, 401, 0, 3, "Ephemeral Grips")
Item(273035, 5, 403, 0, 3, "Mana-Warped Chain Shirt")
Item(273043, 26, 219, 0, 3, "Wand of Mana Concentration")
Item(273044, 20, 401, 0, 3, "Violet Sorcerer's Robes")
Item(273045, 16, 401, 0, 3, "Drape of Shifting Energy")
Item(273046, 17, 201, 0, 3, "Guardian's Dualblade")
Item(273047, 3, 402, 0, 3, "Unstable Crystalline Shoulderpads")
Item(273048, 7, 403, 0, 3, "Refractory Scaleguards")
Item(273037, 17, 206, 0, 3, "Felbough Arm")
Item(273038, 5, 402, 0, 3, "Garb of Fallen Felbark")
Item(273039, 6, 401, 0, 3, "Blightleaf Rope")
Item(273040, 17, 210, 0, 3, "Spine of the Devourer")
Item(273041, 6, 402, 0, 3, "Slitherwrap Girdle")
Item(273042, 8, 403, 0, 3, "Manascale Treads")
Item(273049, 2, 400, 0, 3, "Archmagister's Faceted Pendant")
Item(273051, 3, 401, 0, 3, "Violet Sorcerer's Mantle")
Item(273052, 23, 400, 0, 3, "Ponderous Orb")

-- The rest of WoW Forever's new dungeons. Loot by item number where it has been published (timesaver.gg, conquestcapped,
-- wowhead); where only the names are known yet, the item has a stand-in number below zero (shown by name, without a
-- tooltip) until the real one is out. Drop chances aren't known for any of them yet.
local nextStandIn = -2001
local function Named(name, inv, cls, req)
	local id = nextStandIn; nextStandIn = nextStandIn - 1
	JD.items[id] = { inv, cls, req or 0, 3, 0, name }
	return id
end

Add({ -1003, "Hall of Thanes", "Ironforge", 13, 18, 0, { "Durgen Dirgehammer" },
	"Deep in the bedrock beneath the Great Forge lie the tombs of Ironforge's ancient thanes. Dark Iron dwarves have broken in to plunder the dead, and the old guardians of the vault have woken. The way in is a web-covered passage in the High Seat, beside King Magni.",
	{
		{ "Faldrim Anvilmar", "?", { 270227, 0, 271096, 0, 271097, 0 } },
		{ "Magmatus", "?", { 270230, 0, 270231, 0, 271095, 0 } },
		{ "Plunder", "?", { 270228, 0, 270229, 0, 271098, 0 } },
		{ "Durgen Dirgehammer", "?", { 270256, 0, 270260, 0, 270261, 0 } },
	} })
Item(270227, 2, 400, 13, 3, "Ephemeral Choker")
Item(271096, 9, 401, 13, 3, "Aetherwisp Bracers")
Item(271097, 16, 401, 13, 3, "Spiritwraith Drape")
Item(270230, 6, 403, 13, 3, "Kindlegem Girdle")
Item(270231, 10, 402, 13, 3, "Flamefist Grips")
Item(271095, 21, 215, 13, 3, "Fang of Magmatus")
Item(270228, 17, 210, 13, 3, "Golemheart Stave")
Item(270229, 8, 403, 13, 3, "Treads of the Protector Golem")
Item(271098, 5, 403, 13, 3, "Golemguard Chest")
Item(270256, 21, 200, 13, 3, "Durgen's Crescent Axe")
Item(270260, 7, 402, 13, 3, "Direhammer Leggings")
Item(270261, 0, 401, 13, 3, "Robes of the Disgraced Thane")

Add({ -1004, "Excavation Site: Wetlands", "Wetlands", 26, 33, 0, { "Relic Guardian" },
	"Past a drowned marsh and a thicket thick with raptors, the Explorers' League dug up something the titans left behind - and the Dragonmaw orcs have taken the dig site for themselves. At its heart an ancient titan device still guards its relic.",
	{
		{ "Saltspine", "?", { 273022, 0, 273023, 0, 273024, 0 } },
		{ "Shadetooth", "?", { 273025, 0, 273026, 0, 273027, 0 } },
		{ "Highland Horror", "? (optional)", {} },
		{ "Relic Guardian", "?", { 273028, 0, 273029, 0, 273030, 0 } },
	} })
Item(273022, 7, 402, 26, 3, "Supple Bellyskin Leggings")
Item(273023, 6, 403, 26, 3, "Saltscale Girdle")
Item(273024, 8, 401, 26, 3, "Glinteye Slippers")
Item(273025, 8, 403, 26, 3, "Raptorclaw Greaves")
Item(273026, 5, 402, 26, 3, "Garb of Florid Feathers")
Item(273027, 23, 400, 26, 3, "Raptor's Gaze")
Item(273028, 3, 403, 28, 3, "Reliquary Mantle")
Item(273029, 26, 203, 28, 3, "Golemsight Long Gun")
Item(273030, 11, 400, 28, 3, "Ring of Power Regulation")

Add({ -1005, "The Drowned City", "Stranglethorn Vale", 35, 40, 0, { "Min'loth the Serpent" },
	"A sunken Gurubashi city - the lost city of I'lalai - has risen from the sea off Stranglethorn's west coast. Naga, undead trolls and the Saltseer pirates whose ship crashed into the ruins all fight over it. The way in is an underwater cavern, Sunken Hollow, west of the Vile Reef.",
	{
		{ "Zul'Alai", 37, { 274600, 0, 274598, 0, 274599, 0 } },
		{ "Var'Taka", 38, { 274602, 0, 274601, 0 } },
		{ "Captain Dreadrise", 38, { 274604, 0, 274605, 0, 274603, 0 } },
		{ "Deathless Marrow", 39, { 274606, 0, 274607, 0 } },
		{ "Primeval Elemental", 38, { 274612, 0, 274611, 0, 274613, 0, 274614, 0, 274615, 0 } },
		{ "Gill", "?", {} },
		{ "Min'loth the Serpent", 40, { 274610, 0, 274608, 0, 274609, 0 } },
	} })
-- (slots from the item names; the game's own tooltip shows the details)
Item(274600, 9, 0, 0, 3, "Berserker Shackles")
Item(274598, 13, 200, 0, 3, "Bloodslash Axe")
Item(274599, 9, 402, 0, 3, "Oathbound Bracers")
Item(274602, 7, 0, 0, 3, "Brinebelly Leggings")
Item(274601, 17, 206, 0, 3, "Harpoon of Command")
Item(274604, 26, 203, 0, 3, "Frosty Blunderbuss")
Item(274605, 6, 0, 0, 3, "Briny Sash")
Item(274603, 13, 207, 0, 3, "Dreadfrost Saber")
Item(274606, 17, 210, 0, 3, "Bloodspine Staff")
Item(274607, 3, 0, 0, 3, "Viscera Spaulders")
Item(274612, 16, 401, 0, 3, "Waterlogged Burial Shroud")
Item(274611, 0, 401, 0, 3, "Robe of the Drowned")
Item(274613, 16, 401, 0, 3, "Priestess Cloak")
Item(274614, 11, 400, 0, 3, "Knucklebone Ring")
Item(274615, 12, 400, 0, 3, "Heart of the Primeval")
Item(274610, 10, 0, 0, 3, "Ritual-Binder's Gloves")
Item(274608, 13, 0, 0, 3, "Maw of Min'loth")
Item(274609, 1, 0, 0, 3, "Serpentbane Crown")

Add({ -1006, "Krol'dok Stronghold", "Riverglades", 40, 45, 0, { "Overlord Mugg" },
	"An ogre fortress on the hill above Sunnyglade, on the north side of the Riverglades, where something is stirring strange magic. The way in is a cave west of the fortress gates.",
	{
		{ "Slavecrusher Grox", "?", { Named("Resistance Breaker Spaulder", 3, 403), 0 } },
		{ "Twilight Commander Zarmok", "?", { Named("Shadowlight Athame", 21, 215), 0 } },
		{ "Bossman Toof", "?", { Named("Big-Belly Belt", 6, 401), 0 } },
		{ "Nar'gurk", "?", { Named("Chain of the Corruptor", 2, 400), 0 } },
		{ "Overlord Mugg", "?", { Named("Emblem of Slamming", 12, 400), 0 } },
	} })

Add({ -1007, "Alcaz Prison", "Dustwallow Marsh", 48, 53, 0, { "The Questioner", "Blazeroar" },
	"A remote island prison off the Dustwallow Marsh coast - long rumoured to have held King Varian Wrynn. The way in is the basement of the great building above the island's dock.",
	{
		{ "Tidemistress Ca'zass", "?", { Named("Cloak of the Tidemistress", 16, 401), 0 } },
		{ "Overseer Wrex", "?", { Named("Wrex's Pinky Ring", 11, 400), 0 } },
		{ "Katerina the Cleaner", "?", { Named("Sentimental Locket", 2, 400), 0 } },
		{ "Zarla Ober", "?", {} },
		{ "The Questioner", "?", { Named("Girdle of Extracted Answers", 6, 404), 0 } },
		{ "Blazeroar", "?", {} },
	} })

Add({ -1008, "Blackmaw Hold", "Azshara", 55, 60, 0, { "Varrox Bleakhoof" },
	"A furbolg city in Azshara, built where a gate was meant to lead to Timbermaw Hold. The Blackmaw clan holds it and fights a deep-rooted corruption - said to be larger even than Blackrock Depths. Reached through a furbolg tunnel; the way in itself sits on the Winterspring side.",
	{
		{ "Withermaw", "?", { 280062, 0, 280063, 0, 280064, 0 } },
		{ "Bonesnout the Unbroken", "?", { 280059, 0, 280060, 0, 280061, 0 } },
		{ "Moontouched Wanderer", "?", { 280079, 0, 280080, 0 } },
		{ "Impaan the Imprisoner", "?", { 280056, 0, 280057, 0, 280058, 0 } },
		{ "Unbound Spirit", "?", { 280071, 0, 280072, 0, 280073, 0 } },
		{ "Varrox Bleakhoof", "?", {  } },
		{ "Elder Shaman Bloodmane", "?", { 280068, 0, 280070, 0 } },
	} })

Add({ -1009, "Shaper's Terrace", "Un'Goro Crater", 58, 60, 0, { "Bolt", "Cinder", "Snowtalon", "Nanaya" },
	"An ancient titan facility on the hill above Marshal's Refuge, overrun by Un'Goro's dinosaurs and a few of its old constructs. The crater's power crystals can be carried in and used at its consoles.",
	{
		{ "Bolt", "?", {} },
		{ "Cinder", "?", {} },
		{ "Snowtalon", "?", {} },
		{ "Nanaya", "?", {} },
	} })

-- WoW Forever's level ranges for the original dungeons (Wowhead's WoW Forever database, November 15, 2026). Wowhead gives
-- one range per dungeon, so Dire Maul's and Stratholme's wings all get theirs; Scarlet Monastery's and Blackrock Spire's
-- wings keep their own (they fit inside Forever's). Classic Era keeps Classic's ranges.
if type(issecretvalue) == "function" then
	local FOREVER_LEVELS = {
		["Ragefire Chasm"] = { 15, 25 }, ["Wailing Caverns"] = { 17, 27 }, ["The Deadmines"] = { 15, 25 },
		["Shadowfang Keep"] = { 22, 30 }, ["Blackfathom Deeps"] = { 22, 32 }, ["The Stockade"] = { 22, 32 },
		["Gnomeregan"] = { 26, 36 }, ["Razorfen Kraul"] = { 32, 42 }, ["Razorfen Downs"] = { 37, 47 },
		["Uldaman"] = { 42, 52 }, ["Zul'Farrak"] = { 46, 56 }, ["Maraudon"] = { 42, 52 }, ["Sunken Temple"] = { 50, 60 },
		["Blackrock Depths"] = { 52, 60 }, ["Dire Maul: East"] = { 44, 54 }, ["Dire Maul: West"] = { 44, 54 },
		["Dire Maul: North"] = { 44, 54 }, ["Scholomance"] = { 55, 60 }, ["Stratholme: Live"] = { 48, 58 },
		["Stratholme: Undead"] = { 48, 58 },
	}
	for _, d in ipairs(JD.dungeons) do
		local l = FOREVER_LEVELS[d[2]]
		if l then d[4], d[5] = l[1], l[2] end
	end
end

-- WoW Forever's own raids (opened 10 December 2026), from Wowhead's WoW Forever loot guides and zone pages (December 13, 2026).
-- Drop chances aren't known yet; bosses with no loot listed yet are left out.
Add({ -1010, "The Barrow Deeps", "", 60, 60, 1, { "Well of Sorrow" },
	"WoW Forever's own raid: a frozen warren of the Deepscar wendigo, the spider Khalith and stranger things beneath the snow. Ravus and Darlissa, Del'lynar Songwood and Sonya Darkhallow have no loot listed yet.",
	{
		{ "Chillhowl", 63, { 278555, 0, 278666, 0, 18204, 0, 278615, 0, 278607, 0, 278616, 0, 278611, 0, 278656, 0, 278657, 0, 279493, 0 } },
		{ "Khalith the Dreadspinner", 63, { 278664, 0, 278939, 0, 278659, 0, 278934, 0, 278660, 0, 278935, 0, 278942, 0, 278938, 0, 279496, 0 } },
		{ "Amethrax", 63, { 278614, 0, 278658, 0, 278921, 0, 278662, 0, 278918, 0, 278919, 0 } },
		{ "Elder Tangleclaw", 63, { 278669, 0, 278668, 0, 278963, 0, 278962, 0, 278947, 0, 278958, 0, 279497, 0, 278960, 0, 278961, 0 } },
		{ "Well of Sorrow", 63, { 278661, 0, 278933, 0, 278931, 0 } },
	} })
Add({ -1011, "Hyjal Summit", "Mount Hyjal", 60, 60, 1, { "The Wild King" },
	"WoW Forever's own raid on Mount Hyjal: the ancients and wild gods of the mountain, and what corrupts them. Its bosses drop the tier 2 shoulder, chest and boot tokens.",
	{
		{ "Bandalar", 63, { 278202, 0, 278209, 0, 18202, 0, 278208, 0, 278519, 0, 278215, 0, 278210, 0, 278203, 0, 278212, 0, 278509, 0, 278204, 0, 278211, 0, 278206, 0, 278213, 0, 278205, 0, 278496, 0, 278207, 0, 278513, 0, 278214, 0 } },
		{ "Time-Lost Battalion", 63, { 278218, 0, 278260, 0, 278269, 0, 278259, 0, 278520, 0, 278254, 0, 278264, 0, 278257, 0, 278256, 0, 279489, 0, 278266, 0, 278526, 0, 278267, 0 } },
		{ "Old Gloomlurker", 63, { 278227, 0, 278226, 0, 278419, 0, 278426, 0, 278514, 0, 278420, 0, 278508, 0, 278413, 0, 278421, 0, 278414, 0, 278503, 0, 278417, 0, 278422, 0, 278510, 0, 278416, 0, 278425, 0, 278418, 0, 278424, 0 } },
		{ "Kathris the Haunted", 63, { 278229, 0, 278453, 0, 278449, 0, 278450, 0, 278445, 0, 279030, 0, 279029, 0, 279028, 0 } },
		{ "Elder Minderel", 63, { 278317, 0, 278318, 0, 278312, 0, 278541, 0, 278313, 0, 278542, 0, 278319, 0, 278480, 0, 278320, 0 } },
		{ "Council of Thorns", 63, { 278456, 0, 278443, 0 } },
		{ "Ancient of Decay", 63, { 278217, 0, 278271, 0, 278270, 0, 278247, 0, 279484, 0, 278236, 0, 278237, 0, 278250, 0, 279485, 0, 278248, 0, 278251, 0, 278511, 0, 278238, 0, 279486, 0, 278239, 0, 278240, 0, 272403, 0, 278253, 0 } },
		{ "Sylvestris Dusksong", 63, { 18203, 0, 278220, 0, 278219, 0, 278278, 0, 278546, 0, 278280, 0, 278272, 0, 278273, 0, 278294, 0, 278275, 0 } },
		{ "Gharalis the Abyssal", 63, { 278228, 0, 280206, 0, 278504, 0, 278434, 0, 278428, 0, 279491, 0, 278442, 0, 278435, 0, 278431, 0, 278436, 0, 279492, 0, 278432, 0, 278545, 0, 278439, 0 } },
		{ "Anara Chillwind", 63, { 278221, 0, 278305, 0, 278304, 0, 278311, 0, 278299, 0, 278306, 0, 278307, 0, 278300, 0, 278302, 0, 278524, 0, 278309, 0, 278301, 0, 278310, 0, 278303, 0 } },
		{ "Tracker Stillwind", 63, { 278412, 0, 278389, 0, 278390, 0, 279042, 0, 279041, 0, 279040, 0, 16665, 0 } },
		{ "Nythus the Dreambound", 63, { 278405, 0, 278475, 0, 278429, 0, 278464, 0, 278473, 0, 278394, 0 } },
		{ "The Wild King", 63, { 278477, 0, 280213, 0, 279026, 0, 279025, 0, 279024, 0 } },
	} })
Item(278555, 13, 204, 60, 4, "Deepscar Knucklebreaker")
Item(278666, 15, 202, 60, 4, "Crystalstring Hornbow")
Item(18204, 16, 401, 60, 4, "Eskhandar's Pelt")
Item(278615, 1, 401, 60, 4, "Crown of the Hollow Queen")
Item(278607, 3, 402, 60, 4, "Auroral Epaulets")
Item(278616, 6, 402, 60, 4, "Winterhide Cinch")
Item(278611, 7, 403, 60, 4, "Legguards of Bitter Cold")
Item(278656, 8, 403, 60, 4, "Snowrunners")
Item(278657, 9, 404, 60, 4, "Deepwell Armguards")
Item(279493, 10, 404, 60, 4, "Chillhowl's Dominion")
Item(278664, 17, 210, 60, 4, "Gallowsbough")
Item(278939, 12, 400, 60, 4, "The Hanging Thread")
Item(278659, 6, 401, 60, 4, "Webwoven Sash")
Item(278934, 7, 401, 60, 4, "Dreadspun Legwraps")
Item(278660, 3, 402, 60, 4, "Twin Fang Mantle")
Item(278935, 5, 402, 60, 4, "Scarletfang Vest")
Item(278942, 3, 403, 60, 4, "Gravesilk Mantle")
Item(278938, 10, 404, 60, 4, "Venomclasp Gauntlets")
Item(279496, 8, 404, 60, 4, "Broodweaver's Sabatons")
Item(278614, 17, 206, 60, 4, "Strataspike")
Item(278658, 14, 406, 60, 4, "Crystalline Rampart")
Item(278921, 11, 400, 60, 4, "Ring of Violet Diamonds")
Item(278662, 5, 401, 60, 4, "Garb of Endless Gleam")
Item(278918, 10, 403, 60, 4, "Gemcutter's Grips")
Item(278919, 8, 403, 60, 4, "Pulsewalker Boots")
Item(278669, 17, 201, 60, 4, "Blackmaw Chopper")
Item(278668, 21, 213, 60, 4, "The Tangleclaw")
Item(278963, 28, 409, 60, 4, "Totem of Elders")
Item(278962, 16, 401, 60, 4, "Omenfur Pelt")
Item(278947, 10, 402, 60, 4, "Hands of the Ancestors")
Item(278958, 7, 402, 60, 4, "Greatbear Legguards")
Item(279497, 6, 403, 60, 4, "Warbelt of the Wildlord")
Item(278960, 1, 404, 60, 4, "Crown of the Blackmaw")
Item(278961, 8, 404, 60, 4, "Earthshaker Sabatons")
Item(278661, 17, 208, 60, 4, "Hexcalibur")
Item(278933, 2, 400, 60, 4, "Riptide Pendant")
Item(278931, 5, 403, 60, 4, "Breastplate of the Drowned Moon")
Item(278202, 17, 206, 60, 4, "Dreampiercer")
Item(278209, 13, 213, 60, 4, "Bandalar's Grasp")
Item(18202, 22, 213, 60, 4, "Eskhandar's Left Claw")
Item(278208, 12, 400, 60, 4, "Seed of Eternity")
Item(278519, 11, 400, 60, 4, "Votive Ring")
Item(278215, 16, 401, 60, 4, "Drape of the Black Thorn")
Item(278210, 9, 401, 60, 4, "Moonwake Bands")
Item(278203, 7, 401, 60, 4, "Moonwoven Leggings")
Item(278212, 3, 402, 60, 4, "Mantle of the Greatstag")
Item(278509, 5, 402, 60, 4, "Vest of the Lightless Sky")
Item(278204, 6, 402, 60, 4, "Wildkeeper's Cord")
Item(278211, 8, 402, 60, 4, "Grovewalker Treads")
Item(278206, 1, 403, 60, 4, "Dreamcaller's Visage")
Item(278213, 9, 403, 60, 4, "Stormroot Bindings")
Item(278205, 10, 403, 60, 4, "Longwatch Handguards")
Item(278496, 10, 403, 60, 4, "Starbreaker Gauntlets")
Item(278207, 5, 404, 60, 4, "Ironoak Breastplate")
Item(278513, 6, 404, 60, 4, "Belt of Fallen Kingdoms")
Item(278214, 8, 404, 60, 4, "Rootbreaker Boots")
Item(278218, 13, 207, 60, 4, "Rumination")
Item(278260, 25, 216, 60, 4, "Wraithfang Knives")
Item(278269, 11, 400, 60, 4, "Basaltus' Seal")
Item(278259, 16, 401, 60, 4, "Phantom Commander Cloak")
Item(278520, 7, 401, 60, 4, "Moonscribe Trousers")
Item(278254, 8, 401, 60, 4, "Footwraps of the Fallen Watch")
Item(278264, 10, 402, 60, 4, "Vaelorian's Clutches")
Item(278257, 9, 403, 60, 4, "Spiritbound Wristguards")
Item(278256, 6, 403, 60, 4, "Belt of Endless Marches")
Item(279489, 6, 403, 60, 4, "Starcaller Cord")
Item(278266, 8, 403, 60, 4, "Legionstriders")
Item(278526, 3, 404, 60, 4, "Pauldrons of Zin-Azshari")
Item(278267, 7, 404, 60, 4, "Legguards of the Last Stand")
Item(278227, 13, 200, 60, 4, "Dreadmire Hatchet")
Item(278226, 15, 219, 60, 4, "Wand of Forgotten Wails")
Item(278419, 12, 400, 60, 4, "Old Gloomlurker Eye")
Item(278426, 11, 400, 60, 4, "Gloomrunner's Ring")
Item(278514, 16, 401, 60, 4, "Shroud of Bygone Thrones")
Item(278420, 5, 401, 55, 4, "Robe of Unseen Whispers")
Item(278508, 10, 401, 60, 4, "Last Seer's Handwraps")
Item(278413, 10, 401, 60, 4, "Mirewoven Mitts")
Item(278421, 3, 402, 60, 4, "Spaulders of Lost Paths")
Item(278414, 7, 402, 60, 4, "Miststalker Leggings")
Item(278503, 8, 402, 60, 4, "Boots of Hidden Tracks")
Item(278417, 1, 403, 60, 4, "Helm of the Murkwatch")
Item(278422, 5, 403, 60, 4, "Gloomhide Chestguard")
Item(278510, 10, 403, 60, 4, "Thunderwake Handguards")
Item(278416, 6, 403, 60, 4, "Belt of Faded Steps")
Item(278425, 3, 404, 60, 4, "Patient Terror Pauldrons")
Item(278418, 10, 404, 60, 4, "Suffocating Gauntlets")
Item(278424, 6, 404, 60, 4, "Girdle of the Drowned")
Item(278229, 17, 210, 60, 4, "Soulrip Staff")
Item(278453, 2, 400, 60, 4, "Whisperchain Amulet")
Item(278449, 5, 402, 60, 4, "Tunic of the Restless")
Item(278450, 1, 403, 60, 4, "Phantomspeaker Mask")
Item(278445, 9, 404, 60, 4, "Vambraces of Bound Spirit")
Item(279030, 0, 1200, 60, 4, "Corrupted Pauldrons of the Harbinger")
Item(279029, 0, 1200, 60, 4, "Corrupted Pauldrons of the Sentinel")
Item(279028, 0, 1200, 60, 4, "Corrupted Pauldrons of the Warden")
Item(278317, 16, 401, 60, 4, "Shroud of Vitality")
Item(278318, 1, 401, 60, 4, "Headdress of Enduring Faith")
Item(278312, 3, 401, 60, 4, "Frozen Shoulderpads")
Item(278541, 5, 401, 60, 4, "Vest of Unshackled Beasts")
Item(278313, 1, 402, 60, 4, "Cowl of Winter's Grace")
Item(278542, 9, 402, 60, 4, "Dreamsap Wristguards")
Item(278319, 7, 402, 60, 4, "Leggings of the White Summit")
Item(278480, 8, 402, 60, 4, "Foreststalker Treads")
Item(278320, 6, 403, 60, 4, "Waistband of Ala'ro")
Item(278456, 8, 402, 60, 4, "Rootbinder's Boots")
Item(278443, 7, 403, 60, 4, "Leggings of Ancient Council")
Item(278217, 17, 201, 60, 4, "Wyr'raendor, the Rotcleaver")
Item(278271, 2, 400, 60, 4, "Seed of Unreason")
Item(278270, 16, 401, 60, 4, "Decayer's Drape")
Item(278247, 1, 401, 60, 4, "Hood of Twisted Renewal")
Item(279484, 1, 401, 60, 4, "Shawl of the Seventh Vision")
Item(278236, 5, 401, 60, 4, "Robe of Withered Boughs")
Item(278237, 1, 402, 60, 4, "Mask of Festering Madness")
Item(278250, 9, 402, 60, 4, "Sporebloom Bracers")
Item(279485, 10, 402, 60, 4, "Gloves of Unbound Thought")
Item(278248, 7, 402, 60, 4, "Leggings of Forgotten Duty")
Item(278251, 5, 403, 60, 4, "Blightbark Hauberk")
Item(278511, 7, 403, 60, 4, "Kaldorei Resistance Leggings")
Item(278238, 8, 403, 60, 4, "Thornrot Treads")
Item(279486, 5, 404, 60, 4, "Dynastic Breastplate")
Item(278239, 10, 404, 60, 4, "Grips of Fading Life")
Item(278240, 6, 404, 60, 4, "Rootbound Girdle")
Item(272403, 6, 404, 60, 4, "Valiant's Waistguard")
Item(278253, 8, 404, 60, 4, "Fallen Grove Sabatons")
Item(18203, 21, 213, 60, 4, "Eskhandar's Right Claw")
Item(278220, 13, 213, 60, 4, "Stormwraith's Talon")
Item(278219, 15, 202, 60, 4, "Featherstorm Longbow")
Item(278278, 28, 407, 60, 4, "Libram of the Wild Sky")
Item(278546, 2, 400, 60, 4, "Shockseed Amulet")
Item(278280, 1, 401, 60, 4, "Tempestwing Circlet")
Item(278272, 6, 401, 60, 4, "Belt of Restorative Gales")
Item(278273, 1, 402, 60, 4, "Roostkeeper's Visage")
Item(278294, 7, 402, 60, 4, "Dusksong Dungarees")
Item(278275, 5, 403, 60, 4, "Cuirass of the Broken Oath")
Item(278228, 17, 206, 60, 4, "Halberd of Regret")
Item(280206, 17, 205, 60, 4, "Abysswalker Greathammer")
Item(278504, 2, 400, 60, 4, "Gharalis' Nightmare")
Item(278434, 9, 400, 60, 4, "Specterskin Bracers")
Item(278428, 6, 400, 60, 4, "Cincture of Possession")
Item(279491, 6, 400, 60, 4, "Stagspeaker Sash")
Item(278442, 3, 400, 60, 4, "Sunken Spaulders")
Item(278435, 9, 400, 60, 4, "Bands of the Abyss")
Item(278431, 3, 400, 60, 4, "Pauldrons of the Hollow God")
Item(278436, 7, 400, 60, 4, "Leggings of Borrowed Flesh")
Item(279492, 8, 400, 60, 4, "Boots of Gentle Rain")
Item(278432, 1, 400, 60, 4, "Helm of the Empty Vessel")
Item(278545, 9, 400, 60, 4, "Dawnbloom Bracers")
Item(278439, 8, 400, 60, 4, "Monolith Sabatons")
Item(278221, 21, 207, 60, 4, "Eventide Blade")
Item(278305, 15, 219, 60, 4, "Wand of Pale Light")
Item(278304, 12, 400, 60, 4, "Prism of Duality")
Item(278311, 11, 400, 60, 4, "Ring of Last Light")
Item(278299, 5, 401, 60, 4, "Robe of Veiled Stars")
Item(278306, 8, 401, 60, 4, "Moonstep Slippers")
Item(278307, 5, 402, 60, 4, "Starshaper Vestments")
Item(278300, 9, 402, 60, 4, "Astral Bindings")
Item(278302, 1, 403, 60, 4, "Crown of the Crescent Hunt")
Item(278524, 1, 403, 60, 4, "Moon Guard Warhelm")
Item(278309, 7, 403, 60, 4, "Starfall Leggings")
Item(278301, 8, 403, 60, 4, "Phasewalkers")
Item(278310, 10, 404, 60, 4, "Gauntlets of Lunar Resolve")
Item(278303, 6, 404, 60, 4, "Shattering Star Girdle")
Item(278412, 16, 401, 60, 4, "Cloak of the Unerring")
Item(278389, 7, 401, 60, 4, "Wildweave Pants")
Item(278390, 10, 402, 60, 4, "Godhunter Grips")
Item(279042, 0, 1200, 60, 4, "Corrupted Boots of the Harbinger")
Item(279041, 0, 1200, 60, 4, "Corrupted Boots of the Sentinel")
Item(279040, 0, 1200, 60, 4, "Corrupted Boots of the Warden")
Item(16665, 0, 900, 60, 2, "Tome of Tranquilizing Shot")
Item(278405, 23, 400, 60, 4, "Despair's End")
Item(278475, 2, 400, 60, 4, "Gorget of Remorse")
Item(278429, 5, 402, 60, 4, "Dreambound Husk")
Item(278464, 10, 402, 60, 4, "Gloves of Bitter Service")
Item(278473, 9, 403, 60, 4, "Sky-Shorn Bracers")
Item(278394, 3, 404, 60, 4, "Drake Root Pauldrons")
Item(278477, 17, 210, 60, 4, "Sorlandris, Branch of a Thousand Shapes")
Item(280213, 11, 400, 60, 4, "Darkened Apotheosis Signet")
Item(279026, 0, 1200, 60, 4, "Corrupted Chestguard of the Harbinger")
Item(279025, 0, 1200, 60, 4, "Corrupted Chestguard of the Sentinel")
Item(279024, 0, 1200, 60, 4, "Corrupted Chestguard of the Warden")
