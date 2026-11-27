--[[
=====================================================================
   MK4 HUBX | BLOX FRUITS GEN  |  Rayfield Gen 2  |  Sem Key
---------------------------------------------------------------------
   Tema: vermelho / preto (tema customizado da Rayfield Gen 2)
   Tabs: Farm, Events, Bau, Frutas, Utilitarios

   v10: farm no fluxo dos scripts que funcionam hoje: o personagem
     FLUTUA em cima da cabeca do NPC e bate de la (CFrame replicado +
     golpe unico por metodo). Kill aura saiu do script: o Blox Fruits
     tem anti-cheat pra ela. Icone do hub em assets/mk4-icon.png
     (splash desenhada no script).
   - Auto Quest real por nivel e por mar: tabela de quests com id, index,
     mob e posicao (StartQuest usa id + index, nao o nivel), do script Axonic.
   - Bau no padrao do jogo: Chest1/2/3 (Prata/Ouro/Diamante), so baús com
     CanTouch ativo, TouchInterest, respawn por tipo e filtro de qualidade.
   - Tambem entraram: SetTeam Pirates, noclip opcional, auto detect de
     metodo de ataque e loops persistentes com auto-restart.

   Remotes usados:
     Remotes.CommF_ (StartQuest/Buso/Cousin/Attack)
     Remotes.CommE, Remotes.Chest, Remotes.Prompt, Remotes.Raids
     Modules.Net["RE/SpinGacha"], ["RE/ShopNetwork"], ["RE/GachaNetworkRE"]
     Remotes.DoRejoin, Remotes.GetBestQuestNPC, Remotes.GetFruitData

   Execucao:
     loadstring(game:HttpGet("SEU_LINK_AQUI"))()

   Golpe: UM caminho por vez, escolhido por dano real. O padrao e o remote
     RE/RegisterHit (o pacote que o CombatFramework manda quando o golpe
     acerta: o servidor valida a distancia e aplica o dano da arma). O
     auto-detect testa remote, CombatFramework, tool:Activate e CommF,
     mede a vida do NPC e trava no que tira vida. No celular nao existe
     F9, entao tudo aparece no HUD na tela: metodo, dano do ultimo golpe
     e dano total.
=====================================================================
]]

--=====================================================================
-- 0. RAYFIELD GEN 2
--=====================================================================
local rayOk, Rayfield = pcall(function()
	return loadstring(game:HttpGet("https://sirius.menu/gen2"))()
end)

if not rayOk or not Rayfield then
	return warn("[MK4 Hubx] Falha ao carregar a Rayfield Gen 2: " .. tostring(Rayfield))
end

--=====================================================================
-- 1. SERVICOS / REMOTES
--=====================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local Workspace = workspace
local LP = Players.LocalPlayer

-- Celular x PC. No celular nao existe mouse nem teclado: VirtualUser:ClickButton1,
-- mouse1click, LP:GetMouse() e hook do Mouse nao passam golpe nenhum. O que
-- funciona no mobile e a ativacao da arma (o botao de ataque da tela faz isso)
-- e o CombatFramework, que e o mesmo nos dois. O hub escolhe o caminho sozinho.
local IS_TOUCH = UserInputService.TouchEnabled and not (UserInputService.MouseEnabled and UserInputService.KeyboardEnabled)

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
local ModulesNet = ReplicatedStorage:FindFirstChild("Modules")
ModulesNet = ModulesNet and ModulesNet:FindFirstChild("Net")

local function getRemote(container, name)
	if not container then
		return nil
	end
	return container:FindFirstChild(name)
end

local REMOTES = {
	CommF = getRemote(Remotes, "CommF_"),
	CommE = getRemote(Remotes, "CommE"),
	Chest = getRemote(Remotes, "Chest"),
	Prompt = getRemote(Remotes, "Prompt"),
	Raids = getRemote(Remotes, "Raids"),
	OnTalkToNPC = getRemote(Remotes, "OnTalkToNPC"),
	GetBestQuestNPC = getRemote(Remotes, "GetBestQuestNPC"),
	GetFruitData = getRemote(Remotes, "GetFruitData"),
	DoRejoin = getRemote(Remotes, "DoRejoin"),
	SetLocalMovers = getRemote(Remotes, "SetLocalMovers"),
	BodyMover = getRemote(Remotes, "BodyMover"),
	SegmentHit = getRemote(Remotes, "SegmentHit"),
	QuestUpdate = getRemote(Remotes, "QuestUpdate"),
	SpinGacha = getRemote(ModulesNet, "RE/SpinGacha"),
	GachaNetwork = getRemote(ModulesNet, "RE/GachaNetworkRE"),
	ShopNetwork = getRemote(ModulesNet, "RE/ShopNetwork"),
	ReadPlayerData = getRemote(ModulesNet, "RF/ReadPlayerData"),
	-- O pacote que realmente tira vida quando o golpe acerta.
	RegisterHit = getRemote(ModulesNet, "RE/RegisterHit") or getRemote(Remotes, "RegisterHit"),
	RegisterAttack = getRemote(ModulesNet, "RE/RegisterAttack") or getRemote(Remotes, "RegisterAttack"),
}

-- Se o jogo mudou a pasta, procura pelo nome em qualquer canto do
-- ReplicatedStorage (uma vez, no carregamento).
for _, entry in ipairs({
	{ key = "RegisterHit", names = { "RE/RegisterHit", "RegisterHit" } },
	{ key = "RegisterAttack", names = { "RE/RegisterAttack", "RegisterAttack" } },
}) do
	if not REMOTES[entry.key] then
		for _, desc in ipairs(ReplicatedStorage:GetDescendants()) do
			local cls = desc.ClassName
			if cls == "RemoteEvent" or cls == "UnreliableRemoteEvent" then
				for _, name in ipairs(entry.names) do
					if desc.Name == name then
						REMOTES[entry.key] = desc
						break
					end
				end
			end
			if REMOTES[entry.key] then
				break
			end
		end
	end
end

if not REMOTES.CommF then
	warn("[MK4 Hubx] Remotes do Blox Fruits nao encontrados. Execute dentro do jogo.")
	return
end

--=====================================================================
-- 2. CONFIG
--=====================================================================
local Config = {
	Farm = {
		Enabled = false,
		Mode = "Mais proximo",
		Mob = "",
		Radius = 800,
		Speed = 130,
		AttackDelay = 0.15,
		FastAttack = true,
		AttackMethod = "Auto (detectar)",
		-- forma de mandar o pacote de hit que o auto-detect aprovou
		HitShape = "hum",
		CombatTweak = true,
		AttackIncrement = 4,
		HitboxMagnitude = 150,
		AutoEquip = true,
		AutoDetect = true,
		Verified = false,
		DetectTries = 0,
		-- Farm no fluxo dos scripts que funcionam hoje: flutuar em cima da
		-- cabeca do NPC. Andar/tween no HumanoidRootPart nao replica pro
		-- servidor, entao o personagem nunca chegava no NPC. Aqui ele e
		-- teleportado (CFrame replicado) pra cima da cabeca e fica
		-- flutuando la batendo com o M1 real.
		TeleportToMob = true,
		-- Studs acima da cabeca do NPC onde o personagem flutua.
		HoverHeight = 3,
		-- Velocidade do voo ate o NPC (studs por segundo). O personagem
		-- percorre o caminho flutuando; CFrame seco fazia ele "piscar".
		FlySpeed = 150,
		-- Segundos sem hits nem dano antes de testar outro ponto de ataque.
		TuneAfter = 2.5,
		-- tempo maximo batendo no mesmo mob antes de trocar de alvo
		TargetTimeout = 25,
		AutoQuest = false,
		QuestId = "BanditQuest1",
		QuestIndex = 1,
		QuestLevel = 1,
		AutoBuso = false,
		-- Anti kill: vida abaixo de AntiKillPercent (%) -> o farm larga o
		-- alvo, sobe/afasta AntiKillDistance studs e so volta depois de
		-- AntiKillCooldown segundos.
		AntiKill = true,
		AntiKillPercent = 20,
		AntiKillDistance = 20,
		AntiKillCooldown = 10,
	},
	Chest = {
		Enabled = false,
		Speed = 170,
		Delay = 0.15,
		Radius = 500,
		UseRemote = true,
		Instant = true,
		OnlyActive = true,
		Grade = "Todos",
	},
	Fruit = {
		Enabled = false,
		Speed = 140,
		Delay = 0.4,
		Notify = true,
	},
	Roll = {
		Enabled = false,
		MinBeli = 1000000,
		Wanted = {},
		Notify = true,
		Reroll = false,
	},
	Events = {},
	Misc = {
		AntiAfk = true,
		Noclip = false,
	},
}

local currentTween = nil
local busyAction = false
local warnedNoWeapon = false

-- Contadores de diagnostico (visiveis em Utilitarios > Estado do hub).
-- Fica aqui em cima porque o caminho de ataque (secao 3.5) usa o dbg.
local dbg = {
	hits = 0,
	swings = 0,
	lastHit = 0,
	reason = "",
	antiKill = "parado",
	lastPath = "",
	swingErr = "",
	damage = 0,
	lastDamage = 0,
	dmgHits = 0,
	detects = 0,
	detection = "",
	lastTarget = "",
}

--=====================================================================
-- 3. HELPERS
--=====================================================================
-- A janela da Rayfield so existe na secao 12; antes disso (warning de
-- remote faltando, etc) a notificacao cai no console.
RF_Window = nil
local function notify(title, content, icon, duration)
	if RF_Window then
		pcall(function()
			RF_Window:Notify({
				title = title,
				content = content,
				duration = duration or 5,
			})
		end)
	else
		print(("[MK4 Hubx] %s: %s"):format(tostring(title), tostring(content)))
	end
end

-- Invoke seguro em qualquer RemoteFunction
local function invokeOn(remote, ...)
	if not remote then
		return nil
	end
	local args = table.pack(...)
	local ok, result = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if ok then
		return result
	end
	return nil
end

-- Fire seguro em qualquer RemoteEvent
local function fireOn(remote, ...)
	if not remote then
		return false
	end
	local args = table.pack(...)
	local ok = pcall(function()
		remote:FireServer(table.unpack(args, 1, args.n))
	end)
	return ok
end

local function invoke(...)
	return invokeOn(REMOTES.CommF, ...)
end

local function fireRemote(...)
	return fireOn(REMOTES.CommE, ...)
end

local function getChar()
	local char = LP.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum then
		return char, hrp, hum
	end
	return nil
end

local function getHRP()
	local _, hrp = getChar()
	return hrp
end

local function getStat(name)
	local data = LP:FindFirstChild("Data")
	local value = data and data:FindFirstChild(name)
	if value then
		return value.Value
	end
	local stats = LP:FindFirstChild("leaderstats")
	local ls = stats and stats:FindFirstChild(name)
	return ls and ls.Value or nil
end

local function getBeli()
	return getStat("Beli") or 0
end

local function moveTo(position, speed)
	local hrp = getHRP()
	if not hrp then
		return false
	end
	if currentTween then
		pcall(function()
			currentTween:Cancel()
		end)
		currentTween = nil
	end
	local distance = (hrp.Position - position).Magnitude
	if distance < 6 then
		return true
	end
	local duration = math.clamp(distance / math.max(speed or 100, 1), 0.05, 5)
	local tweenOk, tween = pcall(function()
		return TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = CFrame.new(position) })
	end)
	if not tweenOk or not tween then
		return false
	end
	currentTween = tween
	pcall(function()
		tween:Play()
	end)
	local finished = false
	local conn = tween.Completed:Connect(function()
		finished = true
	end)
	local timeout = os.clock() + duration + 0.5
	while not finished and os.clock() < timeout do
		task.wait()
	end
	pcall(function()
		conn:Disconnect()
	end)
	currentTween = nil
	local newHRP = getHRP()
	if newHRP then
		newHRP.CFrame = CFrame.new(position)
	end
	return true
end

local function getWeapon()
	local char = LP.Character
	if not char then
		return nil
	end
	return char:FindFirstChildOfClass("Tool")
end

-- ---------------- COMBATE ----------------
-- tool:Activate() sozinho nao registra hit no Blox Fruits: quem manda no
-- ataque e o CombatFramework (PlayerScripts). Alem de ativar a arma,
-- mexemos no activeController e mandamos clique virtual.
local combatController = nil
local lastCombatLookup = 0
local gcScanAt = 0

-- Um controller do CombatFramework tem sempre a funcao attack + os campos do
-- golpe (increment/hitboxMagnitude/attacking). Sem esse filtro a busca no
-- getgc acha qualquer tabela com "attack" e o golpe nunca sai.
local function isController(t)
	if type(t) ~= "table" then
		return false
	end
	local ok, attack = pcall(function()
		return t.attack
	end)
	if not ok or type(attack) ~= "function" then
		return false
	end
	local okField, hasField = pcall(function()
		return t.hitboxMagnitude ~= nil or t.increment ~= nil
			or t.timeToNextAttack ~= nil or t.attacking ~= nil
	end)
	return okField and hasField == true
end

-- Procura o controller no lib do combate e nas tabelas vizinhas (o lib as
-- vezes guarda o controller em activeController, as vezes num Controller).
local function findController(root, deep)
	if type(root) ~= "table" then
		return nil
	end
	local okActive, active = pcall(function()
		return root.activeController
	end)
	if okActive and isController(active) then
		return active
	end
	if isController(root) then
		return root
	end
	if not deep then
		return nil
	end
	local seen = {}
	local queue = { root }
	for _ = 1, 80 do
		if #queue == 0 then
			break
		end
		local item = table.remove(queue, 1)
		if type(item) == "table" and not seen[item] then
			seen[item] = true
			for _, value in pairs(item) do
				if type(value) == "table" and not seen[value] then
					local okValue, inner = pcall(function()
						return value.activeController
					end)
					if okValue and isController(inner) then
						return inner
					end
					if isController(value) then
						return value
					end
					queue[#queue + 1] = value
				end
			end
		end
	end
	return nil
end

local function getCombatController()
	-- so vale se ainda tem a funcao attack: depois do respawn o controller
	-- antigo fica morto e o farm parava de bater sem avisar
	if isController(combatController) then
		return combatController
	end
	combatController = nil
	if (os.clock() - lastCombatLookup) < 1 then
		return nil
	end
	lastCombatLookup = os.clock()
	-- 1) Caminho dos hubs abertos:
	--    getupvalues(require(PlayerScripts.CombatFramework))[2].activeController
	do
		local ok, found = pcall(function()
			local scripts = LP:FindFirstChild("PlayerScripts")
			local module = scripts and scripts:FindFirstChild("CombatFramework")
			if not module then
				module = ReplicatedStorage:FindFirstChild("CombatFramework")
			end
			if not module or not module:IsA("ModuleScript") then
				return nil
			end
			local required = require(module)
			if type(required) == "table" then
				return findController(required, true)
			end
			if type(required) ~= "function" or not debug then
				return nil
			end
			-- modulo que devolve funcao: o lib mora nas upvalues
			local foundUp
			local index = 1
			while index <= 30 do
				local upOk, name, value = pcall(debug.getupvalue, required, index)
				if not upOk or not name then
					break
				end
				local hit = findController(value, true)
				if hit then
					foundUp = hit
					break
				end
				index = index + 1
			end
			return foundUp
		end)
		if ok and found then
			combatController = found
			return found
		end
	end
	-- 2) getreg (alguns executores nao tem getfenv/getupvalues)
	if getreg and getfenv and debug and debug.getupvalues then
		local ok, found = pcall(function()
			for _, fn in pairs(getreg()) do
				if type(fn) == "function" then
					local envOk, env = pcall(getfenv, fn)
					if envOk and type(env) == "table" and env.script and env.script.Name == "CombatFramework" then
						for _, up in pairs(debug.getupvalues(fn)) do
							local hit = findController(up, true)
							if hit then
								return hit
							end
						end
					end
				end
			end
			return nil
		end)
		if ok and found then
			combatController = found
			return found
		end
	end
	-- 3) getgc: varre as tabelas vivas atras do controller. E o que salva
	--    quando o executor nao deixa dar require no CombatFramework.
	if getgc and (os.clock() - gcScanAt) > 30 then
		gcScanAt = os.clock()
		local ok, found = pcall(function()
			for _, value in pairs(getgc(true)) do
				if isController(value) then
					return value
				end
			end
			return nil
		end)
		if ok and found then
			combatController = found
			return found
		end
	end
	return nil
end

local function boostCombat()
	if not Config.Farm.CombatTweak then
		return
	end
	local controller = getCombatController()
	if not controller then
		return
	end
	pcall(function()
		controller.timeToNextAttack = -(math.huge ^ math.huge ^ math.huge)
		controller.attacking = false
		controller.increment = Config.Farm.AttackIncrement
		controller.blocking = false
		controller.hitboxMagnitude = Config.Farm.HitboxMagnitude
		controller.focusStart = 0
		if controller.humanoid then
			controller.humanoid.AutoRotate = true
		end
	end)
end

-- Lista de estilos de luta do script Axonic. O cliente so manda o pacote
-- de dano do M1 com uma melee/fighting style equipada; arma de fogo,
-- fruta ou nada equipado = golpe ignorado.
local MELEE_STYLES = {
	["combat"] = true, ["dark step"] = true, ["black leg"] = true,
	["electric"] = true, ["water kung fu"] = true, ["dragon breath"] = true,
	["superhuman"] = true, ["death step"] = true, ["sharkman karate"] = true,
	["electric claw"] = true, ["dragon talon"] = true, ["godhuman"] = true,
	["sanguine art"] = true,
}

local function isMelee(tool)
	if not tool or not tool:IsA("Tool") then
		return false
	end
	if MELEE_STYLES[tool.Name:lower()] then
		return true
	end
	local category = ""
	pcall(function()
		category = tostring(tool:GetAttribute("WeaponType") or tool.ToolTip or "")
	end)
	category = category:lower()
	return category == "melee" or category == "fighting style"
end

local function equippedMelee()
	local char = LP.Character
	if not char then
		return nil
	end
	-- varre todas as Tools do personagem: as vezes sobra arma antiga junto
	for _, item in ipairs(char:GetChildren()) do
		if isMelee(item) then
			return item
		end
	end
	return nil
end

local lastEquipTry = 0
-- force = ignora o toggle (o farm precisa da melee equipada pra dar dano)
local function ensureWeapon(force)
	if not (Config.Farm.AutoEquip or force) then
		return nil
	end
	local current = equippedMelee()
	if current then
		return current
	end
	if not force and (os.clock() - lastEquipTry) < 0.5 then
		return nil
	end
	lastEquipTry = os.clock()
	local _, _, hum = getChar()
	local backpack = LP:FindFirstChildOfClass("Backpack")
	if not hum or not backpack then
		return nil
	end
	local choice
	for _, item in ipairs(backpack:GetChildren()) do
		if isMelee(item) then
			choice = item
			if item.Name:lower() == "combat" then
				break
			end
		end
	end
	if not choice then
		return nil
	end
	pcall(function()
		hum:EquipTool(choice)
	end)
	return choice
end

local function facePosition(position)
	local hrp = getHRP()
	if not hrp or not position then
		return
	end
	pcall(function()
		hrp.CFrame = CFrame.new(hrp.Position, Vector3.new(position.X, hrp.Position.Y, position.Z))
	end)
end

-- No celular o AutoRotate puxa o personagem pra direcao da camera, entao
-- alem de girar o HRP a camera tambem olha pro NPC na hora do golpe.
local function faceCamera(position)
	if not IS_TOUCH or not position then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	pcall(function()
		local from = camera.CFrame.Position
		local to = Vector3.new(position.X, position.Y, position.Z)
		if (to - from).Magnitude > 1 then
			camera.CFrame = CFrame.lookAt(from, to)
		end
	end)
end

-- swingReal e definido na secao 5.0 (depende do CombatFramework); aqui
-- so declaramos pra poder usar no performSwing
local swingReal

-- =====================================================================
-- GOLPE: UM caminho por vez. Nada de empilhar clique + controller +
-- remote no mesmo golpe: performSwing dispara exatamente o metodo
-- escolhido, e o auto-detect mede a vida do NPC pra decidir qual e.
--   Remote RE/RegisterHit -> pacote que o CombatFramework manda quando o
--                            golpe acerta (o servidor valida a distancia
--                            e aplica o dano da arma equipada)
--   CombatFramework       -> activeController:attack()
--   Tool:Activate         -> o mesmo que o botao de ataque da tela
--   CommF Attack          -> remote CommF_
-- =====================================================================
local METHOD_AUTO = "Auto (detectar)"
local METHOD_REMOTE = "Remote RE/RegisterHit"
local METHOD_CONTROLLER = "CombatFramework"
local METHOD_TOOL = "Tool:Activate"
local METHOD_COMMF = "CommF Attack"

-- Formas de mandar o pacote de hit (o Blox mudou a assinatura algumas
-- vezes). O auto-detect testa todas e guarda a que tira vida.
local HIT_SHAPES = {
	{ id = "hum", label = "humanoide", send = function(remote, target, part)
		return fireOn(remote, target.Humanoid)
	end },
	{ id = "hum_part", label = "humanoide + parte", send = function(remote, target, part)
		return fireOn(remote, target.Humanoid, part)
	end },
	{ id = "hum_list", label = "humanoide + lista", send = function(remote, target, part)
		return fireOn(remote, target.Humanoid, { part })
	end },
	{ id = "part", label = "parte", send = function(remote, target, part)
		return fireOn(remote, part)
	end },
	{ id = "part_list", label = "parte + lista", send = function(remote, target, part)
		return fireOn(remote, part, { part })
	end },
}

local function hitShape(id)
	for _, shape in ipairs(HIT_SHAPES) do
		if shape.id == id then
			return shape
		end
	end
	return HIT_SHAPES[1]
end

-- Etiqueta do metodo em uso, pro HUD (celular nao tem F9).
local function methodLabel()
	local label = Config.Farm.AttackMethod or METHOD_AUTO
	if label == METHOD_AUTO then
		label = METHOD_REMOTE
	end
	if label == METHOD_REMOTE then
		return ("%s [%s]"):format(label, hitShape(Config.Farm.HitShape).label)
	end
	return label
end

local function currentTool()
	return equippedMelee() or ensureWeapon(true)
end

local function targetPart(target)
	if not target then
		return nil
	end
	local model = target.Model
	if model then
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if root then
			return root
		end
	end
	return target.Root
end

local function swingRemote(target)
	local remote = REMOTES.RegisterHit
	if not remote then
		dbg.swingErr = "remote de hit nao existe neste jogo"
		return false
	end
	if not target or not target.Humanoid then
		dbg.swingErr = "sem NPC pra mandar o hit"
		return false
	end
	local part = target.Root or (target.Model and target.Model:FindFirstChild("HumanoidRootPart"))
	if not part then
		dbg.swingErr = "NPC sem parte pra mandar"
		return false
	end
	-- RegisterAttack abre o golpe no servidor, como o cliente faz antes
	-- de mandar o hit. Sem ele alguns mobs ignoram o pacote.
	fireOn(REMOTES.RegisterAttack, 0.5, math.max(Config.Farm.AttackIncrement or 1, 1))
	local shape = hitShape(Config.Farm.HitShape)
	local ok = shape.send(remote, target, part)
	dbg.lastPath = "remote: " .. shape.label
	dbg.swingErr = ok and "" or "remote recusou o FireServer"
	return ok
end

local function swingTool()
	local tool = currentTool()
	if not tool then
		dbg.swingErr = "sem arma equipada"
		return false
	end
	local ok = pcall(function()
		tool:Activate()
	end)
	dbg.lastPath = "tool:Activate"
	dbg.swingErr = ok and "" or "tool:Activate falhou"
	return ok
end

local function swingCommF()
	if not REMOTES.CommF then
		dbg.swingErr = "remote CommF ausente"
		return false
	end
	invoke("Attack")
	dbg.lastPath = "CommF Attack"
	dbg.swingErr = ""
	return true
end

-- UM golpe com o metodo pedido (nil = o do config). Mira a cabeca do NPC
-- antes: o hitbox nasce na frente do personagem.
local function performSwing(method, shapeId, target)
	local part = targetPart(target)
	if part then
		facePosition(part.Position)
		faceCamera(part.Position)
	end
	ensureWeapon()
	boostCombat()
	if shapeId then
		Config.Farm.HitShape = shapeId
	end
	local label = method or Config.Farm.AttackMethod or METHOD_AUTO
	if label == METHOD_AUTO then
		label = METHOD_REMOTE
	end
	local ok
	if label == METHOD_CONTROLLER then
		ok = swingReal ~= nil and swingReal() or false
		if not ok and dbg.swingErr == "" then
			dbg.swingErr = "CombatFramework indisponivel"
		end
	elseif label == METHOD_TOOL then
		ok = swingTool()
	elseif label == METHOD_COMMF then
		ok = swingCommF()
	else
		ok = swingRemote(target)
	end
	if ok then
		dbg.swings = dbg.swings + 1
	end
	return ok and true or false
end

-- golpe do farm/teste: sempre o metodo do config
local function swingNow(target)
	return performSwing(nil, nil, target)
end

-- =====================================================================
-- HUD NA TELA: no celular nao da pra abrir o F9, entao metodo e dano
-- ficam sempre visiveis em cima da tela.
-- =====================================================================
local HUD = { gui = nil, label = nil }

local function buildHud()
	if HUD.gui and HUD.gui.Parent then
		return true
	end
	local parent = LP:FindFirstChildOfClass("PlayerGui")
	if not parent then
		return false
	end
	local ok = pcall(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "MK4HubxHud"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 50

		local frame = Instance.new("Frame")
		frame.Name = "Painel"
		frame.Size = UDim2.new(0, 340, 0, 78)
		frame.Position = UDim2.new(0.5, -170, 0, 6)
		frame.BackgroundColor3 = Color3.fromRGB(14, 0, 0)
		frame.BackgroundTransparency = 0.2
		frame.BorderSizePixel = 0
		frame.Parent = gui

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(200, 30, 40)
		stroke.Thickness = 1
		stroke.Parent = frame

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, -16, 0, 16)
		title.Position = UDim2.new(0, 8, 0, 3)
		title.Font = Enum.Font.Code
		title.TextSize = 12
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = Color3.fromRGB(255, 70, 80)
		title.Text = "MK4 HUBX | golpe"
		title.Parent = frame

		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -16, 0, 56)
		label.Position = UDim2.new(0, 8, 0, 20)
		label.Font = Enum.Font.Code
		label.TextSize = 12
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextColor3 = Color3.fromRGB(240, 240, 240)
		label.TextWrapped = true
		label.Text = "carregando..."
		label.Parent = frame

		gui.Parent = parent
		HUD.gui, HUD.label = gui, label
	end)
	return ok and HUD.gui ~= nil
end

local function hudRefresh()
	if not (HUD.gui and HUD.gui.Parent and HUD.label) then
		return
	end
	local tool = equippedMelee()
	local status = dbg.detection
	if status == "" then
		if Config.Farm.Enabled then
			status = dbg.reason ~= "" and dbg.reason or "procurando alvo"
		else
			status = dbg.reason ~= "" and dbg.reason or "farm desligado"
		end
	end
	HUD.label.Text = table.concat({
		("farm: %s | arma: %s"):format(Config.Farm.Enabled and "ON" or "off", tool and tool.Name or "NENHUMA"),
		("metodo: %s"):format(methodLabel()),
		("dano: ultimo -%d | total -%d | golpes %d (com dano %d)"):format(
			math.floor(dbg.lastDamage or 0), math.floor(dbg.damage or 0), dbg.swings or 0, dbg.dmgHits or 0
		),
		("alvo: %s | %s"):format(dbg.lastTarget ~= "" and dbg.lastTarget or "-", status),
	}, "\n")
end

task.spawn(function()
	while true do
		task.wait(0.4)
		if HUD.gui then
			pcall(hudRefresh)
		end
	end
end)

-- ProximityPrompt: usa o remote Remotes.Prompt quando existir, com
-- fallback para InputHoldBegin/End e ClickDetector.
local function interact(instance)
	for _, desc in ipairs(instance:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			local hold = desc.HoldDuration or 0
			if REMOTES.Prompt then
				fireOn(REMOTES.Prompt, desc)
			end
			pcall(function()
				desc:InputHoldBegin()
			end)
			task.wait(hold + 0.15)
			pcall(function()
				desc:InputHoldEnd()
			end)
			return true
		end
	end
	for _, desc in ipairs(instance:GetDescendants()) do
		if desc:IsA("ClickDetector") then
			pcall(function()
				fireclickdetector(desc)
			end)
			return true
		end
	end
	return false
end

--=====================================================================
-- 4. LEITURA DO MUNDO
--=====================================================================
local mobCache = nil
local mobCacheTime = 0
-- Mobs que ficaram 20s sem tomar dano (alvo recusado pelo servidor).
-- O farm pula esses por um tempo pra nao grudar num alvo inutil.
local farmBad = {}

-- NPCs com interacao (lojas, quest givers, barcos) nunca entram no magnet
local NON_ATTACKABLE = {
	"dealer", "quest", "giver", "cousin", "shop", "seller", "merchant", "store",
	"teacher", "trainer", "haki", "boat", "shipwright", "spawn", "portal", "npc",
	"dialog", "sign", "barrel", "chest", "stand",
}

local function isAttackable(model)
	local myChar = LP.Character
	if not model:IsA("Model") then
		return false
	end
	if myChar and (model == myChar or model:IsDescendantOf(myChar)) then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then
		return false
	end
	-- Tudo que esta em Workspace.Enemies e mob de farm, aceita direto
	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	if enemiesFolder and model:IsDescendantOf(enemiesFolder) then
		return true
	end
	-- Fora da pasta Enemies: ignora NPC interativo / ancorado
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("ProximityPrompt") or desc:IsA("ClickDetector") or desc:IsA("Dialog") then
			return false
		end
	end
	local lower = model.Name:lower()
	for _, blocked in ipairs(NON_ATTACKABLE) do
		if lower:find(blocked, 1, true) then
			return false
		end
	end
	if hrp.Anchored then
		return false
	end
	return true
end

local function collectMobs(force)
	if not force and mobCache and (os.clock() - mobCacheTime) < 0.2 then
		return mobCache
	end
	local list = {}
	local seen = {}

	local function add(model)
		if seen[model] or model == LP.Character then
			return
		end
		if not isAttackable(model) then
			return
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		local hrp = model:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hum.Health > 0 then
			seen[model] = true
			list[#list + 1] = { Model = model, Humanoid = hum, Root = hrp, Name = model.Name }
		end
	end

	local enemies = Workspace:FindFirstChild("Enemies")
	if enemies then
		for _, mob in ipairs(enemies:GetChildren()) do
			add(mob)
		end
	end

	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("Model") then
			add(child)
		elseif child:IsA("Folder") and child.Name ~= "Map" and child.Name ~= "Effects" then
			for _, mob in ipairs(child:GetChildren()) do
				if mob:IsA("Model") then
					add(mob)
				end
			end
		end
	end

	mobCache = list
	mobCacheTime = os.clock()
	return list
end

local function nearestMob(radius, filterName)
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local best, bestDistance = nil, radius or 300
	for _, mob in ipairs(collectMobs()) do
		local badAt = farmBad[mob.Model]
		local match = not (badAt and (os.clock() - badAt) < 20)
		if filterName and filterName ~= "" then
			local f = filterName:lower()
			local name = mob.Name:lower()
			-- o jogo nomeia os mobs "Bandit" / "Bandit [12]" / "Bandit2"
			local nameOk = name == f or name:sub(1, #f + 1) == f .. " " or name:sub(1, #f) == f and tonumber(name:sub(#f + 1)) ~= nil
			match = match and nameOk
		end
		if match then
			local distance = (mob.Root.Position - hrp.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = mob, distance
			end
		end
	end
	return best
end

local chestCache = {}
local lastChestScan = 0
local chestCooldown = {}
local fruitCooldown = {}

-- Evita repetir o mesmo bau/fruta sem parar (spam de remote)
local function onCooldown(map, instance, seconds)
	local last = map[instance]
	return last ~= nil and (os.clock() - last) < (seconds or 8)
end

local function isChestName(name)
	local lower = name:lower()
	return lower == "chest" or lower == "chest2" or lower == "chest3"
		or lower:find("chest", 1, true) ~= nil
		or lower:find("treasure", 1, true) ~= nil
		or lower:find("bau", 1, true) ~= nil
end

-- Tipos de bau do jogo (do script Chest Farmer): Chest1 Prata,
-- Chest2 Ouro, Chest3 Diamante, cada um com seu respawn.
local CHEST_GRADES = {
	Chest1 = { label = "Prata", respawn = 180 },
	Chest2 = { label = "Ouro", respawn = 360 },
	Chest3 = { label = "Diamante", respawn = 720 },
}

local function chestGradeOf(name)
	for key, data in pairs(CHEST_GRADES) do
		if name:find(key, 1, true) then
			return data.label, data.respawn
		end
	end
	return "Comum", 180
end

-- Bau real do Blox Fruits: Part/Model "Chest" com TouchInterest (ou
-- prompt) dentro de workspace.Map. Sem isso e so decoracao do mapa.
local function chestIsReal(instance)
	return instance:FindFirstChild("TouchInterest") ~= nil
		or instance:FindFirstChild("TouchTransmitter") ~= nil
		or instance:FindFirstChildOfClass("ProximityPrompt") ~= nil
		or instance:FindFirstChildOfClass("ClickDetector") ~= nil
end

local function scanChests()
	local found = {}
	local seen = {}

	local function consider(desc)
		if seen[desc] or not isChestName(desc.Name) then
			return
		end
		if not (desc:IsA("Model") or desc:IsA("BasePart")) then
			return
		end
		local part = desc:IsA("BasePart") and desc
			or desc.PrimaryPart
			or desc:FindFirstChildWhichIsA("BasePart")
		if not part then
			return
		end
		seen[desc] = true
		-- CanTouch e a fonte de verdade: baú ja coletado fica com
		-- CanTouch = false e nao deve ser tentado de novo
		local active = true
		pcall(function()
			if part.CanTouch ~= nil then
				active = part.CanTouch
			end
		end)
		local grade, respawn = chestGradeOf(desc.Name)
		found[#found + 1] = {
			Instance = desc,
			Part = part,
			Real = chestIsReal(desc) or chestIsReal(part),
			Active = active,
			Grade = grade,
			Respawn = respawn,
		}
	end

	local function scan(root)
		local ok, descendants = pcall(function()
			return root:GetDescendants()
		end)
		if not ok then
			return
		end
		for _, desc in ipairs(descendants) do
			consider(desc)
		end
	end

	local map = Workspace:FindFirstChild("Map")
	if map then
		scan(map)
	end
	for _, child in ipairs(Workspace:GetChildren()) do
		if child ~= map and child ~= LP.Character then
			if (child:IsA("Folder") or child:IsA("Model"))
				and child.Name ~= "Characters"
				and child.Name ~= "Enemies"
				and child.Name ~= "Effects" then
				scan(child)
			else
				consider(child)
			end
		end
	end

	table.sort(found, function(a, b)
		return a.Real and not b.Real
	end)
	return found
end

local function refreshChests(force)
	if not force and os.clock() - lastChestScan < 5 then
		return
	end
	lastChestScan = os.clock()
	chestCache = scanChests()
end

local function nearestChest(radius)
	refreshChests(false)
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local best, bestDistance = nil, radius or 400
	local anyReal = false
	for _, entry in ipairs(chestCache) do
		if entry.Real then
			anyReal = true
			break
		end
	end
	for _, entry in ipairs(chestCache) do
		local part = entry.Part
		local gradeOk = Config.Chest.Grade == "Todos" or entry.Grade == Config.Chest.Grade
		local activeOk = (not Config.Chest.OnlyActive) or entry.Active ~= false
		if part and part.Parent and part:IsDescendantOf(Workspace)
			and not onCooldown(chestCooldown, entry.Instance, 8)
			and (entry.Real or not anyReal)
			and gradeOk and activeOk then
			local distance = (part.Position - hrp.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = entry, distance
			end
		end
	end
	return best
end

local function isFruit(instance)
	if instance:IsDescendantOf(LP.Character) then
		return false
	end
	local parent = instance.Parent
	if parent and (parent:IsA("Backpack") or parent:IsA("Player")) then
		return false
	end
	if not (instance:IsA("Tool") or instance:IsA("Model")) then
		return false
	end
	local name = instance.Name
	local parentName = parent and parent.Name:lower() or ""
	if parentName:find("fruit", 1, true) or parentName:find("fruta", 1, true) then
		return true
	end
	if name:find("%-") and #name >= 5 and instance:FindFirstChild("Handle") then
		return true
	end
	return false
end

local function scanFruits()
	local fruits = {}
	local function add(instance)
		if isFruit(instance) then
			local handle = instance:FindFirstChild("Handle")
				or instance.PrimaryPart
				or instance:FindFirstChildWhichIsA("BasePart")
			if handle then
				fruits[#fruits + 1] = { Instance = instance, Part = handle }
			end
		end
	end
	for _, child in ipairs(Workspace:GetChildren()) do
		add(child)
		if child:IsA("Folder") and child.Name:lower():find("fruit", 1, true) then
			for _, sub in ipairs(child:GetChildren()) do
				add(sub)
			end
		end
	end
	return fruits
end

local function nearestFruit()
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, fruit in ipairs(scanFruits()) do
		local part = fruit.Part
		if part and part.Parent and not onCooldown(fruitCooldown, fruit.Instance, 8) then
			local distance = (part.Position - hrp.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = fruit, distance
			end
		end
	end
	return best
end

--=====================================================================
-- 5. COMBATE (GOLPE REAL)
--=====================================================================

--=====================================================================
-- 5.0 PACOTES REAIS DO GOLPE
--=====================================================================
-- O que o cliente manda quando voce bate de verdade (dump de 17/11):
--   Tool.EquipEvent:FireServer(true)
--   RE/RegisterAttack:FireServer(0.5, 1..4)      -- golpe + combo
--   Tool.RemoteEvent:FireServer(true) -> (Vector3) -> (false)
--   RE/RegisterHit:FireServer(hit)               -- o pacote que da dano
--   ReplicatedStorage.Util.<id>:FireServer(...)  -- pacote interno do jogo
-- O hub nao inventa dano: equipa a melee, mira o NPC e manda o
-- RegisterHit; quem valida a distancia e aplica o dano e o servidor.
local hitHookOk = nil

-- Golpe pelo CombatFramework do cliente (o caminho antigo, mantido como
-- opcao do auto-detect porque em alguns executores o remote nao passa):
--   getupvalues(require(PlayerScripts.CombatFramework))[2].activeController:attack()
-- Os hubs abertos atuais (FastAttack, Avka24, HarashimaX) batem assim.
-- Zera o cooldown do golpe antes de atacar. Sem isso o controller recusa
-- o attack() em sequencia (ficava em cima do NPC e nao dava nenhum hit).
local function prepController(controller)
	if not isController(controller) then
		return
	end
	pcall(function()
		controller.timeToNextAttack = 0
		controller.attacking = false
		controller.blocking = false
		controller.focusStart = 0
		controller.increment = Config.Farm.AttackIncrement
		controller.hitboxMagnitude = Config.Farm.HitboxMagnitude
		if controller.humanoid then
			controller.humanoid.AutoRotate = true
		end
	end)
end

swingReal = function()
	local controller = getCombatController()
	if not controller then
		dbg.swingErr = "CombatFramework nao achado"
		return false
	end
	prepController(controller)
	local ok = pcall(function()
		controller:attack()
	end)
	if not ok then
		-- alguns executores entregam o controller como tabela solta: tenta
		-- chamar a funcao direto antes de desistir
		ok = pcall(function()
			controller.attack(controller)
		end)
	end
	if ok then
		dbg.lastPath = "CombatFramework"
		dbg.swingErr = ""
	else
		-- controller morto/inacessivel: limpa o cache pra achar outro
		dbg.swingErr = "attack() recusado"
		combatController = nil
		lastCombatLookup = os.clock()
	end
	return ok
end

-- Conta os hits REAIS que o cliente manda depois do golpe (o pacote mora em
-- ReplicatedStorage.Util.<id>). Se dbg.hits sobe, o dano saiu; se fica
-- parado, o golpe nao chegou a ser validado pelo jogo.
local function installHitHook()
	if hitHookOk ~= nil then
		return hitHookOk
	end
	if not hookmetamethod or not getnamecallmethod then
		hitHookOk = false
		return false
	end
	local ok = pcall(function()
		local wrap = newcclosure or function(fn)
			return fn
		end
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", wrap(function(self, ...)
			if getnamecallmethod() == "FireServer" then
				local nameOk, isHitRemote = pcall(function()
					local parent = self.Parent
					return parent ~= nil and parent.Name == "Util"
				end)
				if nameOk and isHitRemote then
					for _, arg in ipairs({ ... }) do
						if typeof(arg) == "Instance" then
							dbg.hits = dbg.hits + 1
							dbg.lastHit = os.clock()
							break
						end
					end
				end
			end
			return oldNamecall(self, ...)
		end))
	end)
	hitHookOk = ok
	return ok
end

-- NPC vivo mais perto dentro de um raio
local function nearestLivingMob(limit)
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local best, bestDistance = nil, limit or Config.Farm.HitboxMagnitude or 60
	for _, mob in ipairs(collectMobs()) do
		if mob.Humanoid.Health > 0 then
			local distance = (mob.Root.Position - hrp.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = mob, distance
			end
		end
	end
	return best
end

-- ---------------------------------------------------------------
-- AUTO-DETECT: testa cada caminho e trava no que REALMENTE tira vida.
-- A prova e a vida do NPC caindo, nao o codigo rodar sem erro.
-- ---------------------------------------------------------------
local CANDIDATES = {
	{ method = METHOD_REMOTE, shape = "hum", label = "remote: humanoide" },
	{ method = METHOD_REMOTE, shape = "hum_part", label = "remote: humanoide + parte" },
	{ method = METHOD_REMOTE, shape = "hum_list", label = "remote: humanoide + lista" },
	{ method = METHOD_REMOTE, shape = "part", label = "remote: parte" },
	{ method = METHOD_REMOTE, shape = "part_list", label = "remote: parte + lista" },
	{ method = METHOD_CONTROLLER, label = "CombatFramework" },
	{ method = METHOD_TOOL, label = "tool:Activate" },
	{ method = METHOD_COMMF, label = "CommF Attack" },
}

local function aliveMob(prefer, limit)
	if prefer and prefer.Model and prefer.Model.Parent and prefer.Humanoid and prefer.Humanoid.Health > 0 then
		return prefer
	end
	return nearestLivingMob(limit or Config.Farm.HitboxMagnitude or 60) or nearestMob(Config.Farm.Radius)
end

local function measureMethod(candidate, mob, tries)
	local total, swung, killed = 0, 0, false
	for _ = 1, tries do
		mob = aliveMob(mob)
		if not mob then
			break
		end
		local hum = mob.Humanoid
		local before = hum.Health
		performSwing(candidate.method, candidate.shape, mob)
		swung = swung + 1
		task.wait(math.max(Config.Farm.AttackDelay or 0.15, 0.2))
		local ok, after = pcall(function()
			return hum.Health
		end)
		if ok and type(after) == "number" then
			total = total + math.max(0, before - after)
		end
		if not mob.Model.Parent or hum.Health <= 0 then
			killed = true
			break
		end
	end
	return total, swung, killed
end

local function detectBestMethod(prefer)
	local startMob = aliveMob(prefer)
	if not startMob then
		dbg.detection = "sem NPC perto"
		notify("Combate", "Nenhum NPC vivo por perto para detectar o golpe. Chegue num mob e tente de novo.", "alert-triangle", 7)
		return nil
	end
	buildHud()
	dbg.detects = (dbg.detects or 0) + 1
	Config.Farm.DetectTries = (Config.Farm.DetectTries or 0) + 1
	local best, bestDamage, bestKilled
	print("[MK4 Hubx] ---- detectando metodo de golpe ----")
	for index, candidate in ipairs(CANDIDATES) do
		local mob = aliveMob(startMob) or aliveMob(nil)
		if not mob then
			break
		end
		dbg.detection = ("testando %d/%d: %s"):format(index, #CANDIDATES, candidate.label)
		local damage, swung, killed = measureMethod(candidate, mob, 5)
		print(("[MK4 Hubx] %s -> dano %.0f em %d golpes"):format(candidate.label, damage, swung))
		if damage > 0 and (not bestDamage or damage >= bestDamage or killed) then
			best, bestDamage, bestKilled = candidate, damage, killed
		end
		if killed then
			break
		end
	end
	if not best then
		dbg.detection = "nenhum metodo tirou vida"
		Config.Farm.Verified = false
		notify("Combate", "Nenhum metodo tirou vida. Equipe uma melee (espada/estilo de luta) e teste de novo.", "alert-triangle", 8)
		return nil
	end
	Config.Farm.AttackMethod = best.method
	if best.shape then
		Config.Farm.HitShape = best.shape
	end
	Config.Farm.Verified = true
	dbg.detection = ("melhor: %s (dano -%.0f%s)"):format(best.label, bestDamage, bestKilled and ", matou" or "")
	print(("[MK4 Hubx] melhor metodo: %s | dano medido %.0f | caminho %s")
		:format(best.label, bestDamage, dbg.lastPath))
	notify("Combate", ("Metodo que da dano: %s (dano -%.0f)"):format(best.label, bestDamage), "check", 10)
	return best.method
end

-- TESTE DE GOLPE: dispara 8 vezes o metodo atual no NPC mais perto e
-- mostra no HUD (e no console) quanto de vida o NPC perdeu em cada golpe.
local function damageProbe()
	buildHud()
	installHitHook()
	local mob = aliveMob(nil)
	if not mob then
		notify("Golpe", "Nenhum NPC vivo por perto. Va ate um mob e teste de novo.", "alert-triangle", 7)
		return false
	end
	local tool = currentTool()
	local hpStart = mob.Humanoid.Health
	local total, comDano = 0, 0
	print("[MK4 Hubx] ---- teste de golpe ----")
	print(("[MK4 Hubx] metodo: %s | arma: %s | remote de hit: %s"):format(
		methodLabel(), tool and tool.Name or "NENHUMA", tostring(REMOTES.RegisterHit ~= nil)
	))
	for i = 1, 8 do
		mob = aliveMob(mob) or aliveMob(nil)
		if not mob then
			print("[MK4 Hubx] NPC morreu no meio do teste (bom sinal).")
			break
		end
		local before = mob.Humanoid.Health
		swingNow(mob)
		task.wait(0.2)
		local after = before
		pcall(function()
			after = mob.Humanoid.Health
		end)
		local lost = math.max(0, before - after)
		total = total + lost
		if lost > 0 then
			comDano = comDano + 1
			dbg.dmgHits = dbg.dmgHits + 1
		end
		dbg.damage = dbg.damage + lost
		dbg.lastDamage = lost
		dbg.detection = ("golpe %d: -%.0f (%s)"):format(i, lost, dbg.lastPath)
		print(("[MK4 Hubx] golpe %d -> caminho: %s | %s -%.0f vida%s"):format(
			i, dbg.lastPath ~= "" and dbg.lastPath or methodLabel(), mob.Name, lost,
			dbg.swingErr ~= "" and (" | erro: " .. dbg.swingErr) or ""
		))
	end
	pcall(function()
		if mob.Humanoid.Health > 0 then
			print(("[MK4 Hubx] NPC %s: %.0f -> %.0f (dano total %.0f)"):format(mob.Name, hpStart, mob.Humanoid.Health, total))
		end
	end)
	print(("[MK4 Hubx] resultado: %s | golpes com dano %d/8 | dano total %.0f | hits do cliente %d"):format(
		total > 0 and "FUNCIONOU" or "NAO TIROU VIDA", comDano, total, dbg.hits
	))
	notify("Golpe", ("%s: dano -%.0f em %d/8 golpes"):format(total > 0 and "funcionou" or "nao tirou vida", total, comDano),
		total > 0 and "check" or "alert-triangle", 10)
	return total > 0
end

-- Fluxo do farm (confirmado in-game e igual aos scripts que funcionam
-- hoje): o personagem FLUTUA ate o NPC, para em cima da cabeca dele e
-- bate de la. A posicao vai por CFrame (o HRP e network owner, entao o
-- servidor aceita) e o golpe e o M1 real do CombatFramework.
local function mobTopPosition(mob)
	if not mob or not mob.Model or not mob.Root then
		return nil
	end
	local head = mob.Model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		-- topo da cabeca (nao o centro dela): com o centro o personagem
		-- ficava na altura dos olhos do NPC, nao flutuando em cima
		return head.Position + Vector3.new(0, head.Size.Y * 0.5, 0)
	end
	return mob.Root.Position + Vector3.new(0, 3, 0)
end

-- Pontos que o auto-ajuste testa, em ordem: primeiro em cima da cabeca e
-- depois variacoes de altura e de deslocamento lateral. height sobe a
-- partir da cabeca, side anda na frente/tras do NPC e right no eixo
-- lateral dele.
local TUNE_OFFSETS = {
	{ height = 3.0, side = 0.0, right = 0.0 },
	{ height = 1.5, side = 0.0, right = 0.0 },
	{ height = 4.5, side = 0.0, right = 0.0 },
	{ height = 2.0, side = 3.0, right = 0.0 },
	{ height = 2.0, side = -3.0, right = 0.0 },
	{ height = 2.0, side = 0.0, right = 3.0 },
	{ height = 1.0, side = 2.0, right = 2.0 },
	{ height = 0.5, side = 0.0, right = 0.0 },
}

-- lock = ponto que ja provou dano; enquanto existe, o farm nao troca mais
-- de posicao. index = ponto sendo testado agora.
local farmTune = { index = 1, lock = nil }
dbg.fly = "parado"
dbg.tune = "testando 1/" .. #TUNE_OFFSETS
dbg.win = nil

-- Eixos horizontais do NPC: frente (LookVector achatado) e lado.
local function mobBasis(mob)
	local root = mob and mob.Root
	if not root then
		return Vector3.new(0, 0, 1), Vector3.new(1, 0, 0)
	end
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, 1)
	end
	look = look.Unit
	local right = look:Cross(Vector3.new(0, 1, 0))
	if right.Magnitude < 0.01 then
		right = Vector3.new(1, 0, 0)
	end
	return look, right.Unit
end

local function farmOffsetLabel(offset)
	return ("altura %.1f, frente %.1f, lado %.1f"):format(offset.height, offset.side, offset.right)
end

local function currentFarmOffset()
	if farmTune.lock then
		return farmTune.lock
	end
	if farmTune.index == 1 then
		-- o primeiro teste respeita o slider "Altura acima da cabeca"
		return { height = Config.Farm.HoverHeight or 3, side = 0, right = 0 }
	end
	return TUNE_OFFSETS[farmTune.index] or TUNE_OFFSETS[1]
end

-- Ponto de pouso: cabeca do NPC + altura + deslocamento lateral.
local function farmStandPosition(mob, offset)
	local top = mobTopPosition(mob)
	if not top then
		return nil
	end
	local look, right = mobBasis(mob)
	return top + Vector3.new(0, offset.height or Config.Farm.HoverHeight or 3, 0)
		+ look * (offset.side or 0) + right * (offset.right or 0)
end

-- Voo de verdade: anda poucos studs por frame com CFrame, mantendo a
-- rotacao e a velocidade zerada. Teleporte seco (CFrame = ponto final)
-- era o que fazia o personagem "piscar" pelo mapa; aqui ele percorre o
-- caminho flutuando e para em cima do NPC.
local function glideToPosition(goal, speed)
	if not goal then
		return false
	end
	local deadline = os.clock() + 6
	local last = os.clock() - 0.016
	while os.clock() < deadline do
		local char, hrp = getChar()
		if not char or not hrp then
			dbg.fly = "sem personagem"
			return false
		end
		local delta = goal - hrp.Position
		local distance = delta.Magnitude
		if distance <= 0.4 then
			pcall(function()
				local rot = hrp.CFrame - hrp.CFrame.Position
				hrp.CFrame = CFrame.new(goal) * rot
				hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end)
			dbg.fly = "flutuando"
			return true
		end
		local now = os.clock()
		local dt = math.clamp(now - last, 1 / 240, 0.1)
		last = now
		local step = math.min(distance, math.max(speed or 150, 20) * dt)
		local nextPos = hrp.Position + delta.Unit * step
		dbg.fly = ("voando %.0f studs"):format(distance)
		pcall(function()
			local rot = hrp.CFrame - hrp.CFrame.Position
			hrp.CFrame = CFrame.new(nextPos) * rot
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
		end)
		RunService.Heartbeat:Wait()
	end
	dbg.fly = "voo nao chegou"
	return false
end

-- Dano por golpe no loop: fecha o golpe anterior (vida do NPC agora x a
-- vida anotada no golpe passado) e abre o proximo. Sem espera nenhuma, so
-- anota, entao nao atrasa o ataque. E o que alimenta o F9.
local pendingSwingHum = nil
local pendingSwingHP = 0

local function accountSwing(target)
	if pendingSwingHum then
		local ok, hp = pcall(function()
			return pendingSwingHum.Health
		end)
		if ok and type(hp) == "number" then
			local lost = math.max(0, pendingSwingHP - hp)
			dbg.lastDamage = lost
			if lost > 0 then
				dbg.damage = dbg.damage + lost
				dbg.dmgHits = dbg.dmgHits + 1
			end
		end
	end
	pendingSwingHum = target and target.Humanoid or nil
	pendingSwingHP = 0
	if pendingSwingHum then
		local ok, hp = pcall(function()
			return pendingSwingHum.Health
		end)
		if ok and type(hp) == "number" then
			pendingSwingHP = hp
		end
	end
end

-- Golpe do loop: fecha a medida do golpe passado e dispara o metodo
-- escolhido, mirando a cabeca do NPC. Um caminho so.
local function clickAttack(target)
	accountSwing(target)
	local ok = swingNow(target)
	dbg.reason = ok
		and ("golpe ok: " .. (dbg.lastPath ~= "" and dbg.lastPath or methodLabel()))
		or ("golpe falhou: " .. (dbg.swingErr ~= "" and dbg.swingErr or "sem detalhe"))
	return ok
end

--=====================================================================
-- 5.2 ANTI KILL
--=====================================================================
-- Vida baixa = o farm larga o alvo, sobe e afasta pelo menos
-- AntiKillDistance studs (minimo 20) e fica parado no ar por
-- AntiKillCooldown segundos (minimo 10) antes de voltar. Segurar a posicao
-- no ar evita cair de volta no meio dos mobs durante a espera.
local antiKillUntil = 0
local antiKillBusy = false

local function playerHealth()
	local _, _, hum = getChar()
	if not hum then
		return nil, nil
	end
	return hum.Health, hum.MaxHealth
end

local function lowHealth()
	if not Config.Farm.AntiKill then
		return false
	end
	local hp, maxHP = playerHealth()
	if not hp or not maxHP or maxHP <= 0 then
		return false
	end
	return (hp / maxHP * 100) < (Config.Farm.AntiKillPercent or 20)
end

local function antiKillActive()
	return antiKillBusy or antiKillUntil > os.clock()
end

local function runAntiKill(target)
	if antiKillBusy then
		-- a fuga anterior ainda esta rodando; se estourou o tempo dela
		-- (erro no meio), libera pra nao travar o farm pra sempre
		if antiKillUntil > os.clock() then
			return
		end
		antiKillBusy = false
	end
	local _, hrp = getChar()
	if not hrp then
		return
	end
	antiKillBusy = true
	local away = math.max(Config.Farm.AntiKillDistance or 20, 20)
	-- direcao horizontal: pra longe do mob (ou pro lado, se nao houver mob)
	local dir
	if target and target.Root then
		local delta = hrp.Position - target.Root.Position
		dir = Vector3.new(delta.X, 0, delta.Z)
	end
	if not dir or dir.Magnitude < 0.5 then
		dir = Vector3.new(1, 0, 0)
	end
	dir = dir.Unit
	-- sobe away studs e sai away studs de perto: nunca fica a menos de
	-- 20 studs do alvo
	local goal = hrp.Position + Vector3.new(0, away, 0) + dir * away
	local cooldown = math.max(Config.Farm.AntiKillCooldown or 10, 10)
	antiKillUntil = os.clock() + cooldown + 5
	dbg.antiKill = "fugindo (vida baixa)"
	local hp, maxHP = playerHealth()
	print(("[MK4 Hubx] anti kill: vida %s/%s -> subindo %.0f studs e esperando %.0fs"):format(
		tostring(math.floor(hp or 0)), tostring(math.floor(maxHP or 0)), away, cooldown
	))
	notify("Anti Kill", ("Vida baixa: saindo por %.0fs"):format(cooldown), "shield", cooldown)
	glideToPosition(goal, Config.Farm.FlySpeed)
	local holdUntil = os.clock() + cooldown
	while os.clock() < holdUntil do
		local _, hrpNow = getChar()
		if not hrpNow then
			break
		end
		pcall(function()
			local rot = hrpNow.CFrame - hrpNow.CFrame.Position
			hrpNow.CFrame = CFrame.new(goal) * rot
			hrpNow.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			hrpNow.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
		end)
		dbg.antiKill = ("recuperando %.1fs"):format(math.max(0, holdUntil - os.clock()))
		RunService.Heartbeat:Wait()
	end
	dbg.antiKill = "voltando pro farm"
	antiKillUntil = os.clock() + 0.5
	antiKillBusy = false
	print("[MK4 Hubx] anti kill: voltando pro farm")
end

-- keepGoing: funcao que decide se o combate continua
-- Loop do farm: 1) voa/flutua ate em cima da cabeca do NPC, 2) da o golpe
-- real, 3) confere se a vida caiu. Se os hits ficarem em 0 por alguns
-- segundos, testa sozinho outras alturas/deslocamentos laterais ate achar
-- o ponto que tira vida, trava nele e mostra no F9 qual funcionou.
local function farmTarget(target, keepGoing)
	if not target then
		return
	end
	-- ainda fugindo por vida baixa: nao encosta no mob
	if antiKillActive() then
		return
	end
	local mob = target.Model
	local mhrp = target.Root
	local mhum = target.Humanoid
	local started = os.clock()
	local lastBuso = 0
	local active = keepGoing or function()
		return Config.Farm.Enabled
	end
	local hpBefore = mhum.Health
	local hitsMark = dbg.hits
	local lastProof = os.clock()
	local dealtAny = false
	installHitHook()
	dbg.lastTarget = mob.Name
	-- uma vez por sessao: descobre no proprio alvo qual golpe tira vida
	if Config.Farm.AutoDetect and not Config.Farm.Verified and (dbg.detects or 0) < 1 then
		detectBestMethod(target)
		hpBefore, hitsMark = mhum.Health, dbg.hits
		lastProof = os.clock()
	end

	while active() and mob.Parent and mhrp.Parent and mhum.Health > 0
		and (os.clock() - started) < (Config.Farm.TargetTimeout or 25) do
		if not getChar() then
			break
		end
		-- vida baixa: larga o alvo e sai antes de morrer
		if lowHealth() then
			runAntiKill(target)
			break
		end
		ensureWeapon(true)
		local offset = currentFarmOffset()
		local top = mobTopPosition(target)
		local hrp = getHRP()
		local gap = (top and hrp) and (hrp.Position - top).Magnitude or 0
		dbg.gap = gap
		local canAttack = true

		-- 1) FLUTUA ate o ponto de ataque. O NPC anda, entao o destino e
		-- recalculado e o personagem persegue o ponto em vez de piscar.
		if Config.Farm.TeleportToMob then
			local goal = farmStandPosition(target, offset)
			if goal then
				glideToPosition(goal, Config.Farm.FlySpeed)
			end
		elseif gap > 12 then
			-- toggle desligado: so bate se o NPC ja estiver colado
			canAttack = false
		end

		-- 2) golpe em loop, mirando a cabeca do NPC
		if canAttack then
			clickAttack(target)
			if Config.Farm.AutoBuso and (os.clock() - lastBuso) > 2 then
				lastBuso = os.clock()
				invoke("Buso")
			end
		end

		-- 3) espera o delay de ataque SEM largar a cabeca do NPC: se o mob
		-- andar, o personagem refaz o destino e acompanha flutuando. Era
		-- isso que deixava o corpo pra tras e o golpe nascendo longe dele.
		local delay = Config.Farm.FastAttack and math.max(Config.Farm.AttackDelay, 0.05) or 0.45
		local waitUntil = os.clock() + delay
		local nextClick = os.clock() + delay * 0.5
		local fled = false
		while os.clock() < waitUntil and mob.Parent and mhum.Health > 0 do
			if lowHealth() then
				runAntiKill(target)
				fled = true
				break
			end
			-- loop de clique: continua batendo durante a espera, senao o
			-- dano para entre um ciclo e outro. Vem ANTES do ajuste de voo
			-- pra nao perder a vez quando o reposicionamento demora.
			if os.clock() >= nextClick then
				nextClick = os.clock() + delay
				clickAttack(target)
			end
			local goal = farmStandPosition(target, currentFarmOffset())
			if goal then
				glideToPosition(goal, Config.Farm.FlySpeed)
			end
			RunService.Heartbeat:Wait()
		end
		if fled then
			break
		end

		-- 4) O HP do mob e a prova do dano; dbg.hits prova que o cliente
		-- mandou o pacote. Qualquer um dos dois vale como "achou".
		local hpNow = mhum.Health
		local hpDown = hpNow < hpBefore
		if hpDown or dbg.hits > hitsMark then
			dealtAny = dealtAny or hpDown
			hpBefore, hitsMark = hpNow, dbg.hits
			lastProof = os.clock()
			if hpDown then
				dbg.detection = ""
			end
			if not farmTune.lock then
				farmTune.lock = offset
				dbg.win = farmOffsetLabel(offset)
				dbg.tune = "travado: " .. dbg.win
				print(("[MK4 Hubx] farm: %s tira vida -> ponto travado: %s (hits %d)"):format(
					mob.Name, dbg.win, dbg.hits
				))
			end
		elseif (os.clock() - lastProof) > (Config.Farm.TuneAfter or 2.5) then
			-- 5) sem dano: antes de mexer no ponto, testa os metodos de
			-- novo no proprio alvo e trava no que tira vida
			lastProof = os.clock()
			if Config.Farm.AutoDetect and not Config.Farm.Verified and (dbg.detects or 0) < 3 then
				detectBestMethod(target)
				hpBefore, hitsMark = mhum.Health, dbg.hits
			end
			if farmTune.lock then
				print(("[MK4 Hubx] farm: ponto travado (%s) parou de tirar vida em %s - voltando a testar"):format(
					farmOffsetLabel(farmTune.lock), mob.Name
				))
				farmTune.lock = nil
				farmTune.index = 1
			else
				farmTune.index = (farmTune.index % #TUNE_OFFSETS) + 1
			end
			if farmTune.lock then
				dbg.tune = "travado: " .. farmOffsetLabel(farmTune.lock)
			else
				dbg.tune = ("testando %d/%d: %s"):format(farmTune.index, #TUNE_OFFSETS, farmOffsetLabel(currentFarmOffset()))
			end
			print(("[MK4 Hubx] farm: %s sem dano (%.0f studs da cabeca, hits %d) -> %s"):format(
				mob.Name, gap, dbg.hits, dbg.tune
			))
			-- Sem fallback empilhado: se o metodo escolhido nao tira vida, o
			-- HUD mostra o erro e o auto-detect troca de metodo sozinho.
		end
	end
	-- mob que nao tomou dano nenhum fica 20s de lado, senao o farm gruda
	-- num alvo que o servidor nao aceita e nao sai mais do lugar
	if not dealtAny and mob.Parent then
		farmBad[mob] = os.clock()
	end
end

--=====================================================================
-- 5.1 QUESTS (tabela do Axonic: id, index, mob e posicao por nivel)
--=====================================================================
local SEA_BY_PLACE = {
	[2753915549] = "sea1", [85211729168715] = "sea1",
	[4442272183] = "sea2", [79091703265657] = "sea2",
	[7449423635] = "sea3", [100117331123089] = "sea3",
}

local QUESTS = {
	sea1 = {
		{ min = 1, max = 9, mob = "Bandit", id = "BanditQuest1", index = 1, position = Vector3.new(1045.96, 27.00, 1560.82) },
		{ min = 10, max = 14, mob = "Monkey", id = "JungleQuest", index = 1, position = Vector3.new(-1448.51, 67.85, 11.46) },
		{ min = 15, max = 29, mob = "Gorilla", id = "JungleQuest", index = 2, position = Vector3.new(-1129.88, 40.46, -525.42) },
		{ min = 30, max = 39, mob = "Pirate", id = "BuggyQuest1", index = 1, position = Vector3.new(-1103.51, 13.75, 3896.09) },
		{ min = 40, max = 59, mob = "Brute", id = "BuggyQuest1", index = 2, position = Vector3.new(-1140.08, 14.80, 4322.92) },
		{ min = 60, max = 74, mob = "Desert Bandit", id = "DesertQuest", index = 1, position = Vector3.new(924.79, 6.44, 4481.58) },
		{ min = 75, max = 89, mob = "Desert Officer", id = "DesertQuest", index = 2, position = Vector3.new(1608.28, 8.61, 4371.00) },
		{ min = 90, max = 99, mob = "Snow Bandit", id = "SnowQuest", index = 1, position = Vector3.new(1354.34, 87.27, -1393.94) },
		{ min = 100, max = 119, mob = "Snowman", id = "SnowQuest", index = 2, position = Vector3.new(1201.64, 144.57, -1550.06) },
		{ min = 120, max = 149, mob = "Chief Petty Officer", id = "MarineQuest2", index = 1, position = Vector3.new(-4881.23, 22.65, 4273.75) },
		{ min = 150, max = 174, mob = "Sky Bandit", id = "SkyQuest", index = 1, position = Vector3.new(-4953.20, 295.74, -2899.22) },
		{ min = 175, max = 189, mob = "Dark Master", id = "SkyQuest", index = 2, position = Vector3.new(-5259.84, 391.39, -2229.03) },
		{ min = 190, max = 209, mob = "Prisoner", id = "PrisonerQuest", index = 1, position = Vector3.new(5098.97, -0.32, 474.23) },
		{ min = 210, max = 249, mob = "Dangerous Prisoner", id = "PrisonerQuest", index = 2, position = Vector3.new(5654.56, 15.63, 866.29) },
		{ min = 250, max = 274, mob = "Toga Warrior", id = "ColosseumQuest", index = 1, position = Vector3.new(-1820.21, 51.68, -2740.66) },
		{ min = 275, max = 299, mob = "Gladiator", id = "ColosseumQuest", index = 2, position = Vector3.new(-1292.83, 56.38, -3339.03) },
		{ min = 300, max = 324, mob = "Military Soldier", id = "MagmaQuest", index = 1, position = Vector3.new(-5411.16, 11.08, 8454.29) },
		{ min = 325, max = 374, mob = "Military Spy", id = "MagmaQuest", index = 2, position = Vector3.new(-5802.86, 86.26, 8828.85) },
		{ min = 375, max = 399, mob = "Fishman Warrior", id = "FishmanQuest", index = 1, position = Vector3.new(60878.30, 18.48, 1543.75) },
		{ min = 400, max = 449, mob = "Fishman Commando", id = "FishmanQuest", index = 2, position = Vector3.new(61922.63, 18.48, 1493.93) },
		{ min = 450, max = 474, mob = "God's Guard", id = "SkyExp1Quest", index = 1, position = Vector3.new(-4710.04, 845.27, -1927.30) },
		{ min = 475, max = 524, mob = "Shanda", id = "SkyExp1Quest", index = 2, position = Vector3.new(-7678.48, 5566.40, -497.21) },
		{ min = 525, max = 549, mob = "Royal Squad", id = "SkyExp2Quest", index = 1, position = Vector3.new(-7624.25, 5658.13, -1467.35) },
		{ min = 550, max = 624, mob = "Royal Soldier", id = "SkyExp2Quest", index = 2, position = Vector3.new(-7836.75, 5645.66, -1790.62) },
		{ min = 625, max = 649, mob = "Galley Pirate", id = "FountainQuest", index = 1, position = Vector3.new(5551.02, 78.90, 3930.41) },
		{ min = 650, max = math.huge, mob = "Galley Captain", id = "FountainQuest", index = 2, position = Vector3.new(5441.95, 42.50, 4950.09) },
	},
	sea2 = {
		{ min = 700, max = 724, mob = "Raider", id = "Area1Quest", index = 1, position = Vector3.new(-728.32, 52.77, 2345.77) },
		{ min = 725, max = 774, mob = "Mercenary", id = "Area1Quest", index = 2, position = Vector3.new(-1004.32, 80.15, 1424.61) },
		{ min = 775, max = 799, mob = "Swan Pirate", id = "Area2Quest", index = 1, position = Vector3.new(1068.66, 137.61, 1322.10) },
		{ min = 800, max = 874, mob = "Factory Staff", id = "Area2Quest", index = 2, position = Vector3.new(73.07, 81.86, -27.47) },
		{ min = 875, max = 899, mob = "Marine Lieutenant", id = "MarineQuest3", index = 1, position = Vector3.new(-2821.37, 75.89, -3070.08) },
		{ min = 900, max = 949, mob = "Marine Captain", id = "MarineQuest3", index = 2, position = Vector3.new(-1861.23, 80.17, -3254.69) },
		{ min = 950, max = 974, mob = "Zombie", id = "ZombieQuest", index = 1, position = Vector3.new(-5657.77, 78.96, -928.68) },
		{ min = 975, max = 999, mob = "Vampire", id = "ZombieQuest", index = 2, position = Vector3.new(-6037.66, 32.18, -1340.65) },
		{ min = 1000, max = 1049, mob = "Snow Trooper", id = "SnowMountainQuest", index = 1, position = Vector3.new(549.14, 427.38, -5563.69) },
		{ min = 1050, max = 1099, mob = "Winter Warrior", id = "SnowMountainQuest", index = 2, position = Vector3.new(1142.74, 475.63, -5199.41) },
		{ min = 1100, max = 1124, mob = "Lab Subordinate", id = "IceSideQuest", index = 1, position = Vector3.new(-5707.47, 15.95, -4513.39) },
		{ min = 1125, max = 1174, mob = "Horned Warrior", id = "IceSideQuest", index = 2, position = Vector3.new(-6341.36, 15.95, -5723.16) },
		{ min = 1175, max = 1199, mob = "Magma Ninja", id = "FireSideQuest", index = 1, position = Vector3.new(-5449.67, 76.65, -5808.20) },
		{ min = 1200, max = 1249, mob = "Lava Pirate", id = "FireSideQuest", index = 2, position = Vector3.new(-5213.33, 49.73, -4701.45) },
		{ min = 1250, max = 1274, mob = "Ship Deckhand", id = "ShipQuest1", index = 1, position = Vector3.new(1206.06, 149.57, 33092.49) },
		{ min = 1275, max = 1299, mob = "Ship Engineer", id = "ShipQuest1", index = 2, position = Vector3.new(1036.78, 64.28, 33074.14) },
		{ min = 1300, max = 1324, mob = "Ship Steward", id = "ShipQuest2", index = 1, position = Vector3.new(1006.88, 149.01, 33366.95) },
		{ min = 1325, max = 1349, mob = "Ship Officer", id = "ShipQuest2", index = 2, position = Vector3.new(1182.53, 204.90, 33445.61) },
		{ min = 1350, max = 1374, mob = "Arctic Warrior", id = "FrostQuest", index = 1, position = Vector3.new(5966.24, 62.97, -6179.38) },
		{ min = 1375, max = 1424, mob = "Snow Lurker", id = "FrostQuest", index = 2, position = Vector3.new(5407.07, 69.19, -6880.88) },
		{ min = 1425, max = 1450, mob = "Sea Soldier", id = "ForgottenQuest", index = 1, position = Vector3.new(-2898.78, 27.01, -9776.41) },
		{ min = 1450, max = math.huge, mob = "Water Fighter", id = "ForgottenQuest", index = 2, position = Vector3.new(-3309.07, 325.17, -10422.44) },
	},
	sea3 = {
		{ min = 1500, max = 1524, mob = "Pirate Millionaire", id = "PiratePortQuest", index = 1, position = Vector3.new(-246.00, 47.31, 5584.10) },
		{ min = 1525, max = 1574, mob = "Pistol Billionaire", id = "PiratePortQuest", index = 2, position = Vector3.new(-187.33, 86.24, 6013.51) },
		{ min = 1575, max = 1599, mob = "Dragon Crew Warrior", id = "DragonCrewQuest", index = 1, position = Vector3.new(7014.84, 196.36, -1024.29) },
		{ min = 1600, max = 1624, mob = "Dragon Crew Archer", id = "DragonCrewQuest", index = 2, position = Vector3.new(6792.60, 535.42, 454.47) },
		{ min = 1625, max = 1649, mob = "Hydra Enforcer", id = "VenomCrewQuest", index = 1, position = Vector3.new(4704.02, 1043.86, 679.61) },
		{ min = 1650, max = 1699, mob = "Venomous Assailant", id = "VenomCrewQuest", index = 2, position = Vector3.new(4731.27, 1090.17, 1078.17) },
		{ min = 1700, max = 1724, mob = "Marine Commodore", id = "MarineTreeIsland", index = 1, position = Vector3.new(2286.00, 73.13, -7159.80) },
		{ min = 1725, max = 1774, mob = "Marine Rear Admiral", id = "MarineTreeIsland", index = 2, position = Vector3.new(3656.77, 160.52, -7001.59) },
		{ min = 1775, max = 1824, mob = "Fishman Raider", id = "DeepForestIsland3", index = 1, position = Vector3.new(-10407.52, 331.76, -8368.51) },
		{ min = 1825, max = 1849, mob = "Forest Pirate", id = "DeepForestIsland", index = 1, position = Vector3.new(-13274.47, 332.37, -7769.58) },
		{ min = 1850, max = 1899, mob = "Mythological Pirate", id = "DeepForestIsland", index = 2, position = Vector3.new(-13680.60, 501.08, -6991.18) },
		{ min = 1900, max = 1924, mob = "Jungle Pirate", id = "DeepForestIsland2", index = 1, position = Vector3.new(-12256.16, 331.73, -10485.83) },
		{ min = 1925, max = 1974, mob = "Musketeer Pirate", id = "DeepForestIsland2", index = 2, position = Vector3.new(-13457.90, 391.54, -9859.17) },
		{ min = 1975, max = 1999, mob = "Reborn Skeleton", id = "HauntedQuest1", index = 1, position = Vector3.new(-8763.72, 165.72, 6159.86) },
		{ min = 2000, max = 2024, mob = "Living Zombie", id = "HauntedQuest1", index = 2, position = Vector3.new(-10144.13, 138.62, 5838.08) },
		{ min = 2025, max = 2049, mob = "Demonic Soul", id = "HauntedQuest2", index = 1, position = Vector3.new(-9505.87, 172.10, 6158.99) },
		{ min = 2050, max = 2074, mob = "Posessed Mummy", id = "HauntedQuest2", index = 2, position = Vector3.new(-9582.02, 6.25, 6205.47) },
		{ min = 2075, max = 2099, mob = "Peanut Scout", id = "NutsIslandQuest", index = 1, position = Vector3.new(-2143.24, 47.72, -10029.99) },
		{ min = 2100, max = 2124, mob = "Peanut President", id = "NutsIslandQuest", index = 2, position = Vector3.new(-1859.35, 38.10, -10422.42) },
		{ min = 2125, max = 2149, mob = "Ice Cream Chef", id = "IceCreamIslandQuest", index = 1, position = Vector3.new(-872.24, 65.81, -10919.95) },
		{ min = 2150, max = 2199, mob = "Ice Cream Commander", id = "IceCreamIslandQuest", index = 2, position = Vector3.new(-558.06, 112.04, -11290.77) },
		{ min = 2200, max = 2224, mob = "Cookie Crafter", id = "CakeQuest1", index = 1, position = Vector3.new(-2374.13, 37.79, -12125.30) },
		{ min = 2225, max = 2249, mob = "Cake Guard", id = "CakeQuest1", index = 2, position = Vector3.new(-1598.30, 43.77, -12244.58) },
		{ min = 2250, max = 2274, mob = "Baking Staff", id = "CakeQuest2", index = 1, position = Vector3.new(-1887.80, 77.61, -12998.35) },
		{ min = 2275, max = 2299, mob = "Head Baker", id = "CakeQuest2", index = 2, position = Vector3.new(-2216.18, 82.88, -12869.29) },
		{ min = 2300, max = 2324, mob = "Cocoa Warrior", id = "ChocQuest1", index = 1, position = Vector3.new(-21.55, 80.57, -12352.38) },
		{ min = 2325, max = 2349, mob = "Chocolate Bar Battler", id = "ChocQuest1", index = 2, position = Vector3.new(582.59, 77.18, -12463.16) },
		{ min = 2350, max = 2374, mob = "Sweet Thief", id = "ChocQuest2", index = 1, position = Vector3.new(165.18, 76.05, -12600.83) },
		{ min = 2375, max = 2399, mob = "Candy Rebel", id = "ChocQuest2", index = 2, position = Vector3.new(134.86, 77.24, -12876.54) },
		{ min = 2400, max = 2449, mob = "Candy Pirate", id = "CandyQuest1", index = 1, position = Vector3.new(-1310.50, 26.01, -14562.40) },
		{ min = 2450, max = 2474, mob = "Isle Outlaw", id = "TikiQuest1", index = 1, position = Vector3.new(-16303.14, 188.16, -268.92) },
		{ min = 2475, max = 2524, mob = "Island Boy", id = "TikiQuest1", index = 2, position = Vector3.new(-16303.14, 188.16, -268.92) },
		{ min = 2525, max = 2549, mob = "Isle Champion", id = "TikiQuest2", index = 2, position = Vector3.new(-16748.46, 94.38, 1129.71) },
		{ min = 2550, max = 2599, mob = "Serpent Hunter", id = "TikiQuest3", index = 1, position = Vector3.new(-16959.27, 110.61, 1669.60) },
		{ min = 2600, max = 2624, mob = "Reef Bandit", id = "SubmergedQuest1", index = 1, position = Vector3.new(11106, -2058, 9154) },
		{ min = 2625, max = 2649, mob = "Coral Pirate", id = "SubmergedQuest1", index = 2, position = Vector3.new(10655, -2018, 9254) },
		{ min = 2650, max = 2674, mob = "Sea Chanter", id = "SubmergedQuest2", index = 1, position = Vector3.new(10699, -1988, 9995) },
		{ min = 2675, max = 2699, mob = "Ocean Prophet", id = "SubmergedQuest2", index = 2, position = Vector3.new(11110, -1950, 10128) },
		{ min = 2700, max = math.huge, mob = "Grand Devotee", id = "SubmergedQuest3", index = 2, position = Vector3.new(9577, -1928, 9936) },
	},
}

local function levelOf()
	return tonumber(getStat("Level")) or 1
end

local function questForLevel()
	local sea = SEA_BY_PLACE[game.PlaceId]
	local list = sea and QUESTS[sea]
	if not list then
		return nil
	end
	local lvl = levelOf()
	local fallback = list[1]
	for _, quest in ipairs(list) do
		if lvl >= quest.min and lvl <= quest.max then
			return quest, sea
		end
		if lvl > quest.max then
			fallback = quest
		end
	end
	return fallback, sea
end

local lastQuestKey = nil

local function questShown()
	local gui = LP:FindFirstChildOfClass("PlayerGui")
	local main = gui and gui:FindFirstChild("Main")
	local frame = main and main:FindFirstChild("Quest")
	return frame ~= nil and frame.Visible == true
end

-- StartQuest usa ID + index da quest, nao o nivel
local function startQuest()
	local quest = questForLevel()
	if quest then
		local key = quest.id .. ":" .. tostring(quest.index)
		if key ~= lastQuestKey or not questShown() then
			invoke("StartQuest", quest.id, quest.index)
			lastQuestKey = key
		end
		Config.Farm.QuestId = quest.id
		Config.Farm.QuestIndex = quest.index
		Config.Farm.QuestLevel = levelOf()
		return quest
	end
	invoke("StartQuest", Config.Farm.QuestId, Config.Farm.QuestIndex)
	return nil
end

local function collectChest(entry)
	local part = entry.Part
	if not part or not part.Parent then
		return false
	end
	chestCooldown[entry.Instance] = os.clock()
	local hrp = getHRP()
	if not hrp then
		return false
	end

	-- Teleporte instantaneo: com tween o trajeto longo (raio alto) gastava
	-- segundos e o player caia no meio do caminho, nunca chegando no bau.
	if Config.Chest.Instant then
		pcall(function()
			hrp.CFrame = part.CFrame
		end)
		task.wait(0.1)
	else
		moveTo(part.Position + Vector3.new(0, 2, 0), Config.Chest.Speed)
	end

	if Config.Chest.UseRemote then
		fireOn(REMOTES.Chest, entry.Instance)
		fireOn(REMOTES.Chest, part)
	end

	-- Touch e o metodo oficial: o bau tem TouchInterest
	if firetouchinterest then
		pcall(function()
			firetouchinterest(hrp, part, 0)
		end)
		task.wait(0.15)
		pcall(function()
			firetouchinterest(hrp, part, 1)
		end)
	else
		pcall(function()
			hrp.CFrame = part.CFrame
		end)
	end
	interact(entry.Instance)
	task.wait(0.35)

	-- Segunda tentativa: as vezes o primeiro touch nao registra
	if part.Parent and firetouchinterest then
		pcall(function()
			hrp.CFrame = part.CFrame
			firetouchinterest(hrp, part, 0)
		end)
		task.wait(0.15)
		pcall(function()
			firetouchinterest(hrp, part, 1)
		end)
		task.wait(0.2)
	end

	-- Se o bau continuou no mapa, o servidor recusou: espera e tenta outro
	if part.Parent and entry.Instance.Parent then
		chestCooldown[entry.Instance] = os.clock() + 20
		pcall(function()
			part.CanTouch = false
		end)
	end
	return true
end

--=====================================================================
-- 6. EVENTOS
--=====================================================================
local EVENT_TARGETS = {
	SeaBeast = { label = "Sea Beast / Terrorshark", names = { "terrorshark", "terror shark", "sea beast", "seabeast" } },
	Elite = { label = "Elite Pirate / Elite Hunter", names = { "elite pirate", "elite hunter", "elite" } },
	Factory = { label = "Factory Raid", names = { "factory", "core", "raid boss" } },
	CursedShip = { label = "Cursed Ship", names = { "cursed ship", "cursed captain", "cursed soldier" } },
	GhostShip = { label = "Ghost Ship", names = { "ghost ship", "ghost captain", "ghost" } },
	DoughKing = { label = "Dough King", names = { "dough king", "doughking" } },
	Darkbeard = { label = "Darkbeard", names = { "darkbeard", "dark beard" } },
	Kitsune = { label = "Kitsune", names = { "kitsune", "kitsune shrine" } },
}

for id in pairs(EVENT_TARGETS) do
	Config.Events[id] = false
end

local function matchesEventName(name, names)
	local lower = name:lower()
	for _, wanted in ipairs(names) do
		if lower == wanted or lower:find(wanted, 1, true) then
			return true
		end
	end
	return false
end

local function findEventTarget()
	for id, enabled in pairs(Config.Events) do
		if enabled then
			local data = EVENT_TARGETS[id]
			if data then
				for _, mob in ipairs(collectMobs()) do
					if mob.Humanoid.Health > 0 and matchesEventName(mob.Name, data.names) then
						return mob, id
					end
				end
			end
		end
	end
	return nil
end

--=====================================================================
-- 7. FRUTAS / ROLAGEM
--=====================================================================
local function isWantedFruit(name)
	if type(name) ~= "string" then
		return true
	end
	local count = 0
	for _ in pairs(Config.Roll.Wanted) do
		count = count + 1
	end
	if count == 0 then
		return false
	end
	local lower = name:lower()
	for wanted, enabled in pairs(Config.Roll.Wanted) do
		if enabled and lower:find(wanted:lower(), 1, true) then
			return true
		end
	end
	return false
end

local function readFruitResult(result)
	if type(result) == "string" then
		return result
	elseif type(result) == "table" then
		for _, value in pairs(result) do
			if type(value) == "string" then
				return value
			end
		end
	end
	return nil
end

local function buyRandomFruit()
	if busyAction then
		return nil
	end
	busyAction = true
	local result = readFruitResult(invoke("Cousin", "Buy"))
	busyAction = false
	return result
end

--=====================================================================
-- 8. REMOTE SPY
--=====================================================================
local spyEnabled = false
local spyInstalled = false

local function installRemoteSpy()
	if spyInstalled then
		return true
	end
	if not hookmetamethod then
		notify("Remote Spy", "Seu executor nao suporta hookmetamethod.", "x", 6)
		return false
	end
	local ok = pcall(function()
		local targets = {}
		for _, remote in pairs(REMOTES) do
			if remote then
				targets[remote] = true
			end
		end
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			local method = getnamecallmethod()
			if spyEnabled and targets[self] and (method == "InvokeServer" or method == "FireServer") then
				local args = table.pack(...)
				local parts = {}
				for i = 1, args.n do
					parts[i] = tostring(args[i])
				end
				print(("[MK4 Hubx][REMOTE] %s:%s(%s)"):format(self.Name, method, table.concat(parts, ", ")))
			end
			return oldNamecall(self, ...)
		end)
	end)
	spyInstalled = ok
	if not ok then
		notify("Remote Spy", "Nao foi possivel instalar o hook.", "x", 6)
	end
	return ok
end

--=====================================================================
-- 9. UTILITARIOS
--=====================================================================
local antiAfkConn
local function applyAntiAfk()
	if antiAfkConn then
		pcall(function()
			antiAfkConn:Disconnect()
		end)
		antiAfkConn = nil
	end
	if Config.Misc.AntiAfk then
		antiAfkConn = LP.Idled:Connect(function()
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new(0, 0))
			end)
		end)
	end
end
applyAntiAfk()

local function serverHop()
	local ok = pcall(function()
		local url = "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"
		local response = HttpService:JSONDecode(game:HttpGet(url:format(game.PlaceId)))
		for _, server in ipairs(response.data or {}) do
			if server.playing < server.maxPlayers and server.id ~= game.JobId then
				TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id, LP)
				return
			end
		end
	end)
	if not ok then
		notify("Server Hop", "Nao encontrei servidores disponiveis.", "alert-triangle", 5)
	end
end

local function rejoin()
	if REMOTES.DoRejoin then
		fireOn(REMOTES.DoRejoin)
	else
		TeleportService:Teleport(game.PlaceId, LP)
	end
end

--=====================================================================
-- 10. SCHEDULER (todos os recursos em loop, com auto-restart)
--=====================================================================
local Loops = {}
local LoopErrors = {}

local function startLoop(name, body)
	Loops[name] = body
	task.spawn(function()
		while Loops[name] do
			local ok, err = pcall(body)
			if not ok then
				LoopErrors[name] = (LoopErrors[name] or 0) + 1
				if LoopErrors[name] <= 3 then
					warn(("[MK4 Hubx] loop '%s' falhou: %s"):format(name, tostring(err)))
				end
				task.wait(1)
			end
		end
	end)
end

startLoop("noclip", function()
	if not Config.Misc.Noclip then
		task.wait(0.5)
		return
	end
	local char = LP.Character
	if char then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end
	end
	task.wait(0.1)
end)

startLoop("farm", function()
	if not Config.Farm.Enabled then
		task.wait(0.3)
		return
	end
	if not getChar() then
		task.wait(0.5)
		return
	end
	-- anti kill: enquanto estiver fugindo/recuperando, nao procura alvo
	if antiKillActive() then
		task.wait(0.3)
		return
	end
	-- Se o Auto Quest esta ligado, prioriza o mob da quest do nivel
	local quest = questForLevel()
	local filter = Config.Farm.Mode == "Mob especifico" and Config.Farm.Mob or nil
	local target
	if quest and Config.Farm.AutoQuest and Config.Farm.Mode ~= "Mob especifico" then
		-- raio de busca do farm: o mob da quest pode estar longe
		target = nearestMob(Config.Farm.Radius, quest.mob)
	end
	target = target or nearestMob(Config.Farm.Radius, filter)
	if not target and quest and Config.Farm.AutoQuest and Config.Farm.Mode ~= "Mob especifico" then
		-- Nenhum mob do nivel por perto: vai pra area da quest e espera o spawn
		if Config.Farm.QuestPos ~= quest.position then
			Config.Farm.QuestPos = quest.position
			local hrp = getHRP()
			if Config.Farm.TeleportToMob and hrp then
				pcall(function()
					hrp.CFrame = CFrame.new(quest.position + Vector3.new(0, 3, 0))
				end)
			else
				moveTo(quest.position + Vector3.new(0, 3, 0), Config.Farm.Speed)
			end
		end
		task.wait(0.2)
		return
	end
	if target then
		farmTarget(target, function()
			return Config.Farm.Enabled
		end)
	else
		task.wait(0.4)
	end
end)

startLoop("quest", function()
	if not (Config.Farm.Enabled and Config.Farm.AutoQuest) then
		task.wait(0.5)
		return
	end
	startQuest()
	task.wait(5)
end)

startLoop("buso", function()
	if not Config.Farm.AutoBuso then
		task.wait(1)
		return
	end
	invoke("Buso")
	task.wait(2)
end)

startLoop("events", function()
	local any = false
	for _, enabled in pairs(Config.Events) do
		if enabled then
			any = true
			break
		end
	end
	if not any then
		task.wait(0.5)
		return
	end
	local mob, id = findEventTarget()
	if mob then
		farmTarget(mob, function()
			return Config.Events[id] == true
		end)
	else
		task.wait(0.5)
	end
end)

startLoop("chest", function()
	if not Config.Chest.Enabled then
		task.wait(0.3)
		return
	end
	local chest = nearestChest(Config.Chest.Radius)
	if chest then
		collectChest(chest)
		task.wait(Config.Chest.Delay)
	else
		refreshChests(true)
		task.wait(0.6)
	end
end)

startLoop("fruit", function()
	if not Config.Fruit.Enabled then
		task.wait(0.4)
		return
	end
	local fruit = nearestFruit()
	if not fruit then
		task.wait(0.5)
		return
	end
	local fruitName = fruit.Instance.Name
	fruitCooldown[fruit.Instance] = os.clock()
	moveTo(fruit.Part.Position + Vector3.new(0, 3, 0), Config.Fruit.Speed)
	if firetouchinterest then
		local hrp = getHRP()
		if hrp then
			pcall(function()
				firetouchinterest(hrp, fruit.Part, 0)
			end)
			task.wait(0.05)
			pcall(function()
				firetouchinterest(hrp, fruit.Part, 1)
			end)
		end
	else
		local hrp = getHRP()
		if hrp then
			hrp.CFrame = fruit.Part.CFrame
		end
	end
	interact(fruit.Instance)
	task.wait(0.4)
	if Config.Fruit.Notify and not fruit.Part.Parent then
		notify("Fruta coletada", fruitName, "apple", 4)
	end
end)

startLoop("roll", function()
	if not Config.Roll.Enabled then
		task.wait(1)
		return
	end
	if busyAction then
		task.wait(0.5)
		return
	end
	if getBeli() < Config.Roll.MinBeli then
		task.wait(2)
		return
	end
	local fruit = buyRandomFruit()
	if fruit and Config.Roll.Notify then
		notify("Rolagem", "Saiu: " .. fruit, "dice-5", 5)
	end
	if fruit and isWantedFruit(fruit) then
		Config.Roll.Enabled = false
		notify("Rolagem", "Fruta desejada encontrada: " .. fruit, "party-popper", 8)
	end
	task.wait(1)
end)

startLoop("reroll", function()
	if not Config.Roll.Reroll then
		task.wait(1)
		return
	end
	invoke("BlackbeardReward", "Fruit", "2")
	task.wait(6)
end)

--=====================================================================
-- 11. TEMA VERMELHO / PRETO (Rayfield Gen 2)
--=====================================================================
-- Tema proprio do hub: so os tons vermelho/preto do MK4. O que nao for
-- passado aqui fica no padrao da Rayfield (os strokes sao derivados do
-- fill quando nao vem no tema).
local MK4_RED = Color3.fromHex("#c81e1e")
local MK4_THEME = {
	WindowColor = ColorSequence.new(Color3.fromHex("#0b0505")),
	ShadowColor = Color3.fromHex("#000000"),
	SurfaceStroke = Color3.fromHex("#3b0f0f"),
	CornerRoundness = UDim.new(0, 10),
	ElementCornerRadius = UDim.new(0, 8),
	PillCornerRadius = UDim.new(0, 8),
	ContentColor = Color3.fromHex("#f6e9e9"),
	TitlingColor = Color3.fromHex("#ffffff"),
	ActionColor = Color3.fromHex("#ff4d4d"),
	ElementTextHoverColor = Color3.fromHex("#ffffff"),
	ElementStroke = Color3.fromHex("#3b0f0f"),
	ElementStrokeHover = MK4_RED,
	ElementGradient = ColorSequence.new(Color3.fromHex("#1a0606")),
	TabColor = Color3.fromHex("#f6e9e9"),
	TabBackground = ColorSequence.new(Color3.fromHex("#140404")),
	TabStroke = ColorSequence.new(Color3.fromHex("#3b0f0f")),
	AccentColor = MK4_RED,
	AccentStroke = Color3.fromHex("#ff3b3b"),
	AccentGlow = 0.35,
	SliderBackground = Color3.fromHex("#1a0606"),
	SliderBackgroundHover = Color3.fromHex("#240808"),
	SliderProgress = ColorSequence.new(Color3.fromHex("#ff3b3b")),
	SliderHandle = Color3.fromHex("#ff3b3b"),
	ToggleTrack = Color3.fromHex("#1a0606"),
	ToggleKnobOff = Color3.fromHex("#8d6a6a"),
	FieldBackground = Color3.fromHex("#140404"),
	FieldGlow = MK4_RED,
	PlaceholderColor = Color3.fromHex("#8d6a6a"),
	DropdownHighlight = MK4_RED,
}

--=====================================================================
-- 11.1 ICONE DO HUB
--=====================================================================
-- A arte fica em assets/mk4-icon.png. O Roblox nao aceita imagem local,
-- entao sem upload o script desenha o emblema MK4 em codigo (sempre
-- aparece). Pra usar a arte de verdade: Creator Dashboard > Decals >
-- upload do PNG, e cole o id abaixo (ex: "rbxassetid://1234567890").
local ICON_ASSET_ID = ""

local function hubIcon(size)
	local frame = Instance.new("Frame")
	frame.Size = size or UDim2.fromOffset(96, 96)
	frame.BackgroundColor3 = Color3.fromHex("#0b0505")
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 22)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("#ff3b3b")
	stroke.Thickness = 3
	stroke.Transparency = 0.15
	stroke.Parent = frame
	if ICON_ASSET_ID ~= "" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = ICON_ASSET_ID
		img.ScaleType = Enum.ScaleType.Crop
		img.Parent = frame
		local ic = Instance.new("UICorner")
		ic.CornerRadius = UDim.new(0, 22)
		ic.Parent = img
	else
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.Text = "MK4"
		text.TextColor3 = Color3.fromHex("#ff3b3b")
		text.TextScaled = true
		text.Parent = frame
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 16)
		pad.PaddingRight = UDim.new(0, 16)
		pad.PaddingTop = UDim.new(0, 24)
		pad.PaddingBottom = UDim.new(0, 30)
		pad.Parent = text
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new(0.5, 0, 1, -14)
		bar.Size = UDim2.new(0.5, 0, 0, 4)
		bar.BackgroundColor3 = Color3.fromHex("#ff3b3b")
		bar.BorderSizePixel = 0
		bar.Parent = frame
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(1, 0)
		bc.Parent = bar
	end
	return frame
end

-- Splash curta com o icone enquanto o hub monta a interface
pcall(function()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MK4HubxSplash"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9999
	local coreOk, core = pcall(function()
		return game:GetService("CoreGui")
	end)
	gui.Parent = (coreOk and core) or LP:WaitForChild("PlayerGui")

	local badge = hubIcon(UDim2.fromOffset(150, 150))
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.5, 0.45)
	badge.Parent = gui

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0.45, 88)
	label.Size = UDim2.fromOffset(220, 26)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = "MK4 HUBX  |  BLOX FRUITS GEN"
	label.TextColor3 = Color3.fromHex("#f6e9e9")
	label.TextSize = 18
	label.Parent = gui

	task.delay(2.4, function()
		pcall(function()
			local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(badge, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, info, { TextTransparency = 1 }):Play()
		end)
		task.wait(0.5)
		pcall(function()
			gui:Destroy()
		end)
	end)
end)

--=====================================================================
-- 12. INTERFACE (Rayfield Gen 2)
--=====================================================================
local windowProps = {
	name = "MK4 Hubx | Blox Fruits Gen",
	subtitle = "Sem key  |  auto farm  |  bau  |  frutas",
	theme = MK4_THEME,
	sidebarLayout = true,
	profile = "MK4 Hubx",
	showName = "MK4 Hubx",
}
if ICON_ASSET_ID ~= "" then
	windowProps.icon = ICON_ASSET_ID
	windowProps.showIcon = ICON_ASSET_ID
end

local windowOk, Window = pcall(function()
	return Rayfield:CreateWindow(windowProps)
end)
if not windowOk or not Window then
	return warn("[MK4 Hubx] Nao foi possivel criar a janela da Rayfield: " .. tostring(Window))
end
RF_Window = Window

local FarmTab = Window:CreateTab({ name = "Farm" })
local EventTab = Window:CreateTab({ name = "Events" })
local ChestTab = Window:CreateTab({ name = "Bau" })
local FruitTab = Window:CreateTab({ name = "Frutas" })
local UtilTab = Window:CreateTab({ name = "Utilitarios" })

-- ---------------------------- FARM ----------------------------
FarmTab:CreateSection({ name = "Auto Farm" })

FarmTab:CreateToggle({
	name = "Auto Farm",
	description = "Flutua em cima da cabeca do NPC e mata com o M1 real",
	flag = "AutoFarm",
	value = false,
	callback = function(state)
		Config.Farm.Enabled = state
		notify("Auto Farm", state and "Ligado" or "Desligado", nil, 3)
	end,
})

FarmTab:CreateToggle({
	name = "Flutuar em cima do mob",
	description = "Voa/flutua ate em cima da cabeca do NPC (fluxo que funciona no Blox)",
	flag = "HoverAbove",
	value = true,
	callback = function(state)
		Config.Farm.TeleportToMob = state
	end,
})

FarmTab:CreateSlider({
	name = "Altura acima da cabeca",
	description = "Studs acima da cabeca do NPC",
	flag = "HoverHeight",
	range = { 1, 10 },
	increment = 1,
	value = 3,
	suffix = " studs",
	callback = function(value)
		Config.Farm.HoverHeight = value
	end,
})

FarmTab:CreateDropdown({
	name = "Modo",
	flag = "FarmMode",
	options = { "Mais proximo", "Mob especifico" },
	value = "Mais proximo",
	callback = function(option)
		Config.Farm.Mode = option
	end,
})

local mobNames = { "Nenhum" }
for _, mob in ipairs(collectMobs()) do
	if not table.find(mobNames, mob.Name) then
		mobNames[#mobNames + 1] = mob.Name
	end
end

local mobDropdown = FarmTab:CreateDropdown({
	name = "Mob",
	description = "Use 'Atualizar lista' se o mob nao aparecer",
	flag = "FarmMob",
	options = mobNames,
	value = "Nenhum",
	callback = function(option)
		Config.Farm.Mob = option == "Nenhum" and "" or option
	end,
})

FarmTab:CreateButton({
	name = "Atualizar lista de mobs",
	callback = function()
		local names = { "Nenhum" }
		for _, mob in ipairs(collectMobs()) do
			if not table.find(names, mob.Name) then
				names[#names + 1] = mob.Name
			end
		end
		pcall(function()
			mobDropdown:Refresh(names)
		end)
		notify("Mobs", ("%d mobs encontrados"):format(#names - 1), nil, 4)
	end,
})

FarmTab:CreateSlider({
	name = "Raio de busca",
	flag = "FarmRadius",
	range = { 50, 4000 },
	increment = 10,
	value = 800,
	callback = function(value)
		Config.Farm.Radius = value
	end,
})

FarmTab:CreateSlider({
	name = "Velocidade do teleporte",
	flag = "FarmSpeed",
	range = { 20, 400 },
	increment = 5,
	value = 130,
	callback = function(value)
		Config.Farm.Speed = value
	end,
})

FarmTab:CreateSlider({
	name = "Delay de ataque",
	description = "Menor = mais rapido",
	flag = "FarmDelay",
	range = { 0.05, 1 },
	increment = 0.01,
	value = 0.15,
	callback = function(value)
		Config.Farm.AttackDelay = value
	end,
})

FarmTab:CreateToggle({
	name = "Fast Attack",
	flag = "FastAttack",
	value = true,
	callback = function(state)
		Config.Farm.FastAttack = state
	end,
})

FarmTab:CreateToggle({
	name = "Auto Buso Haki",
	description = "Reinvoca o Busoshoku a cada 2s",
	flag = "AutoBuso",
	value = false,
	callback = function(state)
		Config.Farm.AutoBuso = state
	end,
})

FarmTab:CreateSection({ name = "Anti Kill" })

FarmTab:CreateToggle({
	name = "Anti Kill",
	description = "Vida baixa: sobe/afasta 20+ studs e espera 10s antes de voltar",
	flag = "AntiKill",
	value = true,
	callback = function(state)
		Config.Farm.AntiKill = state
	end,
})

FarmTab:CreateSlider({
	name = "Vida para fugir",
	description = "Porcentagem da vida maxima que dispara a fuga",
	flag = "AntiKillPercent",
	range = { 5, 60 },
	increment = 1,
	value = 20,
	suffix = " %",
	callback = function(value)
		Config.Farm.AntiKillPercent = value
	end,
})

FarmTab:CreateSlider({
	name = "Distancia da fuga",
	description = "Studs que ele sobe e se afasta do mob (minimo 20)",
	flag = "AntiKillDistance",
	range = { 20, 120 },
	increment = 5,
	value = 20,
	suffix = " studs",
	callback = function(value)
		Config.Farm.AntiKillDistance = value
	end,
})

FarmTab:CreateSlider({
	name = "Espera antes de voltar",
	description = "Segundos parado no ar antes de voltar pro farm (minimo 10)",
	flag = "AntiKillCooldown",
	range = { 10, 60 },
	increment = 1,
	value = 10,
	suffix = " s",
	callback = function(value)
		Config.Farm.AntiKillCooldown = value
	end,
})

FarmTab:CreateSection({ name = "Combate" })

FarmTab:CreateDropdown({
	name = "Metodo de ataque",
	description = "Auto testa tudo e trava no que tira vida. O padrao e o remote RE/RegisterHit",
	flag = "AttackMethod",
	options = { "Auto (detectar)", "Remote RE/RegisterHit", "CombatFramework", "Tool:Activate", "CommF Attack" },
	value = "Auto (detectar)",
	callback = function(option)
		Config.Farm.AttackMethod = option
		-- escolha manual manda: so volta a detectar quando voce pedir
		Config.Farm.Verified = option ~= "Auto (detectar)"
		dbg.detection = ""
		notify("Combate", "Metodo: " .. option, nil, 4)
	end,
})

FarmTab:CreateToggle({
	name = "Combat tweak (ataque rapido real)",
	description = "Ajusta o CombatFramework: cooldown 0, increment e hitbox",
	flag = "CombatTweak",
	value = true,
	callback = function(state)
		Config.Farm.CombatTweak = state
	end,
})

FarmTab:CreateSlider({
	name = "Increment",
	description = "Quantos hits por ativacao o CombatFramework manda",
	flag = "Increment",
	range = { 1, 20 },
	increment = 1,
	value = 4,
	callback = function(value)
		Config.Farm.AttackIncrement = value
	end,
})

FarmTab:CreateSlider({
	name = "Hitbox",
	description = "Alcance do golpe",
	flag = "Hitbox",
	range = { 30, 500 },
	increment = 10,
	value = 150,
	callback = function(value)
		Config.Farm.HitboxMagnitude = value
	end,
})

FarmTab:CreateToggle({
	name = "Auto Equip",
	description = "Equipa arma da mochila se nenhuma estiver na mao",
	flag = "AutoEquip",
	value = true,
	callback = function(state)
		Config.Farm.AutoEquip = state
	end,
})

FarmTab:CreateToggle({
	name = "Detectar ataque automaticamente",
	description = "Testa os metodos e trava no que tira vida do mob",
	flag = "AutoDetect",
	value = true,
	callback = function(state)
		Config.Farm.AutoDetect = state
	end,
})

FarmTab:CreateButton({
	name = "Detectar metodo agora",
	description = "Dispara cada metodo e mede o dano no mob mais proximo",
	callback = function()
		Config.Farm.DetectTries = 0
		Config.Farm.Verified = false
		dbg.detects = 0
		task.spawn(function()
			detectBestMethod()
		end)
	end,
})

FarmTab:CreateButton({
	name = "Testar ataque",
	description = "Ataca o mob mais proximo uma vez (conferir no jogo)",
	callback = function()
		local mob = nearestMob(Config.Farm.Radius)
		if mob then
			clickAttack(mob)
			notify("Combate", "Ataque enviado em " .. mob.Name .. " (" .. methodLabel() .. ")", nil, 4)
		else
			notify("Combate", "Nenhum mob atacavel no raio", nil, 4)
		end
	end,
})

FarmTab:CreateButton({
	name = "Testar golpe e dano (HUD)",
	description = "Dispara 8 golpes no NPC mais perto e mostra na tela o caminho + a vida perdida",
	callback = function()
		task.spawn(function()
			damageProbe()
		end)
	end,
})

FarmTab:CreateSection({ name = "Quest" })

FarmTab:CreateToggle({
	name = "Auto Quest",
	description = "Mantem a quest sempre iniciada (loop)",
	flag = "AutoQuest",
	value = false,
	callback = function(state)
		Config.Farm.AutoQuest = state
	end,
})

FarmTab:CreateText({
	name = "Quest automatica por nivel",
	text = "Usa a tabela de quests do mar atual (id + index): o hub escolhe pelo seu nivel e mantem sempre ativa.",
})

FarmTab:CreateButton({
	name = "Iniciar quest do meu nivel",
	description = "Mostra qual quest foi escolhida",
	callback = function()
		local quest = startQuest()
		if quest then
			notify("Quest", ("%s (%s) - nivel %d"):format(quest.mob, quest.id, Config.Farm.QuestLevel), nil, 6)
		else
			notify("Quest", "Mar nao reconhecido, use o botao manual abaixo", nil, 5)
		end
	end,
})

FarmTab:CreateButton({
	name = "Ir para a area da quest",
	callback = function()
		task.spawn(function()
			local quest = questForLevel()
			if quest then
				moveTo(quest.position + Vector3.new(0, 3, 0), Config.Farm.Speed)
			else
				notify("Quest", "Nenhuma quest encontrada para o seu nivel", nil, 5)
			end
		end)
	end,
})

FarmTab:CreateButton({
	name = "Abandonar quest",
	callback = function()
		invoke("AbandonQuest")
		notify("Quest", "Quest abandonada", nil, 3)
	end,
})

-- ---------------------------- EVENTS ----------------------------
EventTab:CreateSection({ name = "Auto Events" })
EventTab:CreateText({
	name = "Loop de eventos",
	text = "O hub procura os mobs do evento no mapa e engaja automaticamente enquanto o toggle estiver ligado.",
})

for _, id in ipairs({ "SeaBeast", "Elite", "Factory", "CursedShip", "GhostShip", "DoughKing", "Darkbeard", "Kitsune" }) do
	local data = EVENT_TARGETS[id]
	EventTab:CreateToggle({
		name = data.label,
		description = "Procurar e atacar automaticamente",
		flag = "Event" .. id,
		value = false,
		callback = function(state)
			Config.Events[id] = state
			if state then
				Config.Farm.EventsEnabled = true
			end
		end,
	})
end

EventTab:CreateSection({ name = "Invocar / Iniciar" })

EventTab:CreateButton({
	name = "Invocar Darkbeard",
	description = "Precisa do Fist of Darkness",
	callback = function()
		invoke("Darkbeard", "Summon")
		fireRemote("Darkbeard")
		notify("Darkbeard", "Invocacao enviada", nil, 5)
	end,
})

EventTab:CreateButton({
	name = "Invocar Dough King",
	callback = function()
		invoke("DoughKing", "Summon")
		notify("Dough King", "Invocacao enviada", nil, 5)
	end,
})

EventTab:CreateButton({
	name = "Iniciar Factory Raid",
	description = "Precisa da chave da fabrica",
	callback = function()
		invoke("FactoryRaid", "Start")
		fireOn(REMOTES.Raids, "Factory")
		notify("Factory", "Tentativa de inicio enviada", nil, 5)
	end,
})

EventTab:CreateButton({
	name = "Iniciar Raid (Remotes.Raids)",
	description = "Usa o RemoteEvent Raids do jogo",
	callback = function()
		local ok = fireOn(REMOTES.Raids)
		notify("Raids", ok and "Raids:FireServer() enviado" or "Remote Raids nao encontrado", nil, 5)
	end,
})

EventTab:CreateButton({
	name = "Entrar na Cursed Ship",
	callback = function()
		invoke("CursedShip", "Enter")
		notify("Cursed Ship", "Tentativa de entrada enviada", nil, 5)
	end,
})

EventTab:CreateButton({
	name = "Ir para Ghost Ship",
	callback = function()
		invoke("GhostShip", "Enter")
		notify("Ghost Ship", "Tentativa de entrada enviada", nil, 5)
	end,
})

-- ---------------------------- BAU ----------------------------
ChestTab:CreateSection({ name = "Auto Bau" })

ChestTab:CreateToggle({
	name = "Auto Coletar Baus",
	description = "Loop continuo: voa ate os baus e coleta",
	flag = "ChestEnabled",
	value = false,
	callback = function(state)
		Config.Chest.Enabled = state
		if state then
			refreshChests(true)
			notify("Auto Bau", ("Ligado - %d baus no mapa"):format(#chestCache), nil, 4)
		end
	end,
})

ChestTab:CreateToggle({
	name = "Usar Remotes.Chest",
	description = "Dispara o remote oficial de bau alem do touch",
	flag = "ChestRemote",
	value = true,
	callback = function(state)
		Config.Chest.UseRemote = state
	end,
})

ChestTab:CreateToggle({
	name = "Teleporte instantaneo",
	description = "Recomendado: alcanca baus longe sem cair no caminho",
	flag = "ChestInstant",
	value = true,
	callback = function(state)
		Config.Chest.Instant = state
	end,
})

ChestTab:CreateToggle({
	name = "So baus ativos (CanTouch)",
	description = "Ignora bau ja coletado que ainda esta no mapa",
	flag = "ChestOnlyActive",
	value = true,
	callback = function(state)
		Config.Chest.OnlyActive = state
	end,
})

ChestTab:CreateDropdown({
	name = "Tipo de bau",
	description = "Chest1 Prata / Chest2 Ouro / Chest3 Diamante",
	flag = "ChestGrade",
	options = { "Todos", "Prata", "Ouro", "Diamante" },
	value = "Todos",
	callback = function(option)
		Config.Chest.Grade = option
	end,
})

ChestTab:CreateSlider({
	name = "Raio de busca",
	flag = "ChestRadius",
	range = { 50, 3000 },
	increment = 10,
	value = 500,
	callback = function(value)
		Config.Chest.Radius = value
	end,
})

ChestTab:CreateSlider({
	name = "Velocidade",
	flag = "ChestSpeed",
	range = { 20, 400 },
	increment = 5,
	value = 170,
	callback = function(value)
		Config.Chest.Speed = value
	end,
})

ChestTab:CreateSlider({
	name = "Delay entre baus",
	flag = "ChestDelay",
	range = { 0.05, 2 },
	increment = 0.05,
	value = 0.15,
	callback = function(value)
		Config.Chest.Delay = value
	end,
})

ChestTab:CreateButton({
	name = "Escanear baus",
	callback = function()
		refreshChests(true)
		notify("Auto Bau", ("%d baus encontrados"):format(#chestCache), nil, 4)
	end,
})

ChestTab:CreateButton({
	name = "Coletar o mais proximo",
	callback = function()
		task.spawn(function()
			local chest = nearestChest(Config.Chest.Radius)
			if chest then
				collectChest(chest)
			else
				notify("Auto Bau", "Nenhum bau no raio configurado", nil, 4)
			end
		end)
	end,
})

ChestTab:CreateButton({
	name = "Testar coleta de bau",
	description = "Mostra o bau encontrado e se ele sumiu depois do touch",
	callback = function()
		refreshChests(true)
		local chest = nearestChest(Config.Chest.Radius)
		if not chest then
			notify("Auto Bau", ("Nenhum bau no raio (%d candidatos no mapa)"):format(#chestCache), nil, 6)
			print("[MK4 Hubx] bau: nenhum candidato. cache =", #chestCache)
			return
		end
		task.spawn(function()
			print("[MK4 Hubx] bau escolhido:", chest.Part:GetFullName())
			print("[MK4 Hubx] real (TouchInterest/prompt):", tostring(chest.Real))
			print("[MK4 Hubx] firetouchinterest disponivel:", tostring(firetouchinterest ~= nil))
			collectChest(chest)
			task.wait(0.4)
			local stillThere = chest.Part.Parent ~= nil
			print("[MK4 Hubx] bau ainda no mapa depois do touch:", tostring(stillThere))
			notify("Auto Bau", stillThere and "Bau NAO saiu - veja o console (F9)" or "Bau coletado com sucesso", nil, 7)
		end)
	end,
})

-- ---------------------------- FRUTAS ----------------------------
FruitTab:CreateSection({ name = "Auto Frutas" })

FruitTab:CreateToggle({
	name = "Auto Coletar Frutas",
	description = "Loop continuo de coleta",
	flag = "FruitEnabled",
	value = false,
	callback = function(state)
		Config.Fruit.Enabled = state
	end,
})

FruitTab:CreateToggle({
	name = "Avisar no canto da tela",
	flag = "FruitNotify",
	value = true,
	callback = function(state)
		Config.Fruit.Notify = state
	end,
})

FruitTab:CreateSlider({
	name = "Velocidade",
	flag = "FruitSpeed",
	range = { 20, 400 },
	increment = 5,
	value = 140,
	callback = function(value)
		Config.Fruit.Speed = value
	end,
})

FruitTab:CreateButton({
	name = "Escanear frutas no chao",
	callback = function()
		local fruits = scanFruits()
		notify("Frutas", ("%d frutas no chao"):format(#fruits), nil, 4)
	end,
})

FruitTab:CreateSection({ name = "Rolar / Comprar Frutas" })

FruitTab:CreateToggle({
	name = "Auto Rolar Frutas (Cousin)",
	description = "Loop de compra ate achar uma fruta desejada",
	flag = "RollEnabled",
	value = false,
	callback = function(state)
		Config.Roll.Enabled = state
		if state then
			notify("Rolagem", "Ligado - comprando frutas aleatorias", nil, 4)
		end
	end,
})

FruitTab:CreateSlider({
	name = "Beli minimo",
	flag = "RollMinBeli",
	range = { 0, 50000000 },
	increment = 50000,
	value = 1000000,
	callback = function(value)
		Config.Roll.MinBeli = value
	end,
})

FruitTab:CreateDropdown({
	name = "Frutas desejadas",
	description = "Para quando encontrar uma dessas",
	flag = "RollWanted",
	multiSelect = true,
	options = {
		"Kitsune",
		"Leopard",
		"Dough",
		"Dragon",
		"Yeti",
		"Gas",
		"Venom",
		"Shadow",
		"Control",
		"Spirit",
		"Mammoth",
		"T-Rex",
		"Buddha",
		"Portal",
		"Rumble",
	},
	value = {},
	callback = function(option)
		Config.Roll.Wanted = {}
		if type(option) == "table" then
			for _, name in ipairs(option) do
				Config.Roll.Wanted[name] = true
			end
		elseif type(option) == "string" then
			Config.Roll.Wanted[option] = true
		end
	end,
})

FruitTab:CreateButton({
	name = "Comprar 1 fruta aleatoria agora",
	callback = function()
		pcall(function()
			invokeOn(REMOTES.GetFruitData, "Cousin")
		end)
		local fruit = buyRandomFruit()
		notify("Rolagem", fruit and ("Saiu: " .. fruit) or "Compra nao concluida (Beli insuficiente?)", nil, 5)
	end,
})

FruitTab:CreateToggle({
	name = "Auto Reroll (Blackbeard)",
	description = "Precisa do reward do Blackbeard liberado",
	flag = "RollReroll",
	value = false,
	callback = function(state)
		Config.Roll.Reroll = state
	end,
})

FruitTab:CreateButton({
	name = "Testar SpinGacha",
	description = "Dispara RE/SpinGacha (experimental)",
	callback = function()
		local ok = fireOn(REMOTES.SpinGacha)
		notify("SpinGacha", ok and "Evento enviado" or "SpinGacha nao encontrado", nil, 5)
	end,
})

-- ---------------------------- UTILITARIOS ----------------------------
UtilTab:CreateSection({ name = "Teleporte" })

local function playerNames()
	local names = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LP then
			names[#names + 1] = player.Name
		end
	end
	if #names == 0 then
		names[1] = "Nenhum"
	end
	return names
end

local targetPlayer = "Nenhum"
local playerDropdown = UtilTab:CreateDropdown({
	name = "Jogador",
	flag = "TargetPlayer",
	options = playerNames(),
	value = "Nenhum",
	callback = function(option)
		targetPlayer = option
	end,
})

UtilTab:CreateButton({
	name = "Atualizar jogadores",
	callback = function()
		pcall(function()
			playerDropdown:Refresh(playerNames())
		end)
	end,
})

UtilTab:CreateButton({
	name = "Teleportar para o jogador",
	callback = function()
		local player = Players:FindFirstChild(targetPlayer)
		local hrp = getHRP()
		if player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") and hrp then
			hrp.CFrame = player.Character.HumanoidRootPart.CFrame * CFrame.new(0, 3, 5)
		else
			notify("Teleporte", "Jogador invalido", nil, 4)
		end
	end,
})

UtilTab:CreateButton({
	name = "Ir para o mob mais proximo",
	callback = function()
		task.spawn(function()
			local mob = nearestMob(Config.Farm.Radius)
			if mob then
				moveTo(mob.Root.Position + Vector3.new(0, 3, 0), Config.Farm.Speed)
			else
				notify("Teleporte", "Nenhum mob no raio", nil, 4)
			end
		end)
	end,
})

UtilTab:CreateButton({
	name = "Voltar ao spawn",
	callback = function()
		local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
		local hrp = getHRP()
		if spawn and hrp then
			hrp.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
		end
	end,
})

UtilTab:CreateSection({ name = "Servidor" })

UtilTab:CreateButton({
	name = "Server Hop",
	callback = serverHop,
})

UtilTab:CreateButton({
	name = "Reconectar",
	description = "Usa Remotes.DoRejoin quando disponivel",
	callback = rejoin,
})

UtilTab:CreateToggle({
	name = "Anti-AFK",
	flag = "AntiAfk",
	value = true,
	callback = function(state)
		Config.Misc.AntiAfk = state
		applyAntiAfk()
	end,
})

UtilTab:CreateToggle({
	name = "Noclip",
	description = "Atravessa paredes (util pra chegar em baus/quests)",
	flag = "Noclip",
	value = false,
	callback = function(state)
		Config.Misc.Noclip = state
	end,
})

UtilTab:CreateButton({
	name = "Entrar no time Piratas",
	description = "CommF_:InvokeServer(\"SetTeam\", \"Pirates\")",
	callback = function()
		invoke("SetTeam", "Pirates")
		notify("Time", "SetTeam Pirates enviado", nil, 4)
	end,
})

UtilTab:CreateSection({ name = "Tema" })

UtilTab:CreateDropdown({
	name = "Tema",
	description = "MK4 Red = vermelho / preto",
	flag = "UiTheme",
	options = { "MK4 Red", "Default", "Cobalt", "Ember", "Amethyst", "Frost", "Rose" },
	value = "MK4 Red",
	callback = function(option)
		pcall(function()
			Window:ChangeTheme(option == "MK4 Red" and MK4_THEME or option:lower())
		end)
	end,
})

UtilTab:CreateSection({ name = "MK4 Hubx | Blox Fruits Gen" })

UtilTab:CreateText({
	name = "MK4 Hubx | Blox Fruits Gen",
	text = "Sem key. Interface Rayfield Gen 2 com tema vermelho/preto e icone proprio. O auto farm voa ate em cima da cabeca do NPC e bate em loop com UM caminho de golpe: o remote RE/RegisterHit (o pacote que o CombatFramework manda quando o golpe acerta). O auto-detect testa remote, CombatFramework, tool:Activate e CommF, mede a vida do NPC e trava no que tira vida. Como no celular nao tem F9, o HUD no topo da tela mostra o metodo em uso, o dano do ultimo golpe e o dano total. Kill aura removida: o Blox tem anti-cheat pra ela. Anti Kill: com a vida abaixo do limite ele sobe e se afasta 20+ studs e espera 10s antes de voltar. Se o ponto errar, ele testa alturas e deslocamentos laterais sozinho e trava no que tira vida. Arte do icone: assets/mk4-icon.png no repositorio.",
})

UtilTab:CreateSection({ name = "Debug / Remote Spy" })

UtilTab:CreateToggle({
	name = "Remote Spy",
	description = "Printa os remotes usados no console (F9)",
	flag = "RemoteSpy",
	value = false,
	callback = function(state)
		if state and not installRemoteSpy() then
			return
		end
		spyEnabled = state
		if state then
			notify("Remote Spy", "Ligado - veja o console (F9)", nil, 5)
		end
	end,
})

UtilTab:CreateButton({
	name = "Remotes detectados",
	description = "Lista o que o dump confirmou e o que existe agora",
	callback = function()
		for name, remote in pairs(REMOTES) do
			print(("[MK4 Hubx] %s: %s"):format(name, remote and tostring(remote:GetFullName()) or "AUSENTE"))
		end
		if LoopErrors and next(LoopErrors) then
			for name, count in pairs(LoopErrors) do
				print(("[MK4 Hubx] loop %s: %d erros"):format(name, count))
			end
		end
		notify("MK4 Hubx", "Lista impressa no console (F9)", nil, 4)
	end,
})

UtilTab:CreateButton({
	name = "Diagnostico de combate",
	description = "Mostra arma equipada e se o CombatFramework foi achado",
	callback = function()
		local tool = getWeapon()
		print("[MK4 Hubx] arma equipada:", tool and tool.Name or "NENHUMA")
		print("[MK4 Hubx] CombatFramework:", getCombatController() and "OK (tweak ativo)" or "NAO ENCONTRADO")
		print("[MK4 Hubx] metodo de ataque:", Config.Farm.AttackMethod, "verificado:", tostring(Config.Farm.Verified))
		print("[MK4 Hubx] executor tem getreg/getfenv:", tostring(getreg ~= nil), tostring(getfenv ~= nil))
		print("[MK4 Hubx] mobs atacaveis no mapa:", #collectMobs(true))
		notify("MK4 Hubx", "Diagnostico impresso no console (F9)", nil, 5)
	end,
})

UtilTab:CreateButton({
	name = "Estado do hub",
	callback = function()
		print("[MK4 Hubx] Farm:", Config.Farm.Enabled, "| flutuar:", Config.Farm.TeleportToMob, "| altura:", Config.Farm.HoverHeight)
		local tool = equippedMelee()
		print("[MK4 Hubx] melee equipada:", tool and tool.Name or "NENHUMA (dano nao aplica)")
		print("[MK4 Hubx] raio de busca:", Config.Farm.Radius, "| hitbox:", Config.Farm.HitboxMagnitude)
		print("[MK4 Hubx] dispositivo:", IS_TOUCH and "celular (toque)" or "PC (mouse/teclado)", "| metodo escolhido:", Config.Farm.AttackMethod)
		print("[MK4 Hubx] golpes enviados:", dbg.swings, "| golpes que tiraram vida:", dbg.dmgHits, "| hits do cliente:", dbg.hits)
		print("[MK4 Hubx] dano no NPC: ultimo -", dbg.lastDamage or 0, "| total -", dbg.damage or 0)
		print("[MK4 Hubx] farm -> alvo:", dbg.lastTarget or "nenhum")
		print("[MK4 Hubx] voo:", dbg.fly or "?", "| auto-ajuste:", dbg.tune or "?")
		print("[MK4 Hubx] ponto que tirou vida:", dbg.win or "nenhum ainda", "| travado:", farmTune.lock and "SIM" or "nao")
		print("[MK4 Hubx] ultimo golpe saiu por:", dbg.reason ~= "" and dbg.reason or "nenhum ainda", "| dist da cabeca:", dbg.gap and ("%.1f studs"):format(dbg.gap) or "?")
		print("[MK4 Hubx] golpes totais:", dbg.swings, "| anti kill:", dbg.antiKill or "?", "(limite:", (Config.Farm.AntiKillPercent or 20) .. "%, distancia:", (Config.Farm.AntiKillDistance or 20) .. " studs, espera:", (Config.Farm.AntiKillCooldown or 10) .. "s)")
		print("[MK4 Hubx] caminho do golpe:", dbg.lastPath ~= "" and dbg.lastPath or "nenhum", "| erro do golpe:", dbg.swingErr ~= "" and dbg.swingErr or "nenhum")
		print("[MK4 Hubx] pontos testados:", (#TUNE_OFFSETS) .. " combinacoes de altura/frente/lado")
		print("[MK4 Hubx] hit hook (Util do cliente):", tostring(hitHookOk), "| metodo:", methodLabel())
		print("[MK4 Hubx] Bau:", Config.Chest.Enabled, "Frutas:", Config.Fruit.Enabled, "Roll:", Config.Roll.Enabled)
		print("[MK4 Hubx] Beli:", getBeli())
		notify("MK4 Hubx", "Estado impresso no console (F9)", nil, 4)
	end,
})

UtilTab:CreateButton({
	name = "Descarregar hub",
	description = "Para todos os loops e fecha a interface",
	callback = function()
		for name in pairs(Loops) do
			Loops[name] = nil
		end
		Config.Farm.Enabled = false
		Config.Chest.Enabled = false
		Config.Fruit.Enabled = false
		Config.Roll.Enabled = false
		Config.Roll.Reroll = false
		for id in pairs(Config.Events) do
			Config.Events[id] = false
		end
		if antiAfkConn then
			pcall(function()
				antiAfkConn:Disconnect()
			end)
		end
		pcall(function()
			Window:Unload()
		end)
		print("[MK4 Hubx] Hub descarregado.")
	end,
})

--=====================================================================
-- 13. START
--=====================================================================
buildHud()
notify("MK4 Hubx | Blox Fruits Gen", "carregado - Rayfield Gen 2, tema vermelho e farm flutuando", nil, 6)
