-- RX HUB - CARREGAMENTO GRADUAL
-- Xeno
-- Carrega por etapas, com pausas. O progresso vai para hub_log.txt (pasta workspace do Xeno).
-- Teclas: H hitboxes | N nomes | G auto mob | J arvores | M menu | F6 descarregar

-- ===== ESPERA O JOGO CARREGAR (evita crash ao entrar/trocar de servidor) =====
if not game:IsLoaded() then
    game.Loaded:Wait()
end
do
    local P = game:GetService("Players")
    local t0 = os.clock()
    while os.clock() - t0 < 45 do
        local lp = P.LocalPlayer
        local char = lp and lp.Character
        if char and char:FindFirstChild("HumanoidRootPart") and lp:FindFirstChildOfClass("PlayerGui")
            and workspace.CurrentCamera then
            break
        end
        task.wait(0.5)
    end
end
-- autoexec + fila do teleporte ao mesmo tempo: so a primeira execucao continua
do
    local ok, g = pcall(function() return getgenv and getgenv() end)
    if ok and type(g) == "table" then
        if g.RXHUB_BOOT and os.clock() - g.RXHUB_BOOT < 30 then
            return
        end
        g.RXHUB_BOOT = os.clock()
    end
end

----------------------------------------------------------------
-- CONFIGURACOES
----------------------------------------------------------------
local CFG = {}
CFG.VERSION = "v18.12-1445" -- aparece no titulo: confira se carregou a versao nova
CFG.STAGE_DELAY = 0.4           -- pausa entre etapas do carregamento
CFG.ITEM_DELAY = 0.05           -- pausa entre itens do menu

CFG.RANGE = 300                -- ESP: distancia maxima (studs)
CFG.MAX_OBJECTS = 250           -- ESP: quantos objetos no maximo (os mais perto primeiro)
CFG.MAX_CREATE_PER_CYCLE = 80   -- ESP: quantos cria por atualizacao (evita travar)
CFG.UPDATE_RATE = 0.25
CFG.MAX_PART_SIZE = 200

CFG.MOB_NAMES = {"GreenSlime", "BlueSlime", "PinkSlime", "OrangeSlime",
    "Skeleton", "SkeletonArcher", "SkeletonKnight"}
-- bosses: ficam de fora do Auto Mob; o Auto Boss usa a mesma mecanica so com eles
CFG.BOSS_NAMES = {"Morten", "Nutcracker"}
CFG.Boss = {on = false, status = nil,
    -- nomes aceitos (normalizados): o boss do Natal vem como "NutcrackerBoss"
    keys = {morten = "Morten", mortenboss = "Morten", bossmorten = "Morten",
        nutcrackerboss = "Nutcracker", bossnutcracker = "Nutcracker"},
    minionKeys = {greennutcracker = "GreenNutcracker"},
    order = {"Nutcracker", "Morten"}, -- sem boss carregado: vai para a arena do primeiro ligado
    -- cada boss com as SUAS configuracoes e a SUA arena
    cfg = {
        Morten = {label = "Morten", on = true, area = "ruins",
            arena = {"Ruins", "BossPlatform"}, arenaOnly = true,
            weapon = "scepter", distMagic = 22, distSword = 6, orbit = true, sideTime = 3, aimHead = true},
        Nutcracker = {label = "NutcrackerBoss", on = true, area = "ruins",
            arena = {"Ruins", "Toyland", "BossFightPlatform"}, arenaOnly = true,
            weapon = "scepter", distMagic = 22, distSword = 6, orbit = true, sideTime = 3, aimHead = true,
            minionsFirst = true, minionRange = 80},
    }}
-- auto executar de novo ao trocar de servidor (queue_on_teleport)
CFG.AutoExec = {on = true, url = "https://raw.githubusercontent.com/yreflexdev/RXHub/main/RXHub.lua", file = "RXHub_autoexec.json", queued = false,
    delay = 12}
pcall(function()
    if isfile and readfile and isfile(CFG.AutoExec.file) then
        local d = game:GetService("HttpService"):JSONDecode(readfile(CFG.AutoExec.file))
        if type(d) == "table" then
            CFG.AutoExec.on = d.on ~= false
            CFG.AutoExec.delay = tonumber(d.delay) or CFG.AutoExec.delay
            if type(d.url) == "string" and d.url ~= "" and not d.url:find("73eTVcwT", 1, true) then
                CFG.AutoExec.url = d.url
            end
        end
    end
end)
function CFG.AutoExec.save()
    if not writefile then return end
    pcall(function()
        writefile(CFG.AutoExec.file, game:GetService("HttpService"):JSONEncode(
            {on = CFG.AutoExec.on, url = CFG.AutoExec.url, delay = CFG.AutoExec.delay}))
    end)
end
function CFG.AutoExec.queueFn()
    return queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
        or (fluxus and fluxus.queue_on_teleport)
end
-- codigo que roda no servidor novo: espera o jogo, o personagem e mais X segundos,
-- depois baixa o hub (link raw) ou le o RXHub.lua; tudo protegido com pcall
function CFG.AutoExec.code()
    local A = CFG.AutoExec
    local url = A.url ~= "" and A.url or (CFG.Weather and CFG.Weather.url) or ""
    local src
    if url:match("^https?://") then
        src = string.format('local ok, s = pcall(function() return game:HttpGet(%q .. "?t=" .. tostring(tick())) end)', url)
    elseif isfile and isfile("RXHub.lua") then
        src = 'local ok, s = pcall(readfile, "RXHub.lua")'
    end
    if not src then return nil end
    return table.concat({
        "task.spawn(function()",
        " if not game:IsLoaded() then game.Loaded:Wait() end",
        " local P = game:GetService('Players')",
        " local t0 = os.clock()",
        " repeat task.wait(0.5)",
        "  local lp = P.LocalPlayer",
        "  local c = lp and lp.Character",
        " until (c and c:FindFirstChild('HumanoidRootPart') and lp:FindFirstChildOfClass('PlayerGui')) or os.clock() - t0 > 60",
        " task.wait(" .. tostring(A.delay) .. ")",
        " " .. src,
        " if ok and type(s) == 'string' then",
        "  local f, e = loadstring(s)",
        "  if f then pcall(f) else warn('[RX HUB] erro: ' .. tostring(e)) end",
        " else warn('[RX HUB] nao baixou o script') end",
        "end)",
    }, "\n")
end

-- coloca o script na fila do proximo servidor (uma vez so)
function CFG.AutoExec.queue(force)
    local A = CFG.AutoExec
    if A.queued or not (A.on or force) then return A.queued end
    local q = A.queueFn()
    local code = A.code()
    if not q or not code then return false end
    local ok = pcall(q, code)
    A.queued = ok
    return ok
end

-- webhook (Discord) + entrar em servidor pelo JobId
CFG.Hook = {url = "", onFound = true, onEach = false, mention = false, found = {},
    file = "RXHub_webhook.json"}
pcall(function()
    if isfile and readfile and isfile(CFG.Hook.file) then
        local d = game:GetService("HttpService"):JSONDecode(readfile(CFG.Hook.file))
        if type(d) == "table" then
            local H = CFG.Hook
            H.url = type(d.url) == "string" and d.url or ""
            H.onFound = d.onFound ~= false
            H.onEach = d.onEach == true
            H.mention = d.mention == true
            H.found = type(d.found) == "table" and d.found or {}
        end
    end
end)
-- clima: procura servidor com o clima escolhido (estado salvo para continuar depois do teleporte)
CFG.Weather = {target = "Aurora", hunting = false, waitTime = 10, url = "https://raw.githubusercontent.com/yreflexdev/RXHub/main/RXHub.lua", visited = {}, history = {},
    file = "RXHub_weather.json"}
pcall(function()
    if isfile and readfile and isfile(CFG.Weather.file) then
        local d = game:GetService("HttpService"):JSONDecode(readfile(CFG.Weather.file))
        if type(d) == "table" then
            local W = CFG.Weather
            W.target = type(d.target) == "string" and d.target or W.target
            W.hunting = d.hunting == true
            W.waitTime = tonumber(d.waitTime) or W.waitTime
            if type(d.url) == "string" and d.url ~= "" and not d.url:find("73eTVcwT", 1, true) then
                W.url = d.url
            end
            W.visited = type(d.visited) == "table" and d.visited or {}
            W.history = type(d.history) == "table" and d.history or {}
        end
    end
end)
-- desvio dos ataques do boss (aprende sozinho; salvo em RXHub_boss_aprendizado.json)
CFG.BDodge = {on = true, manual = false, jump = true, file = "RXHub_boss_aprendizado.json",
    margin = 3, lead = 0.8, watchRadius = 120, dodgeDist = 12, dodgeTime = 0.45,
    MIN_MARGIN = 1.5, MAX_MARGIN = 10, MAX_LEAD = 2, sigs = {},
    dashSpeed = 70, MAX_DASH = 150, emergency = 0.4, dashUntil = 0,
    -- ataques do NutcrackerBoss (vistos no relatorio): sempre perigosos
    KNOWN = {CannonShell = {kind = "proj"}, CannonMark = {kind = "zone"},
        CannonBlast = {kind = "zone"}, LungeLane = {kind = "lane"}},
    -- coisas que nao sao ataque
    IGNORE_NAMES = {RespawnFocus = true, ViewAnchor = true, ShotBurst = true, CannonMuzzle = true},
    IGNORE_PARENTS = {Viewmodel = true}}
function CFG.isBoss(name)
    return name == "Morten" or name == "Nutcracker"
end
-- onde cada mob vive (para ir pelo portal quando ele nao esta carregado)
CFG.MOB_AREAS = {Skeleton = "ruins", SkeletonArcher = "ruins", SkeletonKnight = "ruins"}
CFG.SEARCH_RANGE = 0            -- distancia maxima para procurar slimes (0 = mapa todo)
CFG.KEEP_DISTANCE = 2.5         -- espaco minimo ate a borda do slime (para nao tomar hit)
CFG.ATTACK_RANGE = 5            -- espaco maximo ate a borda do slime para conseguir bater
CFG.SWORD_HIT_DIST = 10         -- espada: comeca a bater quando o mob estiver a ate X studs (da borda)
CFG.DODGE = true                -- recua quando o slime vem para cima
CFG.DODGE_SPEED = 2.5           -- velocidade (studs/s) do slime vindo que ja faz recuar
CFG.DODGE_TIME = 0.25           -- tempo minimo de recuo depois que o perigo passa
CFG.DODGE_LEARN = true          -- tomou hit: aumenta a distancia segura sozinho
CFG.MAGIC_KEEP = 12             -- cetro: distancia minima do slime
CFG.MAGIC_RANGE = 35            -- cetro: distancia maxima para lancar a magia
CFG.ATTACK_DELAY = 0.1
CFG.SCAN_INTERVAL = 2           -- segundos entre buscas completas de mobs
CFG.SCAN_CHUNK = 2000           -- objetos verificados por frame na busca
CFG.TARGET_TIMEOUT = 15         -- segundos atacando o mesmo mob antes de desistir
CFG.MAX_ROUTE_SEGMENTS = 60     -- maximo de pedacos da linha da rota
CFG.ROUTE_COLOR = Color3.fromRGB(80, 200, 255)
----------------------------------------------------------------
-- LOG (console + area de transferencia + arquivo)
----------------------------------------------------------------
local logBuffer = ""
local logPending = false
local clip = setclipboard or toclipboard
local Console = {lines = {}}   -- aba CONSOLE (funcoes definidas mais abaixo)

local function log(msg)
    print("[HUB] " .. msg)
    logBuffer = logBuffer .. msg .. "\n"
    if Console.push then
        local m = tostring(msg)
        pcall(Console.push, (m:find("ERRO", 1, true) and "ERRO") or "LOG", m)
    end

    -- buffer limitado (antes crescia sem fim e era copiado/salvo a cada linha)
    if #logBuffer > 20000 then
        logBuffer = logBuffer:sub(-15000)
    end
    -- grava no arquivo no maximo 1x por segundo (fora do momento da chamada)
    if writefile and not logPending then
        logPending = true
        task.delay(1, function()
            logPending = false
            pcall(writefile, "hub_log.txt", logBuffer)
        end)
    end
end

local loadFailed = false

local function stage(name, fn)
    if loadFailed then
        return false
    end

    log("Carregando: " .. name)
    task.wait(CFG.STAGE_DELAY)

    local ok, err = pcall(fn)

    if ok then
        log("OK: " .. name)
    else
        loadFailed = true
        log("ERRO em " .. name .. ": " .. tostring(err))
        warn("[HUB] Carregamento parou em: " .. name)
        if clip then pcall(clip, logBuffer) end
    end

    return ok
end

log("=== RX HUB iniciando ===")

----------------------------------------------------------------
-- ESTADO
----------------------------------------------------------------
local Players, UIS, Workspace, PathfindingService
local player

local env = {}
local running = true
local unloaded = false

local hitboxesEnabled = false
local namesEnabled = false
local Tree = {enabled = false} -- auto farm de arvores
local Move = {}                 -- speed manual e funcoes do combate
local farmEnabled = false
local autoSprint = true
local weaponMode = "sword"       -- "sword" (espada) ou "scepter" (cetro): equipa a melhor do modo
local showRoute = true
local menuVisible = true

local VIM                -- VirtualInputManager (clique e teclas simulados)
local routeFolder        -- linha da rota
local routeParts = {}
local sprinting = false
local lastMethod = "-"

local elements = {}
local connections = {}

local mobSet, selectedMobs = {}, {}
local mobs = {}
local scanning = false
local lastScan = 0

local gui, menu, sidebar, content, visuals
local pages, tabButtons, pageBuilders, pageBuilt = {}, {}, {}, {}
local tabOrder = 0

local espStatus, farmStatus
local hitToggle, nameToggle, farmToggle

local function normalizeName(name)
    return (name:lower():gsub("[%s_%-]", ""):gsub("%d+$", ""))
end

for _, name in ipairs(CFG.MOB_NAMES) do
    mobSet[normalizeName(name)] = name
    selectedMobs[name] = true
end

-- nome do mob na lista (aceita "Green Slime", "GreenSlime2" etc.)
local function mobNameOf(obj)
    return mobSet[normalizeName(obj.Name)]
end

local COLORS = {
    bg = Color3.fromRGB(17, 19, 27),
    header = Color3.fromRGB(26, 29, 41),
    side = Color3.fromRGB(22, 25, 35),
    item = Color3.fromRGB(31, 35, 49),
    itemHover = Color3.fromRGB(39, 44, 61),
    stroke = Color3.fromRGB(48, 54, 74),
    accent = Color3.fromRGB(92, 140, 255),
    accent2 = Color3.fromRGB(150, 110, 255),
    on = Color3.fromRGB(72, 199, 128),
    off = Color3.fromRGB(64, 70, 90),
    danger = Color3.fromRGB(205, 70, 80),
    text = Color3.fromRGB(236, 239, 247),
    sub = Color3.fromRGB(150, 160, 185),
    info = Color3.fromRGB(26, 32, 50),
}

local TweenService = game:GetService("TweenService")
local FAST = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(connections, connection)
    return connection
end

local function corner(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 6)
    c.Parent = obj
end

local function stroke(obj, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or COLORS.stroke
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = obj
    return s
end

local function padding(obj, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, l or 0)
    p.PaddingRight = UDim.new(0, r or l or 0)
    p.PaddingTop = UDim.new(0, t or 0)
    p.PaddingBottom = UDim.new(0, b or t or 0)
    p.Parent = obj
    return p
end

local function tween(obj, props)
    local ok = pcall(function()
        TweenService:Create(obj, FAST, props):Play()
    end)
    if not ok then
        for k, v in pairs(props) do
            obj[k] = v
        end
    end
end

-- muda a cor de fundo quando o mouse passa por cima
local function hover(obj, normal, over)
    connect(obj.MouseEnter, function()
        tween(obj, {BackgroundColor3 = over})
    end)
    connect(obj.MouseLeave, function()
        tween(obj, {BackgroundColor3 = normal})
    end)
end

----------------------------------------------------------------
-- COMPONENTES DO MENU (criados aos poucos)
----------------------------------------------------------------
local pageOrder = {}

local function nextOrder(page)
    task.wait(CFG.ITEM_DELAY)
    pageOrder[page] = (pageOrder[page] or 0) + 1
    return pageOrder[page]
end

local function makeSection(page, text)
    local order = nextOrder(page)

    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 24)
    holder.BackgroundTransparency = 1
    holder.LayoutOrder = order

    local bar = Instance.new("Frame")
    bar.Size = UDim2.fromOffset(3, 12)
    bar.Position = UDim2.new(0, 0, 0.5, -4)
    bar.BackgroundColor3 = COLORS.accent
    bar.BorderSizePixel = 0
    bar.Parent = holder
    corner(bar, 2)

    local label = Instance.new("TextLabel")
    label.AutomaticSize = Enum.AutomaticSize.X
    label.Size = UDim2.new(0, 0, 1, 0)
    label.Position = UDim2.fromOffset(10, 4)
    label.BackgroundTransparency = 1
    label.Text = text:upper():gsub("á", "Á"):gsub("é", "É"):gsub("í", "Í"):gsub("ó", "Ó")
        :gsub("ú", "Ú"):gsub("ã", "Ã"):gsub("õ", "Õ"):gsub("ç", "Ç"):gsub("â", "Â"):gsub("ê", "Ê")
    label.TextColor3 = COLORS.text
    label.Font = Enum.Font.GothamBlack
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = holder

    local line = Instance.new("Frame")
    line.AnchorPoint = Vector2.new(1, 0)
    line.Size = UDim2.new(1, -18, 0, 1)
    line.Position = UDim2.new(1, 0, 0.5, 2)
    line.BackgroundColor3 = COLORS.stroke
    line.BackgroundTransparency = 0.4
    line.BorderSizePixel = 0
    line.ZIndex = 0
    line.Parent = holder

    -- a linha comeca depois do texto
    local function fit()
        local w = label.AbsoluteSize.X + 18
        line.Size = UDim2.new(1, -w, 0, 1)
    end
    connect(label:GetPropertyChangedSignal("AbsoluteSize"), fit)

    holder.Parent = page
    task.defer(fit)
    return label
end

local function makeToggle(page, text, default, callback)
    local order = nextOrder(page)

    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 34)
    row.BackgroundColor3 = COLORS.item
    row.Text = ""
    row.AutoButtonColor = false
    row.LayoutOrder = order
    corner(row, 8)
    stroke(row, COLORS.stroke, 1, 0.5)
    hover(row, COLORS.item, COLORS.itemHover)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -70, 1, 0)
    label.Position = UDim2.fromOffset(12, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = COLORS.text
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Parent = row

    local track = Instance.new("Frame")
    track.Size = UDim2.fromOffset(40, 20)
    track.Position = UDim2.new(1, -52, 0.5, -10)
    track.BorderSizePixel = 0
    track.Parent = row
    corner(track, 10)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(16, 16)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    knob.Parent = track
    corner(knob, 8)

    local state = default

    local function render(instant)
        local props = {BackgroundColor3 = state and COLORS.on or COLORS.off}
        local kpos = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
        if instant then
            track.BackgroundColor3 = props.BackgroundColor3
            knob.Position = kpos
        else
            tween(track, props)
            tween(knob, {Position = kpos})
        end
        label.TextColor3 = state and COLORS.text or COLORS.sub
    end

    local control = {row = row, label = label}

    function control.set(value, silent)
        state = value
        render()
        if not silent then
            callback(state)
        end
    end

    function control.get()
        return state
    end

    connect(row.MouseButton1Click, function()
        control.set(not state)
    end)

    render(true)
    row.Parent = page
    return control
end

local function makeCheckbox(page, text, default, callback)
    local order = nextOrder(page)

    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 32)
    row.BackgroundColor3 = COLORS.item
    row.Text = ""
    row.AutoButtonColor = false
    row.LayoutOrder = order
    corner(row, 8)
    stroke(row, COLORS.stroke, 1, 0.5)
    hover(row, COLORS.item, COLORS.itemHover)

    local box = Instance.new("TextLabel")
    box.Size = UDim2.fromOffset(18, 18)
    box.Position = UDim2.new(0, 10, 0.5, -9)
    box.BorderSizePixel = 0
    box.Font = Enum.Font.GothamBold
    box.TextSize = 12
    box.TextColor3 = Color3.new(1, 1, 1)
    box.Parent = row
    corner(box, 5)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -44, 1, 0)
    label.Position = UDim2.fromOffset(36, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = COLORS.text
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Parent = row

    local state = default

    local function render()
        tween(box, {BackgroundColor3 = state and COLORS.accent or COLORS.off})
        box.Text = state and "X" or ""
    end

    connect(row.MouseButton1Click, function()
        state = not state
        render()
        callback(state)
    end)

    box.BackgroundColor3 = state and COLORS.accent or COLORS.off
    render()
    row.Parent = page
end

local function makeButton(page, text, color, callback)
    local order = nextOrder(page)
    local base = color or COLORS.item

    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, 0, 0, 34)
    button.BackgroundColor3 = base
    button.Text = text
    button.TextColor3 = COLORS.text
    button.Font = Enum.Font.GothamBold
    button.TextSize = 12
    button.AutoButtonColor = false
    button.LayoutOrder = order
    corner(button, 8)
    stroke(button, color and base:Lerp(Color3.new(1, 1, 1), 0.25) or COLORS.stroke, 1, 0.4)
    hover(button, base, base:Lerp(Color3.new(1, 1, 1), 0.12))
    button.Parent = page

    connect(button.MouseButton1Click, callback)
    return button
end

local function makeInput(page, text, default, callback)
    local order = nextOrder(page)

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 34)
    row.BackgroundColor3 = COLORS.item
    row.LayoutOrder = order
    corner(row, 8)
    stroke(row, COLORS.stroke, 1, 0.5)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -116, 1, 0)
    label.Position = UDim2.fromOffset(12, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = COLORS.text
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Parent = row

    local box = Instance.new("TextBox")
    box.Size = UDim2.fromOffset(94, 24)
    box.Position = UDim2.new(1, -102, 0.5, -12)
    box.BackgroundColor3 = COLORS.bg
    box.Text = tostring(default)
    box.PlaceholderText = "auto"
    box.TextColor3 = COLORS.text
    box.Font = Enum.Font.GothamBold
    box.TextSize = 12
    box.ClearTextOnFocus = false
    box.Parent = row
    corner(box, 6)
    local boxStroke = stroke(box, COLORS.stroke, 1, 0)

    connect(box.Focused, function()
        tween(boxStroke, {Color = COLORS.accent})
    end)
    connect(box.FocusLost, function()
        tween(boxStroke, {Color = COLORS.stroke})
        callback(box.Text, box)
    end)

    row.Parent = page
    return box
end

-- lista suspensa: clica no cabecalho para abrir/fechar.
-- Retorna o corpo (passe ele no lugar da pagina para colocar itens dentro)
-- e uma funcao para mudar o texto da direita do cabecalho.
local function makeDropdown(page, title, startOpen)
    local order = nextOrder(page)

    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 0)
    holder.AutomaticSize = Enum.AutomaticSize.Y
    holder.BackgroundColor3 = COLORS.side
    holder.BorderSizePixel = 0
    holder.LayoutOrder = order
    corner(holder, 10)
    local holderStroke = stroke(holder, COLORS.stroke, 1, 0.3)

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = holder

    local header = Instance.new("TextButton")
    header.Size = UDim2.new(1, 0, 0, 38)
    header.BackgroundColor3 = COLORS.item
    header.Text = ""
    header.AutoButtonColor = false
    header.LayoutOrder = 1
    header.Parent = holder
    corner(header, 10)
    hover(header, COLORS.item, COLORS.itemHover)

    local arrow = Instance.new("TextLabel")
    arrow.Size = UDim2.fromOffset(20, 20)
    arrow.Position = UDim2.new(0, 10, 0.5, -10)
    arrow.BackgroundTransparency = 1
    arrow.Text = ">"
    arrow.TextColor3 = COLORS.accent
    arrow.Font = Enum.Font.GothamBlack
    arrow.TextSize = 14
    arrow.Parent = header

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -130, 1, 0)
    titleLabel.Position = UDim2.fromOffset(34, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = title
    titleLabel.TextColor3 = COLORS.text
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextSize = 12
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
    titleLabel.Parent = header

    local badge = Instance.new("TextLabel")
    badge.AutomaticSize = Enum.AutomaticSize.X
    badge.Size = UDim2.fromOffset(0, 20)
    badge.AnchorPoint = Vector2.new(1, 0.5)
    badge.Position = UDim2.new(1, -10, 0.5, 0)
    badge.BackgroundColor3 = COLORS.accent
    badge.BackgroundTransparency = 0.8
    badge.Text = ""
    badge.TextColor3 = COLORS.accent
    badge.Font = Enum.Font.GothamBold
    badge.TextSize = 11
    badge.Parent = header
    corner(badge, 10)
    padding(badge, 8, 8, 0, 0)

    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.BackgroundTransparency = 1
    body.LayoutOrder = 2
    body.Visible = false
    body.Parent = holder
    padding(body, 8, 8, 6, 8)

    local bodyLayout = Instance.new("UIListLayout")
    bodyLayout.Padding = UDim.new(0, 5)
    bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
    bodyLayout.Parent = body

    local open = false
    local function setOpen(v)
        open = v
        body.Visible = v
        tween(arrow, {Rotation = v and 90 or 0})
        tween(holderStroke, {Color = v and COLORS.accent or COLORS.stroke})
    end
    connect(header.MouseButton1Click, function()
        setOpen(not open)
    end)
    setOpen(startOpen == true)

    holder.Parent = page

    local function setBadge(text)
        badge.Text = text
        badge.Visible = text ~= nil and text ~= ""
    end
    setBadge("")
    return body, setBadge
end

-- cartao de descricao / status
-- style: "info" (padrao), "status" (verde, texto que muda) ou "warn" (aviso)
local INFO_STYLES = {
    info = {icon = "i", color = COLORS.accent, title = "INFO"},
    status = {icon = "•", color = COLORS.on, title = "STATUS"},
    warn = {icon = "!", color = Color3.fromRGB(240, 180, 70), title = "ATENÇÃO"},
    remote = {icon = "R", color = COLORS.accent2, title = "REQUEST FIXO"},
}

local function makeInfo(page, text, style)
    local order = nextOrder(page)
    local st = INFO_STYLES[style or "info"] or INFO_STYLES.info

    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = COLORS.info:Lerp(st.color, 0.06)
    card.BorderSizePixel = 0
    card.LayoutOrder = order
    corner(card, 8)
    stroke(card, st.color, 1, 0.65)

    local grad = Instance.new("UIGradient")
    grad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(1, 0.35),
    })
    grad.Parent = card

    -- faixa colorida na esquerda
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 3, 1, -12)
    bar.Position = UDim2.fromOffset(0, 6)
    bar.BackgroundColor3 = st.color
    bar.BorderSizePixel = 0
    bar.Parent = card
    corner(bar, 2)

    -- icone redondo
    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.fromOffset(20, 20)
    icon.Position = UDim2.fromOffset(12, 10)
    icon.BackgroundColor3 = st.color
    icon.BackgroundTransparency = 0.8
    icon.Text = st.icon
    icon.TextColor3 = st.color
    icon.Font = Enum.Font.GothamBlack
    icon.TextSize = st.icon == "•" and 18 or 12
    icon.Parent = card
    corner(icon, 10)

    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, -44, 0, 0)
    body.Position = UDim2.fromOffset(40, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.BackgroundTransparency = 1
    body.Parent = card
    padding(body, 0, 10, 9, 10)

    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0, 2)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = body

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 12)
    title.BackgroundTransparency = 1
    title.Text = st.title
    title.TextColor3 = st.color
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 9
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.LayoutOrder = 1
    title.Parent = body

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 0, 0)
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = COLORS.text
    label.TextTransparency = 0.12
    label.Font = Enum.Font.Gotham
    label.TextSize = 12
    label.LineHeight = 1.15
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.LayoutOrder = 2
    label.Parent = body

    card.Parent = page
    return label
end

-- ===== KEYBINDS (salvas no executor) + CAIXINHA DE ATIVOS =====
CFG.Binds = {list = {}, byId = {}, capturing = nil, showActive = true, file = "RXHub_keybinds.json", saved = {}}

do
    local B = CFG.Binds
    local Http = game:GetService("HttpService")

    -- carrega as teclas salvas (se o executor tiver readfile)
    pcall(function()
        if isfile and readfile and isfile(B.file) then
            local data = Http:JSONDecode(readfile(B.file))
            if type(data) == "table" then
                B.saved = type(data.keys) == "table" and data.keys or {}
                if data.showActive ~= nil then B.showActive = data.showActive and true or false end
            end
        end
    end)

    function B.save()
        if not writefile then return end
        local keys = {}
        for _, b in ipairs(B.list) do
            keys[b.id] = b.key and b.key.Name or "None"
        end
        pcall(function()
            writefile(B.file, Http:JSONEncode({keys = keys, showActive = B.showActive}))
        end)
    end

    function B.keyText(b)
        return b.key and b.key.Name or "Nenhuma"
    end

    -- nome do toggle com a tecla do lado: "Hitboxes [H]"
    function B.refreshLabel(b)
        if b.control and b.control.label then
            b.control.label.Text = b.name .. (b.key and (" [" .. b.key.Name .. "]") or "")
        end
        if b.button then
            b.button.Text = B.keyText(b)
        end
    end

    -- registra uma funcao: control (toggle com set/get) ou action (funcao)
    function B.add(id, name, control, defaultKey, action)
        local b = {id = id, name = name, control = control, action = action}
        local saved = B.saved[id]
        local keyName = saved or defaultKey
        if keyName and keyName ~= "None" then
            pcall(function() b.key = Enum.KeyCode[keyName] end)
        end
        b.default = defaultKey
        table.insert(B.list, b)
        B.byId[id] = b
        B.refreshLabel(b)
        return b
    end

    function B.setKey(b, key)
        -- a mesma tecla nao pode ficar em duas funcoes
        if key then
            for _, o in ipairs(B.list) do
                if o ~= b and o.key == key then
                    o.key = nil
                    B.refreshLabel(o)
                end
            end
        end
        b.key = key
        B.refreshLabel(b)
        B.save()
    end

    function B.resetAll()
        for _, b in ipairs(B.list) do
            b.key = nil
            if b.default then
                pcall(function() b.key = Enum.KeyCode[b.default] end)
            end
            B.refreshLabel(b)
        end
        B.save()
    end

    -- tecla apertada: retorna true se usou
    function B.onKey(input)
        if B.capturing then
            local b = B.capturing
            B.capturing = nil
            if input.KeyCode == Enum.KeyCode.Escape then
                B.refreshLabel(b) -- cancelou
            elseif input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
                B.setKey(b, nil) -- sem tecla
            else
                B.setKey(b, input.KeyCode)
            end
            return true
        end
        for _, b in ipairs(B.list) do
            if b.key and b.key == input.KeyCode then
                if b.control then
                    b.control.set(not b.control.get())
                elseif b.action then
                    task.spawn(b.action)
                end
                return true
            end
        end
        return false
    end

    -- linha da aba CONFIG: nome + botao com a tecla (clica e aperta a nova tecla)
    function B.makeRow(page, b)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 34)
        row.BackgroundColor3 = COLORS.item
        row.LayoutOrder = nextOrder(page)
        corner(row, 8)
        stroke(row, COLORS.stroke, 1, 0.5)

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -120, 1, 0)
        label.Position = UDim2.fromOffset(12, 0)
        label.BackgroundTransparency = 1
        label.Text = b.name
        label.TextColor3 = COLORS.text
        label.Font = Enum.Font.GothamMedium
        label.TextSize = 12
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.Parent = row

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.fromOffset(96, 24)
        btn.Position = UDim2.new(1, -104, 0.5, -12)
        btn.BackgroundColor3 = COLORS.bg
        btn.AutoButtonColor = false
        btn.TextColor3 = COLORS.accent
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.Text = B.keyText(b)
        btn.Parent = row
        corner(btn, 6)
        stroke(btn, COLORS.stroke, 1, 0.3)
        b.button = btn

        connect(btn.MouseButton1Click, function()
            if B.capturing and B.capturing ~= b then
                B.refreshLabel(B.capturing)
            end
            B.capturing = b
            btn.Text = "aperte a tecla..."
        end)
        row.Parent = page
    end

    -- caixinha na tela com o que esta ligado
    function B.makeOverlay(parent)
        local box = Instance.new("Frame")
        box.Name = "RXAtivos"
        box.AnchorPoint = Vector2.new(1, 0)
        box.Position = UDim2.new(1, -12, 0, 12)
        box.Size = UDim2.fromOffset(180, 0)
        box.AutomaticSize = Enum.AutomaticSize.Y
        box.BackgroundColor3 = COLORS.bg
        box.BackgroundTransparency = 0.15
        box.Active = false
        box.Visible = false
        box.Parent = parent
        corner(box, 8)
        stroke(box, COLORS.stroke, 1, 0.3)

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 6)
        pad.PaddingBottom = UDim.new(0, 6)
        pad.PaddingLeft = UDim.new(0, 10)
        pad.PaddingRight = UDim.new(0, 10)
        pad.Parent = box

        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0, 2)
        layout.Parent = box

        local title = Instance.new("TextLabel")
        title.Size = UDim2.new(1, 0, 0, 16)
        title.BackgroundTransparency = 1
        title.Text = "RX HUB • ATIVO"
        title.TextColor3 = COLORS.accent
        title.Font = Enum.Font.GothamBold
        title.TextSize = 11
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.LayoutOrder = 0
        title.Parent = box

        local lines = {}
        local function update()
            local active = {}
            for _, b in ipairs(B.list) do
                if b.control and b.control.get() then
                    table.insert(active, b)
                end
            end
            box.Visible = B.showActive and #active > 0
            for i, b in ipairs(active) do
                local l = lines[i]
                if not l then
                    l = Instance.new("TextLabel")
                    l.Size = UDim2.new(1, 0, 0, 15)
                    l.BackgroundTransparency = 1
                    l.TextColor3 = COLORS.on
                    l.Font = Enum.Font.GothamMedium
                    l.TextSize = 11
                    l.TextXAlignment = Enum.TextXAlignment.Left
                    l.TextTruncate = Enum.TextTruncate.AtEnd
                    l.LayoutOrder = i
                    l.Parent = box
                    lines[i] = l
                end
                l.Text = "● " .. b.name .. (b.key and ("  [" .. b.key.Name .. "]") or "")
                l.Visible = true
            end
            for i = #active + 1, #lines do
                lines[i].Visible = false
            end
        end
        task.spawn(function()
            while not unloaded and box.Parent do
                pcall(update)
                task.wait(0.3)
            end
        end)
    end
end


-- ABAS: o conteudo so e criado quando voce clica na aba pela primeira vez
local tabIndicators = {}

local function selectTab(name)
    for tabName, page in pairs(pages) do
        local active = (tabName == name)
        page.Visible = active
        local b = tabButtons[tabName]
        tween(b, {
            BackgroundColor3 = active and COLORS.item or COLORS.side,
            BackgroundTransparency = active and 0 or 1,
            TextColor3 = active and COLORS.text or COLORS.sub,
        })
        if tabIndicators[tabName] then
            tween(tabIndicators[tabName], {BackgroundTransparency = active and 0 or 1})
        end
    end

    if not pageBuilt[name] and pageBuilders[name] then
        pageBuilt[name] = true

        task.spawn(function()
            log("Montando aba " .. name)
            local ok, err = pcall(pageBuilders[name], pages[name])
            if ok then
                log("Aba " .. name .. " pronta")
            else
                log("ERRO na aba " .. name .. ": " .. tostring(err))
            end
        end)
    end
end

-- ordem das abas e titulos das categorias na barra lateral
CFG.TAB_ORDER = {["AUTO MOB"] = 2, ["AUTO BOSS"] = 3, FARM = 4, PLAYER = 5, WEATHER = 6, WEBHOOK = 7, ["FPS BOOST"] = 8, CONFIG = 9, ESP = 21, BUSCA = 22, CONSOLE = 23}

local function makeTabHeader(text, order)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 0, 18)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = COLORS.accent
    label.Font = Enum.Font.GothamBlack
    label.TextSize = 10
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.LayoutOrder = order
    padding(label, 8, 0, 4, 0)
    label.Parent = sidebar
    return label
end

local function makePage(name, builder)
    tabOrder += 1

    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, 0, 0, 29)
    button.BackgroundColor3 = COLORS.side
    button.BackgroundTransparency = 1
    button.AutoButtonColor = false
    button.Text = name
    button.TextColor3 = COLORS.sub
    button.Font = Enum.Font.GothamBold
    button.TextSize = 12
    button.TextXAlignment = Enum.TextXAlignment.Left
    button.LayoutOrder = (CFG.TAB_ORDER and CFG.TAB_ORDER[name]) or (100 + tabOrder)
    corner(button, 8)
    padding(button, 16, 6, 0, 0)
    button.Parent = sidebar

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 3, 0, 16)
    indicator.Position = UDim2.new(0, -10, 0.5, -8)
    indicator.BackgroundColor3 = COLORS.accent
    indicator.BackgroundTransparency = 1
    indicator.BorderSizePixel = 0
    indicator.Parent = button
    corner(indicator, 2)
    tabIndicators[name] = indicator

    connect(button.MouseEnter, function()
        if not pages[name].Visible then
            tween(button, {TextColor3 = COLORS.text})
        end
    end)
    connect(button.MouseLeave, function()
        if not pages[name].Visible then
            tween(button, {TextColor3 = COLORS.sub})
        end
    end)

    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.fromScale(1, 1)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = COLORS.accent
    page.CanvasSize = UDim2.new()
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    padding(page, 2, 10, 4, 10)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page

    page.Parent = content

    pages[name] = page
    tabButtons[name] = button
    pageBuilders[name] = builder

    connect(button.MouseButton1Click, function()
        selectTab(name)
    end)
end

----------------------------------------------------------------
-- ESP
----------------------------------------------------------------
local function ignored(obj)
    if not obj:IsA("BasePart") then
        return true
    end
    if obj.Name:lower() == "handle" then
        return true
    end
    local s = obj.Size
    if s.X > CFG.MAX_PART_SIZE or s.Y > CFG.MAX_PART_SIZE or s.Z > CFG.MAX_PART_SIZE then
        return true
    end
    if obj:FindFirstAncestorOfClass("Accessory") or obj:FindFirstAncestorOfClass("Tool") then
        return true
    end
    return false
end

local function removeObject(obj)
    local data = elements[obj]
    if not data then
        return
    end
    elements[obj] = nil
    if data.gui then pcall(function() data.gui:Destroy() end) end
    if data.box then pcall(function() data.box:Destroy() end) end
end

local function clearAll()
    local list = {}
    for obj in pairs(elements) do
        table.insert(list, obj)
    end
    for _, obj in ipairs(list) do
        removeObject(obj)
    end
end

local function createObject(obj)
    if unloaded or elements[obj] then
        return
    end

    local data = {}

    local ok = pcall(function()
        if namesEnabled then
            local billboard = Instance.new("BillboardGui")
            billboard.Adornee = obj
            billboard.Size = UDim2.fromOffset(140, 20)
            billboard.StudsOffset = Vector3.new(0, obj.Size.Y / 2 + 1, 0)
            billboard.AlwaysOnTop = true
            billboard.MaxDistance = CFG.RANGE + 20
            data.gui = billboard

            local label = Instance.new("TextLabel")
            label.Size = UDim2.fromScale(1, 1)
            label.BackgroundTransparency = 1
            label.Text = obj.Name
            label.TextColor3 = Color3.new(1, 1, 1)
            label.TextStrokeTransparency = 0
            label.TextSize = 12
            label.Font = Enum.Font.GothamBold
            label.Parent = billboard

            billboard.Parent = visuals
        end

        if hitboxesEnabled then
            local box = Instance.new("SelectionBox")
            box.Adornee = obj
            box.Color3 = Color3.fromRGB(255, 60, 60)
            box.LineThickness = 0.03
            box.SurfaceTransparency = 1
            data.box = box
            box.Parent = visuals
        end
    end)

    if ok then
        elements[obj] = data
    else
        if data.gui then pcall(function() data.gui:Destroy() end) end
        if data.box then pcall(function() data.box:Destroy() end) end
    end
end

local params

local function refreshESP()
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not root then
        clearAll()
        return 0
    end

    params.FilterDescendantsInstances = routeFolder and {character, routeFolder} or {character}

    local origin = root.Position
    -- pega bastante peca (a lista vem fora de ordem; depois ordena pela distancia)
    params.MaxParts = math.clamp(CFG.MAX_OBJECTS * 40, 2000, 20000)
    local parts = Workspace:GetPartBoundsInRadius(origin, CFG.RANGE, params)

    local candidates = {}
    local range = CFG.RANGE
    for _, obj in ipairs(parts) do
        if not ignored(obj) then
            local d = (obj.Position - origin).Magnitude
            if d <= range then
                table.insert(candidates, {obj = obj, dist = d})
            end
        end
    end

    table.sort(candidates, function(a, b)
        return a.dist < b.dist
    end)

    local nearby = {}
    local created = 0

    for i = 1, math.min(#candidates, CFG.MAX_OBJECTS) do
        local obj = candidates[i].obj
        nearby[obj] = true
        if not elements[obj] and created < CFG.MAX_CREATE_PER_CYCLE then
            createObject(obj)
            created += 1
        end
    end

    local toRemove = {}
    for obj in pairs(elements) do
        if not nearby[obj] or not obj.Parent then
            table.insert(toRemove, obj)
        end
    end
    for _, obj in ipairs(toRemove) do
        removeObject(obj)
    end

    local count = 0
    for _ in pairs(elements) do
        count += 1
    end
    return count
end

----------------------------------------------------------------
-- FARM
----------------------------------------------------------------
local function setFarmStatus(text)
    if farmStatus then
        farmStatus.Text = text
    end

end

-- busca gradual: percorre o mapa por pastas, poucos objetos por frame
local function scanMobs()
    if scanning then
        return
    end
    scanning = true

    local found = {}
    local stack = {Workspace}
    local checked = 0

    while #stack > 0 do
        if not running or not farmEnabled then
            scanning = false
            return
        end

        local parent = table.remove(stack)
        local ok, children = pcall(function()
            return parent:GetChildren()
        end)

        if ok then
            for _, child in ipairs(children) do
                if mobNameOf(child) and (child:IsA("Model") or child:IsA("BasePart")) then
                    found[child] = true
                elseif not child:IsA("BasePart") or #child:GetChildren() > 0 then
                    -- nao entra dentro dos proprios mobs nem de personagens
                    if not child:FindFirstChildOfClass("Humanoid") or not Players:GetPlayerFromCharacter(child) then
                        table.insert(stack, child)
                    end
                end

                checked += 1
                if checked % CFG.SCAN_CHUNK == 0 then
                    task.wait()
                end
            end
        end
    end

    -- mantem os que chegaram durante a busca
    for obj in pairs(mobs) do
        if obj.Parent and not found[obj] then
            found[obj] = true
        end
    end
    mobs = found
    lastScan = os.clock()
    scanning = false
end

local function getMobPos(obj)
    if obj:IsA("Model") then
        local ok, cf = pcall(function()
            return obj:GetPivot()
        end)
        return ok and cf.Position or nil
    end
    return obj.Position
end

-- mobs ignorados por um tempo (mortos ou presos)
local ignoredMobs = {}

local function ignoreMob(obj, seconds)
    if obj then
        ignoredMobs[obj] = os.clock() + seconds
    end
end

local function isIgnored(obj)
    local untilTime = ignoredMobs[obj]
    if not untilTime then
        return false
    end
    if os.clock() > untilTime then
        ignoredMobs[obj] = nil
        return false
    end
    return true
end

-- verifica de varios jeitos se o mob ainda esta vivo
-- partes que formam o mob: o proprio objeto e os Models dentro dele
-- (no Above o slime e uma Part invisivel "GreenSlime" com o Model "Slime" dentro)
local function mobBodies(obj)
    local bodies = {obj}
    for _, c in ipairs(obj:GetChildren()) do
        if c:IsA("Model") then
            table.insert(bodies, c)
        end
    end
    return bodies
end

local function deadByStats(body)
    -- Humanoid (procura em qualquer nivel)
    local humanoid = body:FindFirstChildWhichIsA("Humanoid", true)
    if humanoid and (humanoid.Health <= 0
        or humanoid:GetState() == Enum.HumanoidStateType.Dead) then
        return true
    end

    -- vida em atributo
    for _, attr in ipairs({"Health", "HP", "health", "hp"}) do
        local v = body:GetAttribute(attr)
        if type(v) == "number" and v <= 0 then
            return true
        end
    end

    -- vida em NumberValue/IntValue
    local hv = body:FindFirstChild("Health") or body:FindFirstChild("HP")
    if hv and (hv:IsA("NumberValue") or hv:IsA("IntValue")) and hv.Value <= 0 then
        return true
    end

    -- atributos comuns de morte
    if body:GetAttribute("Dead") == true or body:GetAttribute("IsDead") == true then
        return true
    end

    return false
end

-- verifica de varios jeitos se o mob ainda esta vivo
local function isAlive(obj)
    if not obj.Parent or not obj:IsDescendantOf(Workspace) then
        return false
    end

    for _, body in ipairs(mobBodies(obj)) do
        if deadByStats(body) then
            return false
        end
    end

    -- visibilidade: conta o objeto E tudo dentro dele
    -- (a hitbox invisivel nao significa que morreu se o modelo de dentro aparece)
    local hasVisual, visible = false, false

    if obj:IsA("BasePart") and obj.Transparency < 0.95 then
        return true
    end

    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("BasePart") then
            hasVisual = true
            if d.Transparency < 0.95 then
                visible = true
                break
            end
        end
    end

    -- tem partes visuais mas todas sumiram = morreu
    if hasVisual and not visible then
        return false
    end

    -- sem partes visuais ainda (longe, nao carregou) = conta como vivo
    return true
end

----------------------------------------------------------------
-- MIRA NO SLIME
----------------------------------------------------------------

-- parte do slime usada para mirar (a maior parte visivel)
local function getAimPart(obj)
    if obj:IsA("BasePart") and obj.Transparency < 0.95 then
        return obj
    end
    if obj:IsA("Model") and obj.PrimaryPart and obj.PrimaryPart.Transparency < 0.95 then
        return obj.PrimaryPart
    end
    local best, bestVol
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("BasePart") and d.Transparency < 0.95 then
            local v = d.Size.X * d.Size.Y * d.Size.Z
            if not bestVol or v > bestVol then
                best, bestVol = d, v
            end
        end
    end
    if not best and obj:IsA("BasePart") then
        return obj
    end
    return best
end

-- o ataque atual e magico? (modo CETRO)
local function isMagicMode()
    return weaponMode == "scepter"
end

local function getRemote(name)
    local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    return folder and folder:FindFirstChild(name)
end

-- avisos do servidor sobre equipamento/mao (preenchido por Equip.onEvent / storePayload)
local Equip = {heldName = nil, lastEvent = 0, events = {}, logged = 0}

----------------------------------------------------------------
-- O SERVIDOR AVISA O QUE FOI EQUIPADO (EquippedChanged / EquipmentChanged)
-- O script escuta esses eventos: e a confirmacao mais confiavel do equipar.
----------------------------------------------------------------

local function compactName(n)
    return (tostring(n):lower():gsub("[%s_%-]", ""))
end

-- junta textos e numeros dos argumentos (ate 2 niveis de tabela)
local function collectArgs(args, strs, nums, depth)
    for _, v in pairs(args) do
        if type(v) == "string" then
            strs[compactName(v)] = true
        elseif type(v) == "number" then
            nums[v] = true
        elseif typeof(v) == "Instance" then
            strs[compactName(v.Name)] = true
        elseif type(v) == "table" and depth < 2 then
            collectArgs(v, strs, nums, depth + 1)
        end
    end
end

function Equip.onEvent(remoteName, ...)
    local args = table.pack(...)
    local strs, nums = {}, {}
    collectArgs(args, strs, nums, 0)
    Equip.lastEvent = os.clock()
    Equip.last = {name = remoteName, strs = strs, nums = nums, t = os.clock()}

    -- formato do Above: EquippedChanged("Axe", "WoodAxe", 0.6, false, nil)
    --   1 = tipo do item (Axe, Pickaxe, Sword...), 2 = item, 3 = tempo entre golpes
    if remoteName == "EquippedChanged" and type(args[1]) == "string" and type(args[2]) == "string" then
        Equip.heldCategory = args[1]
        Equip.categoryOf = Equip.categoryOf or {}
        Equip.categoryOf[args[2]] = args[1]
        Equip.history = Equip.history or {}
        table.insert(Equip.history, {t = os.clock(), item = args[2], cat = args[1]})
        if #Equip.history > 100 then
            table.remove(Equip.history, 1)
        end
        Equip.heldName = args[2]
        if type(args[3]) == "number" and args[3] > 0 and args[3] < 5 then
            Equip.cooldown = args[3]
        end
        Equip.lastEvent = os.clock()
    elseif remoteName == "EquippedChanged" and args[1] == nil and args[2] == nil then
        Equip.heldCategory = nil
        Equip.heldName = false -- mao vazia
    end

    if Equip.logged < 12 then
        Equip.logged += 1
        local parts = {}
        for i = 1, args.n do
            local v = args[i]
            local t = typeof(v)
            if t == "string" then
                parts[i] = string.format("%q", v)
            elseif t == "Instance" then
                local ok, n = pcall(function() return v:GetFullName() end)
                parts[i] = ok and n or "Instance"
            elseif t == "table" then
                local inner, c = {}, 0
                for k, x in pairs(v) do
                    c += 1
                    if c > 8 then table.insert(inner, "...") break end
                    table.insert(inner, tostring(k) .. "=" .. tostring(x))
                end
                parts[i] = "{" .. table.concat(inner, ", ") .. "}"
            else
                parts[i] = t .. "(" .. tostring(v) .. ")"
            end
        end
        log("[SERVIDOR] " .. remoteName .. "(" .. table.concat(parts, ", ") .. ")"
            .. (Equip.heldName and (" -> na mao: " .. tostring(Equip.heldName)) or ""))
    end
end

function Equip.listen()
    -- guarda o ultimo aviso de inventario/hotbar (para achar machado/picareta)
    for _, name in ipairs({"InventoryChanged", "HotbarChanged", "BackpackLayoutChanged", "StorageUpdate",
        "EquipmentChanged"}) do
        local r = getRemote(name)
        if r and r:IsA("RemoteEvent") then
            connect(r.OnClientEvent, function(...)
                pcall(Equip.storePayload, name, ...)
            end)
        end
    end
    -- ProjectileEnded(id, impacto, UserId do dono, numero do tiro)
    local ended = getRemote("ProjectileEnded")
    if ended and ended:IsA("RemoteEvent") then
        connect(ended.OnClientEvent, function(id, hitPos, owner, seq)
            Tree.lastShotEvent = os.clock()
            if owner == player.UserId then
                Move.lastOwnShot = os.clock()
                if type(seq) == "number" then
                    Move.shotSeq = seq
                end
            end
        end)
    end
    for _, name in ipairs({"HitConfirmed", "MeleeImpact", "NodeShattered", "DamageDealt", "BlockBroken"}) do
        local r = getRemote(name)
        if r and r:IsA("RemoteEvent") then
            connect(r.OnClientEvent, function()
                Tree.lastHitEvent = os.clock()
            end)
        end
    end
    for _, name in ipairs({"EquippedChanged", "EquipmentChanged"}) do
        local r = getRemote(name)
        if r and r:IsA("RemoteEvent") then
            connect(r.OnClientEvent, function(...)
                pcall(Equip.onEvent, name, ...)
            end)
            log("   escutando " .. name)
        end
    end
end

----------------------------------------------------------------
-- INVENTARIO: o que voce tem (avisos do servidor + tela da mochila)
----------------------------------------------------------------
Equip.lastPayload = {}
Equip.TIERS = {"gingerbread", "peppermint", "gold", "iron", "stone", "wood"}

function Equip.storePayload(name, ...)
    local p = table.pack(...)
    Equip.lastPayload[name] = p
    -- EquipmentChanged({Weapon="SoulScepter", Pickaxe="WoodSword", Axe="WoodAxe"}, {})
    if name == "EquipmentChanged" and type(p[1]) == "table" then
        Equip.seenItems = Equip.seenItems or {}
        for _, v in pairs(p[1]) do
            if type(v) == "string" then
                Equip.seenItems[v] = true
            end
        end
        Equip.equipment = p[1]
        Equip.ownedCache = {}
        Equip.equipmentExtra = p[2]
        Equip.equipmentT = os.clock()
    end
    Equip.payloadLogs = Equip.payloadLogs or {}
    Equip.payloadLogs[name] = (Equip.payloadLogs[name] or 0) + 1
    if Equip.payloadLogs[name] <= 2 then
        log("Formato do " .. name .. " recebido: " .. Console.args(p))
    end
end

-- itens do tipo (axe/pickaxe) que voce tem
function Equip.findOwned(kind)
    local names = {}
    local function add(n)
        if type(n) == "string" and #n < 60 and CFG.toolMatches(kind, n) then
            names[n] = true
        end
    end
    local function walk(v, depth)
        if type(v) == "table" and depth < 5 then
            for k, x in pairs(v) do
                add(k)
                walk(x, depth + 1)
            end
        else
            add(v)
        end
    end
    for _, key in ipairs({"InventoryChanged", "BackpackLayoutChanged", "HotbarChanged", "StorageUpdate"}) do
        local p = Equip.lastPayload[key]
        if p then
            walk(p, 0)
        end
    end
    -- itens que ja apareceram (na mao, no equipamento ou na hotbar) nesta sessao
    for n in pairs(Equip.seenItems or {}) do add(n) end
    for n in pairs(Equip.categoryOf or {}) do add(n) end
    for _, h in ipairs(Equip.history or {}) do add(h.item) end
    -- tela da mochila: modelos dos itens (fora da hotbar)
    local pg = player:FindFirstChildOfClass("PlayerGui")
    if pg then
        for _, d in ipairs(pg:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("BasePart")) and not d:FindFirstAncestor("AboveHotbar")
                and not d:FindFirstAncestor("WorkspaceHubGradual") then
                add(d.Name)
            end
        end
    end
    -- o melhor material primeiro
    local best, bestRank
    for n in pairs(names) do
        local l = n:lower()
        local rank = #Equip.TIERS + 1
        for i, t in ipairs(Equip.TIERS) do
            if l:find(t, 1, true) then
                rank = i
                break
            end
        end
        if not bestRank or rank < bestRank then
            best, bestRank = n, rank
        end
    end
    return best, names
end

----------------------------------------------------------------
-- AUTO FARM: machado e picareta pelo jeito confirmado no teste
--   RequestSetEquipment("Pickaxe", "WoodPickaxe")  -> coloca no slot
--   RequestEquipSlot("Pickaxe")                    -> segura na mao
----------------------------------------------------------------
Equip.farmNextSet = 0
Equip.farmNextHold = 0
Equip.ownedCache = {}

function Equip.catOf(kind)
    return kind == "pickaxe" and "Pickaxe" or "Axe"
end

-- machado/picareta que voce tem (guardado por 10 s, a busca e pesada)
function Equip.ownedTool(kind)
    local c = Equip.ownedCache[kind]
    if c and os.clock() - c.t < 10 then
        return c.name
    end
    local name = Equip.findOwned(kind)
    Equip.ownedCache[kind] = {name = name, t = os.clock()}
    return name
end

-- o que esta no slot da categoria (pelo EquipmentChanged, ou pelo que esta na mao)
function Equip.slotItem(cat)
    if type(Equip.equipment) == "table" and type(Equip.equipment[cat]) == "string" then
        return Equip.equipment[cat]
    end
    if Equip.heldCategory == cat and type(Equip.heldName) == "string" then
        return Equip.heldName
    end
    return nil
end

-- tem como usar essa ferramenta? (no slot certo ou na mochila)
function Equip.toolAvailable(kind)
    local cur = Equip.slotItem(Equip.catOf(kind))
    if cur and CFG.toolMatches(kind, cur) then
        return cur
    end
    return Equip.ownedTool(kind)
end

-- retorna: {Name = item} ou nil, equipado?
function Equip.farmEquip(kind)
    local cat = Equip.catOf(kind)
    local now = os.clock()

    -- ja esta na mao
    if Equip.heldCategory == cat and type(Equip.heldName) == "string"
        and CFG.toolMatches(kind, Equip.heldName) then
        return {Name = Equip.heldName}, true
    end

    -- o slot tem outra coisa (ex.: Pickaxe = WoodSword): coloca a ferramenta certa
    local cur = Equip.slotItem(cat)
    local slotEmpty = cur == nil and type(Equip.equipment) == "table"
    if (cur and not CFG.toolMatches(kind, cur)) or slotEmpty then
        local owned = Equip.ownedTool(kind)
        if not owned then
            return nil, false
        end
        if now >= Equip.farmNextSet then
            Equip.farmNextSet = now + 1.5
            local r = getRemote("RequestSetEquipment")
            if r then
                pcall(function() Console.fire(r, cat, owned) end)
                log("Equipamento: RequestSetEquipment(" .. cat .. ", " .. owned .. ")")
            end
        end
        return {Name = owned}, false
    end

    -- segura na mao
    if now >= Equip.farmNextHold then
        Equip.farmNextHold = now + 1.0
        local r = getRemote("RequestEquipSlot")
        if r then
            pcall(function() Console.fire(r, cat) end)
            log("Equipando: RequestEquipSlot(" .. cat .. ")")
        end
    end
    return {Name = cur or Equip.ownedTool(kind) or cat}, false
end

function Equip.weaponEquip(kind)
    local now = os.clock()
    local label = kind == "scepter" and "cetro" or "espada"
    -- ja esta na mao uma arma do tipo certo
    if type(Equip.heldName) == "string" and CFG.toolMatches(kind, Equip.heldName) then
        return {Name = Equip.heldName}, true
    end
    -- o slot Weapon tem a arma certa? senao coloca uma que voce tem
    local cur = Equip.slotItem("Weapon")
    if not (cur and CFG.toolMatches(kind, cur)) then
        local owned = Equip.ownedTool(kind)
        if not owned then
            if not Equip.noWeaponWarned or now - Equip.noWeaponWarned > 15 then
                Equip.noWeaponWarned = now
                log("Combate: nenhum(a) " .. label .. " encontrado(a) (slot Weapon: " .. tostring(cur) .. ")")
            end
            -- usa o que estiver no slot mesmo
            if cur and Equip.heldCategory ~= "Weapon" and now >= Equip.farmNextHold then
                Equip.farmNextHold = now + 1.0
                local r = getRemote("RequestEquipSlot")
                if r then pcall(function() Console.fire(r, "Weapon") end) end
            end
            return cur and {Name = cur} or nil, Equip.heldCategory == "Weapon"
        end
        if now >= Equip.farmNextSet then
            Equip.farmNextSet = now + 1.5
            local r = getRemote("RequestSetEquipment")
            if r then
                pcall(function() Console.fire(r, "Weapon", owned) end)
                log("Combate: RequestSetEquipment(Weapon, " .. owned .. ")")
            end
        end
        return {Name = owned}, false
    end
    -- segura na mao
    if now >= Equip.farmNextHold then
        Equip.farmNextHold = now + 1.0
        local r = getRemote("RequestEquipSlot")
        if r then
            pcall(function() Console.fire(r, "Weapon") end)
        end
    end
    return {Name = cur}, false
end

local function ensureSword(character, humanoid)
    -- auto farm de recursos: machado e picareta (RequestSetEquipment + RequestEquipSlot)
    if CFG.EQUIP_KIND == "axe" or CFG.EQUIP_KIND == "pickaxe" then
        return Equip.farmEquip(CFG.EQUIP_KIND)
    end
    -- combate: espada ou cetro no slot "Weapon"
    return Equip.weaponEquip(weaponMode == "scepter" and "scepter" or "sword")
end

----------------------------------------------------------------
-- SHIFT (CORRER)
----------------------------------------------------------------
local function setSprint(on)
    if on == sprinting then
        return
    end
    sprinting = on

    local ok = false
    if VIM then
        ok = pcall(function()
            VIM:SendKeyEvent(on, Enum.KeyCode.LeftShift, false, game)
        end)
    end

    if not ok then
        local fn = on and keypress or keyrelease
        if fn then
            pcall(fn, 0xA0) -- codigo do LeftShift no Windows
        end
    end
end

----------------------------------------------------------------
-- LINHA DA ROTA
----------------------------------------------------------------
local function clearRoute()
    for _, part in ipairs(routeParts) do
        part.Transparency = 1
    end
end

local function getRoutePart(i)
    local part = routeParts[i]
    if not part then
        part = Instance.new("Part")
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Material = Enum.Material.Neon
        part.Color = CFG.ROUTE_COLOR
        part.Transparency = 1
        part.Parent = routeFolder
        routeParts[i] = part
    end
    return part
end

local function drawRoute(wps)
    if not showRoute or not routeFolder or not wps then
        clearRoute()
        return
    end

    local used = 0
    local lift = Vector3.new(0, 0.4, 0)

    for i = 1, math.min(#wps - 1, CFG.MAX_ROUTE_SEGMENTS) do
        local a = wps[i].Position + lift
        local b = wps[i + 1].Position + lift
        local len = (b - a).Magnitude

        if len > 0.05 then
            used += 1
            local part = getRoutePart(used)
            part.Size = Vector3.new(0.25, 0.25, len)
            part.CFrame = CFrame.lookAt((a + b) / 2, b)
            part.Transparency = 0.15
        end
    end

    for i = used + 1, #routeParts do
        routeParts[i].Transparency = 1
    end
end

local currentTarget
local currentPath
local waypoints
local wpIndex = 2
local lastPathTarget = Vector3.zero
local lastPathTime = 0
local lastAttack = 0
local computing = false

local targetStart = 0          -- quando comecou a atacar o alvo atual
local lastTargetPos            -- ultima posicao do alvo (detecta teleporte)

local function validTarget(obj)
    return obj and mobs[obj] and selectedMobs[mobNameOf(obj) or ""]
        and not isIgnored(obj) and isAlive(obj)
end

local function dropTarget(reason, ignoreSeconds)
    if currentTarget then
        ignoreMob(currentTarget, ignoreSeconds or 15)
        log("Alvo trocado: " .. currentTarget.Name .. " (" .. reason .. ")")
    end
    currentTarget = nil
    waypoints = nil
    lastTargetPos = nil
    targetStart = 0
    clearRoute()
end

local lastRetarget = 0

local function inRange(d)
    return CFG.SEARCH_RANGE <= 0 or d <= CFG.SEARCH_RANGE
end

-- sempre escolhe o slime mais perto; troca de alvo se aparecer um mais perto
-- (mas nunca no meio do ataque)
local function pickTarget(root)
    local current = validTarget(currentTarget) and currentTarget or nil

    -- alvo atual morreu ou sumiu: ignora ele e procura outro na hora
    if currentTarget and not current then
        dropTarget("morreu/sumiu", 15)
    end

    -- reavalia 5x por segundo, mesmo no meio do ataque (o mais perto sempre tem prioridade)
    if current and os.clock() - lastRetarget < 0.2 then
        return current
    end
    lastRetarget = os.clock()

    -- busca rapida em volta: pega na hora quem chegou perto (a busca geral demora)
    pcall(function()
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {player.Character}
        for _, part in ipairs(Workspace:GetPartBoundsInRadius(root.Position, 45, params)) do
            local obj = part
            for _ = 1, 4 do
                if not obj or obj == Workspace then break end
                if mobNameOf(obj) and (obj:IsA("Model") or obj:IsA("BasePart")) then
                    mobs[obj] = true
                    break
                end
                obj = obj.Parent
            end
        end
    end)

    local best, bestDist
    for obj in pairs(mobs) do
        if obj.Parent and selectedMobs[mobNameOf(obj) or ""] and not isIgnored(obj) then
            local pos = getMobPos(obj)
            if pos then
                local d = (pos - root.Position).Magnitude
                if inRange(d) and (not bestDist or d < bestDist) then
                    -- checagem completa so para quem pode virar o alvo
                    if obj == current or isAlive(obj) then
                        best, bestDist = obj, d
                    end
                end
            end
        end
    end

    -- troca sempre que outro estiver mais perto (2 studs de folga para nao ficar trocando)
    if current and best and best ~= current then
        local cpos = getMobPos(current)
        local cd = cpos and (cpos - root.Position).Magnitude or math.huge
        if inRange(cd) and bestDist + 2 >= cd then
            best = current
        end
    end

    if best ~= currentTarget then
        waypoints = nil
        lastTargetPos = nil
        targetStart = 0
        clearRoute()
    end
    currentTarget = best
    return best
end

-- calcula a rota em outra thread para nao travar o farm
local widePath           -- rota com o personagem "mais largo" (desvia mais dos obstaculos)
local Stuck = {level = 0, noDirectUntil = 0, wideUntil = 0, detourUntil = 0, side = 1,
    checkPos = Vector3.zero, checkT = 0, target = nil, giveUp = false}

local function computePath(root, goal)
    if computing then
        return
    end
    local path = (widePath and os.clock() < Stuck.wideUntil) and widePath or currentPath
    computing = true
    lastPathTarget = goal
    lastPathTime = os.clock()

    local forTarget = currentTarget

    task.spawn(function()
        local ok = pcall(function()
            path:ComputeAsync(root.Position, goal)
        end)

        -- o alvo mudou enquanto calculava: descarta a rota velha
        if forTarget ~= currentTarget then
            computing = false
            lastPathTime = 0
            return
        end

        if ok and path.Status == Enum.PathStatus.Success then
            waypoints = path:GetWaypoints()
            wpIndex = 2
            if farmEnabled or Tree.enabled then
                pcall(drawRoute, waypoints)
            end
        else
            waypoints = nil
            pcall(clearRoute)
            if Tree and Tree.markNoRoute then
                Tree.markNoRoute(goal)
            end
        end
        computing = false
    end)
end

local directParams = RaycastParams.new()
directParams.FilterType = Enum.RaycastFilterType.Exclude

-- caminho livre em linha reta? (dois raios: cintura e canela)
local function hasClearLine(root, goal)
    local filter = {player.Character}
    if routeFolder then table.insert(filter, routeFolder) end
    if currentTarget then table.insert(filter, currentTarget) end
    directParams.FilterDescendantsInstances = filter

    local from = root.Position
    local dir = Vector3.new(goal.X, from.Y, goal.Z) - from
    if dir.Magnitude < 1 then
        return true
    end
    local side = dir.Unit:Cross(Vector3.yAxis) * 1.4
    for _, off in ipairs({
        Vector3.zero, Vector3.new(0, -1.8, 0), Vector3.new(0, -2.6, 0),
        side, -side, side - Vector3.new(0, 2.2, 0), -side - Vector3.new(0, 2.2, 0),
    }) do
        if Workspace:Raycast(from + off, dir, directParams) then
            return false
        end
    end
    return true
end

-- ===== ANTI-PRESO =====
-- A cada segundo ve se o personagem andou. Se nao andou, sobe o nivel:
-- 1 pula | 2 para de andar em linha reta e recalcula a rota | 3 contorna pelo lado
-- 4 rota larga (desvia mais) + contorna pelo outro lado | 6 desiste do alvo
CFG.STUCK_CHECK = 0.8
CFG.STUCK_MOVE = 1.5

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude

-- tem parede logo na frente, na direcao em que ele esta tentando andar?
local function wallAhead(root, toward)
    if not toward then
        return false
    end
    local dir = Vector3.new(toward.X - root.Position.X, 0, toward.Z - root.Position.Z)
    if dir.Magnitude < 0.5 then
        return false
    end
    dir = dir.Unit * 3.5
    local filter = {player.Character}
    if routeFolder then table.insert(filter, routeFolder) end
    wallParams.FilterDescendantsInstances = filter
    for _, h in ipairs({0, -1.5, 1.5}) do
        local hit = Workspace:Raycast(root.Position + Vector3.new(0, h, 0), dir, wallParams)
        if hit and hit.Instance.CanCollide and math.abs(hit.Normal.Y) < 0.6 then
            return true -- parede (superficie em pe, nao chao/rampa)
        end
    end
    return false
end

local function resetStuck()
    Stuck.lastLeft = nil
    Stuck.moveGoal = nil
    Stuck.level = 0
    Stuck.noDirectUntil = 0
    Stuck.wideUntil = 0
    Stuck.detourUntil = 0
    Stuck.giveUp = false
    Stuck.checkT = 0
end

local function checkStuck(humanoid, root, goal)
    local now = os.clock()
    if Stuck.target ~= currentTarget then
        Stuck.target = currentTarget
        resetStuck()
    end
    if Stuck.checkT == 0 then
        Stuck.checkT, Stuck.checkPos = now, root.Position
        return
    end
    if now - Stuck.checkT < CFG.STUCK_CHECK then
        return
    end

    local moved = Vector3.new(root.Position.X - Stuck.checkPos.X, 0, root.Position.Z - Stuck.checkPos.Z).Magnitude
    local left = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Magnitude
    local progress = (Stuck.lastLeft or left) - left
    Stuck.lastLeft = left
    Stuck.checkT, Stuck.checkPos = now, root.Position

    -- preso = nao andou, OU esta raspando numa parede sem chegar mais perto do objetivo
    local scraping = progress < 0.5 and wallAhead(root, Stuck.moveGoal or goal)
    if left < 4 or (moved >= CFG.STUCK_MOVE and not scraping) then
        if moved >= CFG.STUCK_MOVE * 2 and progress > 1 then
            Stuck.level = math.max(Stuck.level - 1, 0)
        end
        return
    end

    Stuck.level += 1
    local L = Stuck.level
    humanoid.Jump = true
    lastPathTime = 0 -- recalcula a rota

    if L >= 2 then
        Stuck.noDirectUntil = now + 8   -- nada de linha reta por um tempo
        waypoints = nil
    end
    if L == 3 or L == 5 then
        -- contorna: anda de lado um pouco
        local toGoal = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
        toGoal = toGoal.Magnitude > 0.1 and toGoal.Unit or root.CFrame.LookVector
        Stuck.side = -Stuck.side
        local sideDir = toGoal:Cross(Vector3.yAxis).Unit * Stuck.side
        Stuck.detourDir = (sideDir - toGoal * 0.4).Unit
        Stuck.detourUntil = now + 1.2
    end
    if L >= 4 then
        Stuck.wideUntil = now + 12      -- rota larga, longe dos obstaculos
    end
    if L >= 6 then
        Stuck.giveUp = true
    end
    if scraping and L < 3 then
        -- bateu na parede: ja pula direto para contornar
        Stuck.level = 3
        L = 3
        Stuck.noDirectUntil = now + 8
        local toGoal = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
        toGoal = toGoal.Magnitude > 0.1 and toGoal.Unit or root.CFrame.LookVector
        Stuck.side = -Stuck.side
        Stuck.detourDir = (toGoal:Cross(Vector3.yAxis).Unit * Stuck.side - toGoal * 0.5).Unit
        Stuck.detourUntil = now + 1.2
    end
    log(string.format("Preso (nivel %d%s): %s", L, scraping and ", parede" or "",
        L >= 6 and "desistindo do alvo" or L >= 4 and "rota larga + contornando"
        or L == 3 and "contornando pelo lado" or L == 2 and "recalculando rota" or "pulando"))
end

-- anda ate goal desviando de obstaculos; retorna "preso" quando desistiu
local function moveTo(humanoid, pos)
    Stuck.moveGoal = pos
    humanoid:MoveTo(pos)
end

local function followPath(humanoid, root, goal)
    checkStuck(humanoid, root, goal)
    if Stuck.giveUp then
        resetStuck()
        waypoints = nil
        clearRoute()
        return "preso"
    end

    local now = os.clock()

    -- contornando o obstaculo
    if now < Stuck.detourUntil and Stuck.detourDir then
        moveTo(humanoid, root.Position + Stuck.detourDir * 8)
        if showRoute then
            drawRoute({{Position = root.Position}, {Position = root.Position + Stuck.detourDir * 8}})
        end
        return
    end

    -- atalho rapido: sem obstaculo e quase na mesma altura = anda direto
    if now >= Stuck.noDirectUntil and math.abs(goal.Y - root.Position.Y) < 6
        and hasClearLine(root, goal) then
        waypoints = nil
        if showRoute then
            local low = Vector3.new(0, 2.6, 0)
            drawRoute({
                {Position = root.Position - low},
                {Position = Vector3.new(goal.X, root.Position.Y, goal.Z) - low},
            })
        end
        moveTo(humanoid, goal)
        return
    end

    if not computing and (not waypoints
        or (lastPathTarget - goal).Magnitude > 6
        or os.clock() - lastPathTime > 1) then
        computePath(root, goal)
    end

    local wp = waypoints and waypoints[wpIndex]

    if wp then
        local flat = Vector3.new(wp.Position.X - root.Position.X, 0, wp.Position.Z - root.Position.Z).Magnitude
        if flat < 3.5 then
            wpIndex += 1
            wp = waypoints[wpIndex]
        end
    end

    if wp then
        if wp.Action == Enum.PathWaypointAction.Jump then
            humanoid.Jump = true
        end
        moveTo(humanoid, wp.Position)
    else
        moveTo(humanoid, goal)
    end
end

----------------------------------------------------------------
-- STREAMING: pede para o jogo carregar a area do slime distante
----------------------------------------------------------------
local lastStreamRequest = 0

local function requestStreamAt(pos)
    if os.clock() - lastStreamRequest < 3 then
        return
    end
    lastStreamRequest = os.clock()
    task.spawn(function()
        pcall(function()
            player:RequestStreamAroundAsync(pos, 5)
        end)
    end)
end

----------------------------------------------------------------
-- DIAGNOSTICO DE SLIMES (copia para a area de transferencia)
----------------------------------------------------------------
local function diagnoseSlimes()
    log("===== DIAGNOSTICO SLIMES =====")
    log("StreamingEnabled=" .. tostring(Workspace.StreamingEnabled))
    log("Raio de busca=" .. tostring(CFG.SEARCH_RANGE) .. " | farm ligado=" .. tostring(farmEnabled))

    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")

    local listed = 0
    for _ in pairs(mobs) do
        listed += 1
    end
    log("Slimes na lista do farm: " .. listed)

    local selected = {}
    for name, on in pairs(selectedMobs) do
        if on then
            table.insert(selected, name)
        end
    end
    log("Selecionados: " .. table.concat(selected, ", "))

    local total, shown = 0, 0
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d.Name:lower():find("slime", 1, true) then
            total += 1
            if shown < 40 then
                shown += 1
                local pos
                pcall(function()
                    if d:IsA("Model") then
                        pos = d:GetPivot().Position
                    elseif d:IsA("BasePart") then
                        pos = d.Position
                    end
                end)
                local dist = (pos and root) and string.format("%.0f", (pos - root.Position).Magnitude) or "?"
                local alive = "?"
                pcall(function()
                    alive = tostring(isAlive(d))
                end)
                log(string.format("  %s (%s) | reconhecido=%s | na lista=%s | vivo=%s | ignorado=%s | dist=%s",
                    d:GetFullName(), d.ClassName,
                    tostring(mobNameOf(d)), tostring(mobs[d] ~= nil),
                    alive, tostring(isIgnored(d)), dist))
            end
        end
    end
    log("Total no Workspace com 'slime' no nome: " .. total)

    local stored = 0
    for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if d.Name:lower():find("slime", 1, true) then
            stored += 1
        end
    end
    log("Em ReplicatedStorage com 'slime' no nome: " .. stored)
    log("===== FIM (Ctrl+V no Bloco de Notas) =====")
end

local function fmtArg(v, depth)
    depth = depth or 0
    local t = typeof(v)
    if t == "string" then
        return string.format("%q", v)
    elseif t == "Instance" then
        local ok, n = pcall(function() return v:GetFullName() end)
        return ok and n or "Instance"
    elseif t == "table" then
        if depth > 1 then return "{...}" end
        local parts, n = {}, 0
        for k, val in pairs(v) do
            n += 1
            if n > 8 then table.insert(parts, "...") break end
            table.insert(parts, tostring(k) .. "=" .. fmtArg(val, depth + 1))
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return t .. "(" .. tostring(v) .. ")"
end

----------------------------------------------------------------
-- CONSOLE: tudo que o hub envia e recebe (remotes) + as acoes do log
----------------------------------------------------------------
Console.MAX = 250
Console.paused = false
Console.filter = ""
Console.show = {ENVIADO = true, RECEBIDO = true, JOGO = true, LOG = true}
Console.KIND_COLORS = {
    ENVIADO = Color3.fromRGB(110, 170, 255),
    RECEBIDO = Color3.fromRGB(90, 210, 140),
    JOGO = Color3.fromRGB(240, 180, 80),
    LOG = Color3.fromRGB(175, 182, 205),
    ERRO = Color3.fromRGB(240, 95, 100),
}
-- remotes que o servidor manda o tempo todo (ficam juntos numa linha so com contador)
Console.rows = {}

function Console.args(packed)
    local parts = {}
    for i = 1, (packed.n or #packed) do
        parts[i] = fmtArg(packed[i])
    end
    local text = table.concat(parts, ", ")
    if #text > 220 then
        text = text:sub(1, 220) .. "..."
    end
    return text
end

function Console.remoteName(r)
    local ok, n = pcall(function()
        local f = r:GetFullName()
        return (f:gsub("^ReplicatedStorage%.Remotes%.", ""))
    end)
    return ok and n or "?"
end

function Console.visible(line)
    if not Console.show[line.kind] and not (line.kind == "ERRO" and Console.show.LOG) then
        return false
    end
    if Console.filter ~= "" and not line.text:lower():find(Console.filter, 1, true) then
        return false
    end
    return true
end

function Console.render(line)
    if not Console.list or not Console.visible(line) then
        return
    end
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -4, 0, 0)
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.Code
    label.TextSize = 12
    label.TextWrapped = true
    label.RichText = false
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextColor3 = Console.KIND_COLORS[line.kind] or Console.KIND_COLORS.LOG
    Console.counter = (Console.counter or 0) + 1
    label.LayoutOrder = Console.counter
    line.label = label
    Console.updateLabel(line)
    label.Parent = Console.list
    table.insert(Console.rows, label)
    while #Console.rows > Console.MAX do
        local old = table.remove(Console.rows, 1)
        pcall(function() old:Destroy() end)
    end
    -- rola para o fim
    task.defer(function()
        if Console.list and Console.autoScroll ~= false then
            Console.list.CanvasPosition = Vector2.new(0, math.max(Console.list.AbsoluteCanvasSize.Y, 0))
        end
    end)
end

function Console.updateLabel(line)
    if line.label then
        line.label.Text = string.format("%s  %-8s %s%s", line.time, line.kind, line.text,
            line.count > 1 and ("  (x" .. line.count .. ")") or "")
    end
end

function Console.push(kind, text)
    if Console.paused or unloaded then
        return
    end
    text = tostring(text)
    local last = Console.lines[#Console.lines]
    -- mesma linha repetida: so aumenta o contador
    if last and last.kind == kind and last.text == text then
        last.count += 1
        Console.updateLabel(last)
        return
    end
    local line = {kind = kind, text = text, count = 1, time = os.date("%H:%M:%S")}
    table.insert(Console.lines, line)
    while #Console.lines > Console.MAX * 2 do
        table.remove(Console.lines, 1)
    end
    pcall(Console.render, line)
end

-- envia um remote pelo hub e registra no console
function Console.fire(remote, ...)
    local packed = table.pack(...)
    pcall(function()
        Console.push("ENVIADO", Console.remoteName(remote) .. "(" .. Console.args(packed) .. ")")
    end)
    return remote:FireServer(...)
end

-- escuta TODOS os RemoteEvents que o servidor manda para voce
function Console.listenAll()
    local n = 0
    for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") then
            n += 1
            local remoteRef = d
            connect(d.OnClientEvent, function(...)
                if Move.recording then
                    pcall(Move.recordEvent, remoteRef.Name, table.pack(...))
                end
                if not Console.show.RECEBIDO or Console.paused then
                    return
                end
                local packed = table.pack(...)
                pcall(function()
                    local text = Console.remoteName(remoteRef) .. "(" .. Console.args(packed) .. ")"
                    Console.push("RECEBIDO", text)
                end)
            end)
        end
    end
    log("   console escutando " .. n .. " remotes")
end

-- mostra de novo as linhas guardadas (depois de mudar filtro)
function Console.redraw()
    for _, r in ipairs(Console.rows) do
        pcall(function() r:Destroy() end)
    end
    table.clear(Console.rows)
    for _, line in ipairs(Console.lines) do
        line.label = nil
        pcall(Console.render, line)
    end
end

function Console.copy()
    local out = {}
    for _, line in ipairs(Console.lines) do
        if Console.visible(line) then
            table.insert(out, string.format("%s %s %s%s", line.time, line.kind, line.text,
                line.count > 1 and ("  (x" .. line.count .. ")") or ""))
        end
    end
    local text = table.concat(out, "\n")
    if clip then
        pcall(clip, text)
    end
    if writefile then
        pcall(writefile, "hub_console.txt", text)
    end
    return #out
end

local function attackTarget(character, humanoid, target, dist, label)
    Move.aim.autoTarget = target
    Move.aim.autoAt = os.clock()
    if targetStart == 0 then
        targetStart = os.clock()
    end

    -- atacando ha muito tempo sem matar: provavelmente ja morreu
    local K = Move.kite
    if K.target == target and (K.swings or 0) * CFG.ATTACK_DELAY > CFG.TARGET_TIMEOUT
        and not CFG.isBoss(mobNameOf(target) or "") then
        dropTarget("tempo esgotado", 30)
        return
    end

    -- sempre com a melhor arma do modo na mao
    local tool, equippedOk = ensureSword(character, humanoid)
    local isMagic = isMagicMode()

    -- so ataca com a arma realmente na mao
    -- o Uso de Item manda o slot da espada junto, entao ataca mesmo sem confirmar o equipar
    local equipNote = equippedOk and "" or " (equipando)"
    if not equippedOk then
        setFarmStatus(string.format("Equipando %s...", isMagic and "cetro" or "espada"))
        return
    end

    -- cetro: o sistema do proprio jogo (segura o clique com o cursor no mob)
    if isMagic then
        local _, reachMagic = Move.combatRanges(true)
        if dist <= reachMagic then
            local holding, why = Move.holdFire(target)
            if holding then
                lastMethod = why
                if K.target == target then
                    K.swings = (K.swings or 0) + 0.05
                end
                setFarmStatus(string.format("%s %s (%.1f)\n%s | %s", label, target.Name, dist,
                    tool and tool.Name or "cetro", lastMethod))
                return
            end
            lastMethod = why
        else
            Move.holdRelease()
        end
    end

    -- ritmo da arma (o tempo que o servidor manda no EquippedChanged, ex.: 0.625)
    local attackDelay = math.max(CFG.ATTACK_DELAY, Equip.cooldown or 0.5)
    if os.clock() - lastAttack >= attackDelay and os.clock() >= (Move.attackRetryAt or 0) then
        local _, reachNow = Move.combatRanges(isMagic)
        -- espada: bate quando o mob estiver a ate X studs (configuravel); cetro: alcance da magia
        local hitDist = isMagic and reachNow or math.max(CFG.SWORD_HIT_DIST, reachNow)
        local sent, why = Move.combatAttack(target, dist <= hitDist, isMagic)
        lastMethod = why or (sent and "ataque enviado" or "ataque nao enviado")
        if sent then
            lastAttack = os.clock()
            if K.target == target and dist <= hitDist then
                K.swings = (K.swings or 0) + 1
            end
        else
            Move.attackRetryAt = os.clock() + 0.15
        end
    end

    setFarmStatus(string.format("%s %s (%.1f)\n%s | %s",
        label, target.Name, dist,
        (tool and tool.Name or (isMagic and "sem cetro" or "sem espada")) .. equipNote,
        lastMethod))
end

local function farmStep()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not humanoid or not root or humanoid.Health <= 0 then
        setSprint(false)
        setFarmStatus("Aguardando personagem...")
        return
    end

    -- passando pelo portal: espera o teleporte
    if os.clock() < Tree.portalWait then
        setFarmStatus("Atravessando o portal...")
        return
    end
    if not Tree.portalArrived then
        Tree.portalArrived = true
        Tree.afterPortal(root)
        return
    end

    ensureSword(character, humanoid)
    Move.rememberMobs()

    local target = pickTarget(root)

    -- SEM ALVO CARREGADO: vai pela memoria ou pelo portal da area do mob
    if not target and Move.goToMobArea(humanoid, root) then
        return
    end

    -- SEM ALVO
    if not target then
        setSprint(false)
        clearRoute()

        local listed = 0
        for _ in pairs(mobs) do
            listed += 1
        end
        local msg = (scanning and "Procurando mobs no mapa..."
            or "Nenhum mob selecionado encontrado")
            .. "\nMobs na lista: " .. listed
        if CFG.SEARCH_RANGE > 0 then
            msg ..= " (raio " .. CFG.SEARCH_RANGE .. ")"
        end
        setFarmStatus(msg)
        return
    end

    local tpos = getMobPos(target)
    if not tpos then
        dropTarget("sem posicao", 10)
        return
    end

    -- mob teleportou longe de repente (comum quando morre e vai pro respawn)
    if lastTargetPos and (tpos - lastTargetPos).Magnitude > 40 then
        dropTarget("teleportou", 15)
        return
    end
    lastTargetPos = tpos

    -- mob em outra area ou a 1000+ studs: portal (mesmo sistema do farm)
    local mobDist = (tpos - root.Position).Magnitude
    if Tree.portalIfFar(humanoid, root, mobDist, tpos, target.Name, Tree.areaAt(tpos)) then
        return
    end

    -- slime longe: pede para o jogo carregar a area dele
    if mobDist > 80 then
        requestStreamAt(tpos)
    end

    -- distancia no plano (ignora altura), medida da BORDA do slime
    local offset = Vector3.new(root.Position.X - tpos.X, 0, root.Position.Z - tpos.Z)
    local centerDist = offset.Magnitude
    local away = centerDist > 0.1 and offset.Unit or Vector3.new(1, 0, 0)
    local K = Move.kite
    local now = os.clock()

    -- dados do alvo: tamanho e velocidade (para prever quando ele vem para cima)
    if K.target ~= target then
        K.target = target
        K.lastPos, K.lastT, K.closing = tpos, now, 0
        K.retreatUntil = 0
        K.swings = 0
        local part = getAimPart(target)
        K.radius = part and math.clamp(math.max(part.Size.X, part.Size.Z) / 2, 0, 8) or 1.5
    end
    local dt = now - K.lastT
    if dt >= 0.05 then
        local v = Vector3.new(tpos.X - K.lastPos.X, 0, tpos.Z - K.lastPos.Z) / dt
        -- positivo = slime vindo na minha direcao
        K.closing = K.closing * 0.4 + v:Dot(away) * 0.6
        K.lastPos, K.lastT = tpos, now
    end

    local dist = math.max(centerDist - K.radius, 0) -- espaco entre mim e o slime
    local magicNow = isMagicMode()
    local keep, range = Move.combatRanges(magicNow)
    local desired = (keep + range) / 2
    local standPos = Vector3.new(
        tpos.X + away.X * (desired + K.radius),
        root.Position.Y,
        tpos.Z + away.Z * (desired + K.radius)
    )
    local facePos = Vector3.new(tpos.X, root.Position.Y, tpos.Z)

    -- movimento (o desvio em si e calculado todo frame em Move.dodgeStep)
    local label
    if CFG.DODGE and Move.dodge.active then
        clearRoute()
        label = "Desviando e batendo em"
    elseif dist <= range then
        setSprint(false)
        clearRoute()
        if dist < keep then
            -- perto demais: recua ate a distancia segura, olhando para o slime
            humanoid:MoveTo(standPos)
            label = "Recuando de"
        else
            humanoid:MoveTo(root.Position)
            label = "Atacando"
        end
        root.CFrame = CFrame.lookAt(root.Position, facePos)
    elseif CFG.DODGE and K.closing > CFG.DODGE_SPEED and dist < range + 10 then
        -- ele ja esta vindo: espera no lugar
        setSprint(false)
        clearRoute()
        humanoid:MoveTo(root.Position)
        root.CFrame = CFrame.lookAt(root.Position, facePos)
        label = "Esperando chegar e batendo em"
    else
        setSprint(autoSprint)
        -- vai ate o ponto seguro, nao ate o centro do slime
        if followPath(humanoid, root, standPos) == "preso" then
            dropTarget("preso no caminho", 30)
            return
        end
        label = "Indo até"
    end

    -- sempre golpeia o alvo (perto ou indo ate ele)
    if CFG.ALWAYS_SWING or dist <= range then
        attackTarget(character, humanoid, target, dist, label)
    else
        ensureSword(character, humanoid)
        setFarmStatus(string.format("%s %s (%.1f)%s", label, target.Name, dist,
            sprinting and " - correndo" or ""))
    end
end

----------------------------------------------------------------
-- AUTO FARM: CORTAR ARVORES (equipa o machado e bate na arvore)
----------------------------------------------------------------
Tree.list = {}
Tree.ignored = {}
Tree.scanning = false
Tree.lastScan = 0
Tree.target = nil
Tree.start = 0
Tree.lastHit = 0
Tree.method = "-"
-- tipos de recurso do ResourceField: chave (nome sem numeros), grupo e ferramenta
Tree.KINDS = {
    {key = "tree",    name = "Tree",    label = "Árvore comum (Tree)", group = "tree", tool = "axe"},
    {key = "pine",    name = "Pine",    label = "Pinheiro (Pine)",     group = "tree", tool = "axe"},
    {key = "stone",   name = "Stone",   label = "Pedra (Stone)",       group = "ore",  tool = "pickaxe"},
    {key = "coal",    name = "Coal",    label = "Carvão (Coal)",       group = "ore",  tool = "pickaxe"},
    {key = "ironore", name = "IronOre", label = "Ferro (IronOre)",     group = "ore",  tool = "pickaxe"},
    {key = "goldore", name = "GoldOre", label = "Ouro (GoldOre)",      group = "ore",  tool = "pickaxe"},
    {key = "clay",    name = "Clay",    label = "Argila (Clay)",       group = "ore",  tool = "pickaxe"},
    {key = "sand",    name = "Sand",    label = "Areia (Sand)",        group = "ore",  tool = "pickaxe"},
}
Tree.kinds = {}
Tree.kindByKey = {}
for _, k in ipairs(Tree.KINDS) do
    Tree.kinds[k.key] = true
    Tree.kindByKey[k.key] = k
end
Tree.words = {}

function Tree.normName(name)
    return (name:lower():gsub("[%d_%s%-]", ""))
end

-- refaz a lista de palavras pelos toggles ligados
function Tree.applyKinds(quiet)
    local words = {}
    for _, k in ipairs(Tree.KINDS) do
        if Tree.kinds[k.key] then
            table.insert(words, k.key)
        end
    end
    Tree.words = words
    table.clear(Tree.list)
    Tree.lastScan = 0
    Tree.target = nil
    if not quiet then
        log("Recursos ligados: " .. (#words > 0 and table.concat(words, ", ") or "nenhum"))
    end
end
Tree.applyKinds(true)

CFG.TREE_RANGE = 7        -- distancia maxima para o machado alcancar
CFG.TREE_KEEP = 3         -- distancia minima do centro da arvore
CFG.TREE_DELAY = 0         -- sem espera: golpeia em todo ciclo do farm (o menor possivel)
CFG.TREE_TIMEOUT = 15     -- segundos na mesma arvore antes de desistir
CFG.TREE_PORTAL_DIST = 1000

-- machado: nome com axe/machado/hatchet (picareta nao conta)
function CFG.isAxeName(name)
    local n = name:lower()
    if n:find("pick", 1, true) or n:find("picareta", 1, true) then
        return false
    end
    return n:find("axe", 1, true) ~= nil
        or n:find("machado", 1, true) ~= nil
        or n:find("hatchet", 1, true) ~= nil
end

function Tree.setStatus(text)
    if Tree.statusLabel then
        Tree.statusLabel.Text = text
    end
    if farmEnabled then
        setFarmStatus(text)
    end
end

-- ferramenta por nome do item
function CFG.isPickName(name)
    local n = name:lower()
    return n:find("pick", 1, true) ~= nil or n:find("picareta", 1, true) ~= nil
end
function CFG.isScepterName(name)
    local n = name:lower()
    for _, w in ipairs({"scepter", "sceptre", "cetro", "staff", "cajado", "wand", "varinha"}) do
        if n:find(w, 1, true) then
            return true
        end
    end
    return false
end
function CFG.isSwordName(name)
    local n = name:lower()
    if CFG.isScepterName(name) then
        return false
    end
    for _, w in ipairs({"sword", "espada", "blade", "katana", "saber", "sabre", "dagger", "scythe"}) do
        if n:find(w, 1, true) then
            return true
        end
    end
    return false
end
function CFG.toolMatches(kind, name)
    if kind == "sword" then
        return CFG.isSwordName(name)
    elseif kind == "scepter" then
        return CFG.isScepterName(name)
    elseif kind == "axe" then
        return CFG.isAxeName(name)
    elseif kind == "pickaxe" then
        return CFG.isPickName(name)
    end
    return false
end

-- qual ferramenta usar no recurso
function Tree.toolFor(obj)
    local k = Tree.kindByKey[Tree.normName(obj.Name)]
    return k and k.tool or "axe"
end

function Tree.toolLabel(kind)
    return kind == "pickaxe" and "picareta" or "machado"
end

-- troca o que o equipamento automatico procura ("axe"/"pickaxe" ou nil = arma do combate)
function Tree.setEquipKind(kind)
    if CFG.EQUIP_KIND == kind then
        return
    end
    if kind then
        log("Trocando para " .. Tree.toolLabel(kind) .. " automaticamente")
    end
    CFG.EQUIP_KIND = kind
end

-- so Models dentro de uma pasta "ResourceField" com o nome exato da lista
-- (ignora numeros, espacos e "_": "Pine", "Pine2", "Tree_1" contam; "Pinecone" nao)
function Tree.matches(obj)
    if not obj:IsA("Model") then
        return false
    end
    local parent = obj.Parent
    if not parent or parent.Name ~= "ResourceField" then
        return false
    end
    local n = obj.Name:lower():gsub("[%d_%s%-]", "")
    for _, w in ipairs(Tree.words) do
        if n == w then
            return true
        end
    end
    return false
end

function Tree.ignore(obj, seconds)
    if obj then
        Tree.ignored[obj] = os.clock() + seconds
    end
end

function Tree.isIgnored(obj)
    local t = Tree.ignored[obj]
    if not t then
        return false
    end
    if os.clock() > t then
        Tree.ignored[obj] = nil
        return false
    end
    return true
end

-- busca gradual das arvores no mapa
function Tree.scan()
    if Tree.scanning then
        return
    end
    Tree.scanning = true

    local found = {}
    local portals = {}
    local stack = {Workspace}
    local checked = 0

    while #stack > 0 do
        if not running or not Tree.enabled then
            Tree.scanning = false
            return
        end
        local parent = table.remove(stack)
        local ok, children = pcall(function()
            return parent:GetChildren()
        end)
        if ok then
            for _, c in ipairs(children) do
                checked += 1
                if c.Name == "TouchPart" then
                    Tree.addPortal(c)
                end
                if Tree.matches(c) then
                    found[c] = true
                elseif not c:IsA("BasePart") and c ~= routeFolder
                    and not Players:GetPlayerFromCharacter(c) then
                    table.insert(stack, c)
                end
                if checked % CFG.SCAN_CHUNK == 0 then
                    task.wait()
                end
            end
        end
    end

    for obj in pairs(Tree.list) do
        if obj.Parent then
            found[obj] = true
        end
    end
    Tree.list = found
    Tree.lastScan = os.clock()
    Tree.scanning = false
end

----------------------------------------------------------------
-- MEMORIA: guarda onde ja viu cada recurso (o jogo descarrega o que esta longe)
----------------------------------------------------------------
Tree.memory = {}          -- [objeto] = {pos, key, name, t}
Tree.lastRemember = 0

function Tree.remember()
    if os.clock() - Tree.lastRemember < 2 then
        return
    end
    Tree.lastRemember = os.clock()
    for obj in pairs(Tree.list) do
        if obj.Parent and not Tree.isIgnored(obj) then
            local p = getMobPos(obj)
            if p then
                Tree.memory[obj] = {pos = p, key = Tree.normName(obj.Name), name = obj.Name, t = os.clock(),
                    area = Tree.areaKey(Tree.areaOf(obj))}
            end
        end
    end
end

function Tree.nearestMemory(root)
    local best, bestD
    for obj, m in pairs(Tree.memory) do
        local mk = Tree.kindByKey[m.key]
        if Tree.kinds[m.key] and not Tree.isIgnored(obj) and not (mk and Tree.toolMissing(mk.tool))
            and ((Tree.kindSkipUntil or {})[m.key] or 0) < os.clock() then
            local d = (m.pos - root.Position).Magnitude
            if not bestD or d < bestD then
                best, bestD = m, d
            end
        end
    end
    return best, bestD
end

function Tree.forgetNear(pos, radius)
    for obj, m in pairs(Tree.memory) do
        if (m.pos - pos).Magnitude < radius then
            Tree.memory[obj] = nil
        end
    end
end

-- a ultima rota calculada ate esse ponto deu "sem caminho"? (outra ilha)
local pathFail = {pos = nil, t = 0}
function Tree.markNoRoute(goal)
    pathFail.pos, pathFail.t = goal, os.clock()
end
function Tree.noRouteTo(pos)
    return pathFail.pos ~= nil and os.clock() - pathFail.t < 10
        and (pathFail.pos - pos).Magnitude < 30
end

----------------------------------------------------------------
-- PORTAL (OBRIGATORIO): recurso a 1000+ studs ou em outra ilha -> TouchPart mais perto
-- Os portais ficam guardados pela posicao, entao continuam conhecidos mesmo quando o
-- jogo descarrega a area deles.
----------------------------------------------------------------
Tree.portalSpots = {}     -- [chave da posicao] = {pos, part, blocked}
Tree.portalWait = 0       -- esperando o teleporte do portal
Tree.portalArrived = true
Tree.lastPortalSearch = 0

local function portalKey(pos)
    return string.format("%d,%d,%d", math.floor(pos.X / 6), math.floor(pos.Y / 6), math.floor(pos.Z / 6))
end

-- e um portal de verdade? (flecha tambem tem "TouchPart", mas nao e ancorada)
function Tree.isPortalPart(p)
    return p.Name == "TouchPart" and p:IsA("BasePart") and p.Anchored
        and p:IsDescendantOf(Workspace)
        and not p:FindFirstAncestor("Arrow") and not p:FindFirstAncestor("SoulArrow")
end

-- ===== AREAS (Hub, Ruins, Island...) =====
-- A area de um objeto e o filho da Workspace onde ele esta: Workspace.Ruins.X -> "Ruins"
function Tree.areaOf(obj)
    local cur = obj
    while cur and cur.Parent and cur.Parent ~= Workspace do
        cur = cur.Parent
    end
    return (cur and cur.Parent == Workspace) and cur.Name or nil
end

function Tree.areaKey(name)
    if not name then
        return nil
    end
    local l = tostring(name):lower()
    if l:find("ruin", 1, true) then return "ruins" end
    if l:find("hub", 1, true) then return "hub" end
    if l:find("island", 1, true) then return "island" end
    return l
end

-- em que area voce esta: pela coisa conhecida (recurso ou portal) mais perto de voce.
-- So vale area que tem recurso ou portal (hub, ruins, island); chao de spawn,
-- terreno ou pecas soltas nao contam.
local areaParams = RaycastParams.new()
areaParams.FilterType = Enum.RaycastFilterType.Exclude
function Tree.knownAreas()
    local set = {}
    for _, m in pairs(Tree.memory) do
        if m.area then set[m.area] = true end
    end
    for _, sp in pairs(Tree.portalSpots or {}) do
        if sp.area then set[sp.area] = true end
    end
    return set
end

function Tree.currentArea(root)
    local best, bestD
    local function consider(pos, area)
        if area then
            local d = (pos - root.Position).Magnitude
            if d < 700 and (not bestD or d < bestD) then
                best, bestD = area, d
            end
        end
    end
    for obj in pairs(Tree.list) do
        if obj.Parent then
            local p = getMobPos(obj)
            if p then
                consider(p, Tree.areaKey(Tree.areaOf(obj)))
            end
        end
    end
    for _, m in pairs(Tree.memory) do
        consider(m.pos, m.area)
    end
    for _, sp in pairs(Tree.portalSpots or {}) do
        consider(sp.pos, sp.area)
    end
    if best then
        Tree.lastArea = best
        return best
    end

    -- nada conhecido por perto: chao embaixo, so se for uma area conhecida
    local filter = {player.Character}
    if routeFolder then table.insert(filter, routeFolder) end
    areaParams.FilterDescendantsInstances = filter
    local hit = Workspace:Raycast(root.Position, Vector3.new(0, -60, 0), areaParams)
    local a = hit and not hit.Instance:IsA("Terrain") and Tree.areaKey(Tree.areaOf(hit.Instance))
    if a and Tree.knownAreas()[a] then
        Tree.lastArea = a
        return a
    end
    return nil -- nao sabe: nao forca portal por causa de area
end

-- para onde o portal leva, pelo nome (RuinsPortal -> Ruins, HUB -> Hub)
function Tree.guessDest(p, hereArea)
    local cur = p.Parent
    while cur and cur ~= Workspace do
        local k = Tree.areaKey(cur.Name)
        if (k == "ruins" or k == "hub") and k ~= Tree.areaKey(hereArea) then
            return k
        end
        if cur.Name:lower():find("portal", 1, true) or cur.Name == "HUB" then
            break
        end
        cur = cur.Parent
    end
    return nil
end

function Tree.addPortal(p)
    local ok = pcall(function()
        if not Tree.isPortalPart(p) then
            error("nao e portal")
        end
    end)
    if not ok then
        return
    end
    local key = portalKey(p.Position)
    local spot = Tree.portalSpots[key]
    if not spot then
        spot = {blocked = 0}
        Tree.portalSpots[key] = spot
        local okN, full = pcall(function() return p:GetFullName() end)
        log("Portal encontrado: " .. (okN and full or "TouchPart"))
    end
    spot.pos = p.Position
    spot.part = p
    spot.name = p.Parent and p.Parent.Name or "TouchPart"
    spot.area = Tree.areaKey(Tree.areaOf(p))
    spot.dest = spot.dest or Tree.guessDest(p, Tree.areaOf(p))
end

-- procura portais no mapa inteiro agora (no maximo a cada 5 s)
function Tree.findPortals()
    if os.clock() - Tree.lastPortalSearch < 5 then
        return
    end
    Tree.lastPortalSearch = os.clock()
    task.spawn(function()
        local ok, all = pcall(function()
            return Workspace:GetDescendants()
        end)
        if not ok then
            return
        end
        for i, d in ipairs(all) do
            if d.Name == "TouchPart" then
                Tree.addPortal(d)
            end
            if i % 3000 == 0 then
                task.wait()
            end
        end
    end)
end

function Tree.portalCount()
    local n = 0
    for _ in pairs(Tree.portalSpots) do
        n += 1
    end
    return n
end

-- chegou do outro lado: confere se teleportou de verdade
function Tree.afterPortal(root)
    local spot = Tree.portalSpot
    if Tree.portalFrom and (root.Position - Tree.portalFrom).Magnitude < 60 then
        if spot then
            spot.blocked = os.clock() + 120
        end
        log("Portal: nao teleportou, tentando outro")
    else
        local here = Tree.currentArea(root)
        if spot and here and spot.dest ~= here then
            spot.dest = here
            log("Portal " .. (spot.name or "?") .. " leva para: " .. here)
        end
        log("Portal: chegou" .. (here and (" em " .. here) or ""))
        -- nao volta pelo portal de chegada logo em seguida
        for _, s in pairs(Tree.portalSpots) do
            if (s.pos - root.Position).Magnitude < 25 then
                s.blocked = os.clock() + 30
            end
        end
    end
    Tree.portalChoice = nil
    table.clear(Tree.list)
    Tree.lastScan = 0
    Tree.target = nil
    waypoints = nil
    Tree.findPortals()
end

function Tree.usePortal(humanoid, root, spot, treeDist, targetName)
    local part = (spot.part and spot.part.Parent and spot.part:IsDescendantOf(Workspace)) and spot.part or nil
    local ppos = part and part.Position or spot.pos
    local flat = Vector3.new(ppos.X - root.Position.X, 0, ppos.Z - root.Position.Z).Magnitude
    local head = treeDist and string.format("Próximo: %s a %.0f studs (portal obrigatório)",
        targetName or "recurso", treeDist) or "Nenhum recurso ligado por perto: explorando"

    if flat > 6 then
        if not part or flat > 80 then
            requestStreamAt(ppos)
        end
        setSprint(autoSprint)
        currentTarget = nil
        if followPath(humanoid, root, Vector3.new(ppos.X, root.Position.Y, ppos.Z)) == "preso" then
            spot.blocked = os.clock() + 60
            log("Portal: preso no caminho, tentando outro")
            return
        end
        Tree.setStatus(string.format("%s\nIndo ao portal %s -> %s (%.0f studs)", head, spot.name or "?",
            tostring(spot.dest or "?"), flat))
        return
    end

    -- chegou perto mas o portal ainda nao carregou
    if not part then
        requestStreamAt(ppos)
        spot.waitSince = spot.waitSince or os.clock()
        if os.clock() - spot.waitSince > 5 then
            spot.waitSince = nil
            spot.blocked = os.clock() + 60
            log("Portal: nao carregou, tentando outro")
        end
        Tree.setStatus(head .. "\nEsperando o portal carregar...")
        return
    end
    spot.waitSince = nil

    -- entra no portal
    setSprint(false)
    clearRoute()
    Tree.portalFrom = root.Position
    Tree.portalSpot = spot
    pcall(function()
        humanoid:MoveTo(ppos)
        root.CFrame = CFrame.new(ppos) * (root.CFrame - root.CFrame.Position)
    end)
    if firetouchinterest then
        pcall(firetouchinterest, root, part, 0)
        task.delay(0.1, function()
            pcall(firetouchinterest, root, part, 1)
        end)
    end
    spot.blocked = os.clock() + 30
    Tree.portalWait = os.clock() + 4
    Tree.portalArrived = false
    local okN, full = pcall(function() return part:GetFullName() end)
    log("Portal: entrando em " .. (okN and full or "TouchPart") .. " | " .. head)
    Tree.setStatus(head .. "\nEntrando no portal...")
end

-- recurso longe: portal OBRIGATORIO (nunca anda 1000+ studs)
-- retorna true quando cuidou do movimento (portal ou procurando portal)
-- portal certo para chegar na area do recurso:
-- 1) leva direto para a area do recurso  2) destino ainda desconhecido (aprende)
-- 3) qualquer um que nao leve de volta para onde voce esta. Sempre o mais perto do grupo.
function Tree.portalFor(root, wantArea)
    local now = os.clock()
    local here = Tree.currentArea(root)
    local groups = {{}, {}, {}}
    for _, spot in pairs(Tree.portalSpots) do
        if spot.blocked < now then
            local pos = (spot.part and spot.part.Parent) and spot.part.Position or spot.pos
            local d = (pos - root.Position).Magnitude
            local g
            if wantArea and spot.dest == wantArea then
                g = 1
            elseif not spot.dest then
                g = 2
            elseif spot.dest ~= here then
                g = 3
            end
            if g then
                table.insert(groups[g], {spot = spot, d = d})
            end
        end
    end
    for _, list in ipairs(groups) do
        if #list > 0 then
            table.sort(list, function(a, b) return a.d < b.d end)
            return list[1].spot, list[1].d
        end
    end
    return nil
end

function Tree.portalIfFar(humanoid, root, dist, pos, name, wantArea)
    local here = Tree.currentArea(root)
    local otherArea = wantArea ~= nil and here ~= nil and wantArea ~= here
    local far = dist > CFG.TREE_PORTAL_DIST
    local otherIsland = dist > 150 and (Tree.noRouteTo(pos) or otherArea)
    if not far and not otherIsland then
        return false
    end

    -- mantem o mesmo portal enquanto for para a mesma area (nao fica trocando)
    local C = Tree.portalChoice
    local spot
    if C and C.area == wantArea and C.spot.blocked < os.clock() then
        spot = C.spot
    else
        spot = Tree.portalFor(root, wantArea)
        if spot then
            Tree.portalChoice = {area = wantArea, spot = spot}
            log(string.format("Portal escolhido para %s (%s): %s -> %s", name or "recurso",
                tostring(wantArea), spot.name or "?", tostring(spot.dest or "desconhecido")))
        end
    end
    if spot then
        Tree.usePortal(humanoid, root, spot, dist, name)
        return true
    end
    if not far then
        return false -- outra ilha sem portal conhecido: tenta andar mesmo
    end
    -- nenhum portal conhecido: procura, sem andar
    Tree.findPortals()
    requestStreamAt(root.Position)
    setSprint(false)
    clearRoute()
    pcall(function() humanoid:MoveTo(root.Position) end)
    Tree.portalChoice = nil
    Tree.setStatus(string.format("Próximo: %s a %.0f studs (portal obrigatório)\nProcurando portal... (%d conhecidos)",
        name or "recurso", dist, Tree.portalCount()))
    return true
end

----------------------------------------------------------------
-- AREA DE UMA POSICAO e MEMORIA DOS MOBS (combate usa os portais do farm)
----------------------------------------------------------------
-- area de um ponto = area da coisa conhecida (recurso/portal) mais perto dele
function Tree.areaAt(pos)
    local best, bestD
    local function consider(p, area)
        if area then
            local d = (p - pos).Magnitude
            if d < 700 and (not bestD or d < bestD) then
                best, bestD = area, d
            end
        end
    end
    for _, m in pairs(Tree.memory) do
        consider(m.pos, m.area)
    end
    for _, sp in pairs(Tree.portalSpots) do
        consider(sp.pos, sp.area)
    end
    return best
end

Move.mobMemory = {}
Move.lastMobRemember = 0

function Move.rememberMobs()
    if os.clock() - Move.lastMobRemember < 2 then
        return
    end
    Move.lastMobRemember = os.clock()
    for obj in pairs(mobs) do
        if obj.Parent then
            local p = getMobPos(obj)
            local name = mobNameOf(obj)
            if p and name then
                Move.mobMemory[obj] = {pos = p, name = name, area = Tree.areaAt(p), t = os.clock()}
            end
        end
    end
end

-- nenhum mob selecionado carregado: anda ate onde ja viu um, ou pega o portal da area dele
function Move.goToMobArea(humanoid, root)
    if Tree.portalCount() == 0 then
        Tree.findPortals()
    end
    -- 1) memoria
    local best, bestD
    for obj, m in pairs(Move.mobMemory) do
        if selectedMobs[m.name] and not isIgnored(obj) then
            local d = (m.pos - root.Position).Magnitude
            if not bestD or d < bestD then
                best, bestD = m, d
            end
        end
    end
    if best then
        if Tree.portalIfFar(humanoid, root, bestD, best.pos, best.name, best.area) then
            return true
        end
        if bestD < 40 then
            for obj, m in pairs(Move.mobMemory) do
                if (m.pos - best.pos).Magnitude < 40 then
                    Move.mobMemory[obj] = nil
                end
            end
            return false
        end
        currentTarget = nil
        requestStreamAt(best.pos)
        setSprint(autoSprint)
        followPath(humanoid, root, best.pos)
        setFarmStatus(string.format("Próximo: %s a %.0f studs\nIndo até onde já viu um", best.name, bestD))
        return true
    end
    -- 2) area conhecida do mob (ex.: esqueletos nas ruinas)
    local here = Tree.currentArea(root)
    for _, name in ipairs(CFG.MOB_NAMES) do
        local area = CFG.MOB_AREAS[name]
        if selectedMobs[name] and area and here ~= area then
            local spot = Tree.portalFor(root, area)
            if spot then
                Tree.usePortal(humanoid, root, spot, 9999, name .. " (" .. area .. ")")
                return true
            end
        end
    end
    return false
end

-- arvore mais perto que ainda existe
-- ferramenta que voce nao tem: os recursos dela ficam de fora por um tempo
Tree.noTool = {}
function Tree.toolMissing(tool)
    return (Tree.noTool[tool] or 0) > os.clock()
end

function Tree.pick(root)
    local best, bestD
    for obj in pairs(Tree.list) do
        if obj.Parent and not Tree.isIgnored(obj) and not Tree.toolMissing(Tree.toolFor(obj))
            and ((Tree.kindSkipUntil or {})[Tree.normName(obj.Name)] or 0) < os.clock() then
            local p = getMobPos(obj)
            if p then
                local d = (p - root.Position).Magnitude
                if (not bestD or d < bestD) and isAlive(obj) then
                    best, bestD = obj, d
                end
            end
        end
    end
    return best
end

-- raio do recurso no chao (pela caixa que envolve o modelo)
Tree.radiusCache = setmetatable({}, {__mode = "k"})
function Tree.radius(obj)
    local r = Tree.radiusCache[obj]
    if r then
        return r
    end
    local ok, size = pcall(function()
        if obj:IsA("Model") then
            local _, sz = obj:GetBoundingBox()
            return sz
        end
        return obj.Size
    end)
    r = (ok and size) and math.clamp(math.max(size.X, size.Z) / 2 - 1, 0, 15) or 0
    -- arvore: o tronco e fino, a copa nao conta
    if Tree.kindByKey[Tree.normName(obj.Name)] and Tree.kindByKey[Tree.normName(obj.Name)].group == "tree" then
        r = math.min(r, 1.5)
    end
    Tree.radiusCache[obj] = r
    return r
end

-- parte para mirar: o tronco (a parte visivel mais baixa)
Tree.ORE_PART_NAMES = {"hitbox", "hb", "node", "ore", "rock", "main", "core", "stone", "base"}

function Tree.aimPart(tree)
    local k = Tree.kindByKey[Tree.normName(tree.Name)]
    if k and k.group == "ore" then
        -- minerio: a parte principal (PrimaryPart, nome conhecido ou a maior), nao a mais baixa
        if tree:IsA("Model") and tree.PrimaryPart then
            return tree.PrimaryPart
        end
        local named, biggest, bigVol
        for _, d in ipairs(tree:GetDescendants()) do
            if d:IsA("BasePart") then
                local n = d.Name:lower()
                if not named then
                    for _, w in ipairs(Tree.ORE_PART_NAMES) do
                        if n == w or n:find(w, 1, true) then
                            named = d
                            break
                        end
                    end
                end
                local v = d.Size.X * d.Size.Y * d.Size.Z
                if d.Transparency < 0.95 and (not bigVol or v > bigVol) then
                    biggest, bigVol = d, v
                end
            end
        end
        return named or biggest or (tree:IsA("BasePart") and tree) or getAimPart(tree)
    end
    local best
    for _, d in ipairs(tree:GetDescendants()) do
        if d:IsA("BasePart") and d.Transparency < 0.95 then
            if not best or d.Position.Y < best.Position.Y then
                best = d
            end
        end
    end
    return best or getAimPart(tree)
end

-- um golpe na arvore: RemoteEvent RequestSwing(part) + o secundario, se ligado
Tree.loggedSwing = false
-- retorna: golpe saiu?, texto para o status
function Tree.hit(tool, tree)
    -- clique ligado: usa SO o clique no objeto
    local part = Tree.aimPart(tree)
    if not part then
        return false, "sem parte visivel"
    end
    local remote = getRemote("RequestSwing")
    if not remote then
        return false, "RequestSwing nao encontrado"
    end
    local ok, err = pcall(function()
        Console.fire(remote, part)
    end)
    if not Tree.loggedSwing then
        Tree.loggedSwing = true
        log("[ENVIADO] RequestSwing(" .. fmtArg(part) .. ")" .. (ok and "" or (" ERRO: " .. tostring(err))))
    end
    return ok, ok and "RequestSwing(part)" or ("erro: " .. tostring(err))
end

function Tree.drop(reason, seconds)
    local t = Tree.target
    if t then
        Tree.ignore(t, seconds)
        log("Arvore " .. t.Name .. ": " .. reason)
    end
    Tree.target = nil
    Tree.start = 0
    waypoints = nil
    clearRoute()
end

function Tree.step()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not humanoid or not root or humanoid.Health <= 0 then
        setSprint(false)
        Tree.setStatus("Aguardando personagem...")
        return
    end

    -- passando pelo portal: espera o teleporte (vale com ou sem alvo)
    if os.clock() < Tree.portalWait then
        Tree.setStatus("Atravessando o portal...")
        return
    end
    if not Tree.portalArrived then
        Tree.portalArrived = true
        Tree.afterPortal(root)
        return
    end

    Tree.remember()

    -- recurso atual quebrou ou sumiu
    local t = Tree.target
    if t and (not t.Parent or not isAlive(t)) then
        Tree.drop(Tree.start > 0 and "coletado" or "sumiu", 90)
        t = nil
    end

    if not t then
        t = Tree.pick(root)
        Tree.target = t
        Tree.start = 0
        waypoints = nil
    end

    ------------------------------------------------------------
    -- NADA CARREGADO PERTO: vai pela memoria ou pelo portal
    ------------------------------------------------------------
    if not t then
        local mem, memD = Tree.nearestMemory(root)
        if mem then
            Tree.idle = false
            -- ja vai com a ferramenta certa na mao
            local mk = Tree.kindByKey[mem.key]
            if mk then
                Tree.setEquipKind(mk.tool)
                ensureSword(character, humanoid)
            end
            if Tree.portalIfFar(humanoid, root, memD, mem.pos, mem.name, mem.area) then
                return
            end
            -- anda ate onde ja viu um recurso desse tipo
            if memD < 40 then
                Tree.forgetNear(mem.pos, 40) -- chegou e nao tem nada: esquece
                return
            end
            currentTarget = nil
            requestStreamAt(mem.pos)
            setSprint(autoSprint)
            if followPath(humanoid, root, mem.pos) == "preso" then
                Tree.forgetNear(mem.pos, 40)
                return
            end
            Tree.setStatus(string.format("Próximo: %s a %.0f studs\nIndo até onde já viu um", mem.name, memD))
            return
        end

        -- nenhum recurso: fica parado, sem rota e sem portal
        Tree.aimTarget = nil
        if not Tree.idle then
            Tree.idle = true
            pcall(function() humanoid:MoveTo(root.Position) end)
            waypoints = nil
            currentTarget = nil
        end
        setSprint(false)
        clearRoute()
        local n = 0
        for _ in pairs(Tree.list) do
            n += 1
        end
        Tree.setStatus("Nenhum recurso ligado encontrado\nParado, esperando aparecer algum")
        return
    end

    Tree.idle = false
    local tpos = getMobPos(t)
    if not tpos then
        Tree.drop("sem posicao", 30)
        return
    end

    -- ferramenta certa para esse recurso (machado, picareta ou pa)
    local needTool = Tree.toolFor(t)
    Tree.setEquipKind(needTool)
    if not Equip.toolAvailable(needTool) then
        Tree.noTool[needTool] = os.clock() + 60
        log(string.format("Sem %s (nem na hotbar nem na mochila): pulando %s por 60s",
            Tree.toolLabel(needTool), t.Name))
        Tree.target = nil
        Tree.start = 0
        return
    end
    local tool, equipped = ensureSword(character, humanoid)
    local toolLabel = Tree.toolLabel(CFG.EQUIP_KIND)

    -- longe demais ou sem caminho por terra (outra ilha): portal
    local treeDist = (tpos - root.Position).Magnitude
    if Tree.portalIfFar(humanoid, root, treeDist, tpos, t.Name, Tree.areaKey(Tree.areaOf(t))) then
        return
    end
    currentTarget = t -- usado pela rota (depois do portal, para nao descartar a rota dele)
    if treeDist > 80 then
        requestStreamAt(tpos)
    end

    -- minerio e pedra sao grandes: mede da BORDA e para do lado de fora
    local rad = Tree.radius(t)
    local offset = Vector3.new(root.Position.X - tpos.X, 0, root.Position.Z - tpos.Z)
    local centerDist = offset.Magnitude
    local dist = math.max(centerDist - rad, 0)
    local away = centerDist > 0.1 and offset.Unit or Vector3.new(1, 0, 0)
    local range = CFG.TREE_RANGE
    local keep = math.min(CFG.TREE_KEEP, range - 1)
    local desired = (keep + range) / 2
    local standPos = Vector3.new(tpos.X + away.X * (rad + desired), root.Position.Y,
        tpos.Z + away.Z * (rad + desired))

    if dist > range then
        setSprint(autoSprint)
        if followPath(humanoid, root, standPos) == "preso" then
            Tree.drop("preso no caminho", 60)
            return
        end
        Tree.setStatus(string.format("Próximo: %s a %.0f studs%s%s\n%s",
            t.Name, treeDist, sprinting and " - correndo" or "",
            Stuck.level > 0 and (" - desviando (" .. Stuck.level .. ")") or "",
            equipped and tool.Name or ("equipando " .. toolLabel .. "...")))
        return
    end

    -- perto: para, olha para o recurso e bate
    setSprint(false)
    clearRoute()
    if dist < keep then
        humanoid:MoveTo(standPos)
    else
        humanoid:MoveTo(root.Position)
    end
    root.CFrame = CFrame.lookAt(root.Position, Vector3.new(tpos.X, root.Position.Y, tpos.Z))

    if Tree.start == 0 then
        Tree.start = os.clock()
        Tree.startSnap = Move.healthSnap(t)
        Tree.hitEventAtStart = Tree.lastHitEvent
    end
    if os.clock() - Tree.start > CFG.TREE_TIMEOUT then
        local damaged = (Tree.startSnap and Move.tookDamage(t, Tree.startSnap))
            or Tree.lastHitEvent > (Tree.hitEventAtStart or 0)
        if not damaged then
            -- nao tirou nada: guarda; 2 vezes no mesmo tipo = pula o tipo por 5 min
            local key = Tree.normName(t.Name)
            Tree.failKind = Tree.failKind or {}
            Tree.failKind[key] = (Tree.failKind[key] or 0) + 1
            if Tree.failKind[key] >= 2 then
                Tree.kindSkipUntil = Tree.kindSkipUntil or {}
                Tree.kindSkipUntil[key] = os.clock() + 300
                Tree.failKind[key] = 0
                log(string.format("%s nao perdeu vida 2 vezes com %s: pulando %s por 5 min "
                    .. "(pode precisar de ferramenta melhor)", t.Name,
                    type(Equip.heldName) == "string" and Equip.heldName or "?", t.Name))
            end
        end
        Tree.drop(damaged and "tempo esgotado" or "nao perdeu vida", 120)
        return
    end

    if not equipped then
        Tree.setStatus(tool and ("Equipando " .. tool.Name .. "...")
            or ("Sem " .. toolLabel .. " na hotbar: colocando da mochila na hotbar..."))
        return
    end

    -- o menor tempo que o servidor aceita = o tempo do EquippedChanged (ex.: 0.6)
    local swingDelay = math.max(CFG.TREE_DELAY, Equip.cooldown or 0.6)
    if os.clock() - Tree.lastHit >= swingDelay and os.clock() >= (Tree.retryAt or 0)
        and Tree.animFree(CFG.EQUIP_KIND) then
        local okHit, method = Tree.hit(tool, t)
        Tree.method = method
        if okHit then
            Tree.lastHit = os.clock()
            Tree.playSwing(CFG.EQUIP_KIND)
        else
            Tree.retryAt = os.clock() + 0.15
        end
    end

    Tree.setStatus(string.format("Coletando %s (%.1f studs) - %.0fs\n%s (%s) | golpe a cada %.2fs | %s",
        t.Name, dist, os.clock() - Tree.start,
        type(Equip.heldName) == "string" and Equip.heldName or tool.Name,
        Equip.heldCategory or "?", swingDelay, Tree.method))
end

----------------------------------------------------------------
-- ANIMACAO DA BATIDA: toca a animacao de golpe junto com cada golpe, e o proximo
-- golpe so sai DEPOIS que a animacao terminar (nunca corta no meio).
----------------------------------------------------------------
CFG.TREE_SWING_ANIM = true
Tree.animCache = {}
Tree.animTracks = setmetatable({}, {__mode = "k"})
Tree.animPlaying = false
Tree.animStarted = 0
Tree.animLen = 0

Tree.ANIM_WORDS = {
    axe = {"chop", "axe", "woodcut", "swing", "attack", "slash", "hit", "use"},
    pickaxe = {"mine", "pick", "mining", "swing", "attack", "slash", "hit", "use"},
}

-- animacoes do jogo com nome de golpe (para escolher no menu)
function Tree.animCandidates()
    local list, seen = {}, {}
    local words = {"chop", "axe", "mine", "pick", "swing", "attack", "slash", "hit", "use", "tool", "melee", "harvest"}
    local roots = {game:GetService("ReplicatedStorage")}
    local ps = player:FindFirstChild("PlayerScripts")
    if ps then table.insert(roots, ps) end
    if player.Character then table.insert(roots, player.Character) end
    for _, rootObj in ipairs(roots) do
        local ok, all = pcall(function() return rootObj:GetDescendants() end)
        if ok then
            for _, d in ipairs(all) do
                if d:IsA("Animation") and not seen[d.AnimationId] then
                    local n = (d.Name .. " " .. (d.Parent and d.Parent.Name or "")):lower()
                    for _, w in ipairs(words) do
                        if n:find(w, 1, true) then
                            seen[d.AnimationId] = true
                            table.insert(list, d)
                            break
                        end
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.Name < b.Name end)
    return list
end

function Tree.findSwingAnim(kind)
    local cached = Tree.animCache[kind]
    if cached ~= nil then
        return cached or nil
    end
    local words = Tree.ANIM_WORDS[kind] or Tree.ANIM_WORDS.axe
    local best, bestScore
    for _, d in ipairs(Tree.animCandidates()) do
        local n = (d.Name .. " " .. (d.Parent and d.Parent.Name or "")):lower()
        for i, w in ipairs(words) do
            if n:find(w, 1, true) then
                if not bestScore or i < bestScore then
                    best, bestScore = d, i
                end
                break
            end
        end
    end
    if not best then
        local animate = player.Character and player.Character:FindFirstChild("Animate")
        local slash = animate and animate:FindFirstChild("toolslash")
        best = slash and slash:FindFirstChildOfClass("Animation")
    end
    Tree.animCache[kind] = best or false
    log("Animacao da batida (" .. kind .. "): " .. (best and best:GetFullName() or "nenhuma"))
    return best
end

function Tree.swingTrack(kind)
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local anim = Tree.findSwingAnim(kind)
    if not humanoid or not anim then
        return nil
    end
    local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid
    Tree.animTracks[animator] = Tree.animTracks[animator] or {}
    local track = Tree.animTracks[animator][anim]
    if not track then
        local ok, t = pcall(function() return animator:LoadAnimation(anim) end)
        if not ok or not t then
            return nil
        end
        track = t
        pcall(function() track.Priority = Enum.AnimationPriority.Action4 end)
        track.Looped = false
        track.Stopped:Connect(function()
            Tree.animPlaying = false
        end)
        Tree.animTracks[animator][anim] = track
    end
    return track
end

-- a animacao anterior ja terminou? (so entao sai o proximo golpe)
function Tree.animFree(kind)
    if not CFG.TREE_SWING_ANIM then
        return true
    end
    -- seguranca: se o aviso de fim nao chegar, libera depois do tempo da animacao
    if Tree.animPlaying and os.clock() > Tree.animStarted + math.max(Tree.animLen, 0.3) + 0.25 then
        Tree.animPlaying = false
    end
    if Tree.animPlaying then
        return false
    end
    local track = Tree.swingTrack(kind)
    if track and track.Length <= 0 then
        -- ainda carregando: espera ate 1 s
        Tree.animLoadSince = Tree.animLoadSince or os.clock()
        return os.clock() - Tree.animLoadSince > 1
    end
    Tree.animLoadSince = nil
    return true
end

function Tree.playSwing(kind)
    if not CFG.TREE_SWING_ANIM then
        return
    end
    local track = Tree.swingTrack(kind)
    if not track then
        return
    end
    pcall(function()
        Tree.animPlaying = true
        Tree.animStarted = os.clock()
        Tree.animLen = track.Length > 0 and track.Length or (Equip.cooldown or 0.6)
        track:Play(0.1, 1, 1)
    end)
end

local function stopMoving()
    local character = player and player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if humanoid and root then
        pcall(function()
            humanoid:MoveTo(root.Position)
        end)
    end
    waypoints = nil
    currentTarget = nil
    pcall(setSprint, false)
    pcall(clearRoute)
end

----------------------------------------------------------------
-- PLAYER: Speed manual
----------------------------------------------------------------
Move.speedOn = false
Move.speed = 32

function Move.parts()
    local character = player.Character
    return character,
        character and character:FindFirstChildOfClass("Humanoid"),
        character and character:FindFirstChild("HumanoidRootPart")
end

function Move.restoreSpeed()
    local _, humanoid = Move.parts()
    if humanoid and Move.origSpeed then
        pcall(function()
            humanoid.WalkSpeed = Move.origSpeed
        end)
    end
    Move.origSpeed = nil
end

function Move.stopAll()
    Move.speedOn = false
    Move.restoreSpeed()
end

Move.kite = {retreatUntil = 0, hits = 0}

-- tomou dano durante o combate: recua na hora e (opcional) aumenta a distancia segura
function Move.watchHealth(character)
    local humanoid = character and character:WaitForChild("Humanoid", 10)
    if not humanoid then
        return
    end
    local last = humanoid.Health
    connect(humanoid.HealthChanged, function(hp)
        local lost = last - hp
        last = hp
        if lost <= 0 or not farmEnabled or hp <= 0 then
            return
        end
        local K = Move.kite
        K.hits += 1
        K.retreatUntil = os.clock() + 0.7
        Move.dodge.holdUntil = os.clock() + 0.8
        local msg = string.format("Tomou %.0f de dano (hit %d)", lost, K.hits)
        if CFG.DODGE_LEARN and CFG.KEEP_DISTANCE < CFG.ATTACK_RANGE - 1.5 then
            CFG.KEEP_DISTANCE = math.min(CFG.KEEP_DISTANCE + 0.5, CFG.ATTACK_RANGE - 1.5)
            msg ..= string.format(" -> distancia segura agora %.1f", CFG.KEEP_DISTANCE)
        end
        log(msg)
        if Move.keepBox then
            Move.keepBox.Text = tostring(CFG.KEEP_DISTANCE)
        end
    end)
end

----------------------------------------------------------------
-- DESVIO FORTE: roda TODO FRAME, preve onde cada slime vai estar e foge antes
----------------------------------------------------------------
Move.dodge = {active = false, track = {}, near = {}, lastNear = 0, holdUntil = 0, radius = {}}

CFG.DODGE_LOOKAHEAD = 0.4       -- segundos de previsao da posicao do slime
CFG.DODGE_MARGIN = 3            -- folga extra alem da distancia segura antes de parar de recuar
CFG.DODGE_MODE = "pulo"         -- "pulo" (pula para tras), "correr" ou "teleporte" (passo instantaneo)
CFG.DODGE_RUN = 30              -- velocidade minima ao recuar (studs/s), independente do WalkSpeed
CFG.DASH_SPEED = 55             -- forca do pulo para tras
CFG.DASH_UP = 24                -- altura do pulo para tras
CFG.DASH_TP = 7                 -- tamanho do passo no modo teleporte
CFG.DASH_COOLDOWN = 0.45        -- tempo minimo entre pulos/passos
CFG.DODGE_MAX_STEP = 1.5        -- diferenca de altura maxima do chao no recuo (o slime precisa conseguir seguir)
CFG.ALWAYS_SWING = true         -- golpeia o alvo sempre, mesmo achando que esta fora do alcance
CFG.DODGE_SCAN = 40             -- slimes ate essa distancia contam como ameaca

function Move.flat(v)
    return Vector3.new(v.X, 0, v.Z)
end

function Move.dodgeRadius(obj)
    local D = Move.dodge
    local r = D.radius[obj]
    if not r then
        local part = getAimPart(obj)
        r = part and math.clamp(math.max(part.Size.X, part.Size.Z) / 2, 0.5, 8) or 1.5
        D.radius[obj] = r
    end
    return r
end

-- velocidade do slime: fisica da parte + medida pela posicao (usa a mais perigosa)
function Move.dodgeVelocity(obj, pos, now, towardMe)
    local D = Move.dodge
    local tr = D.track[obj]
    if not tr then
        tr = {pos = pos, t = now, vel = Vector3.zero}
        D.track[obj] = tr
    end
    local dt = now - tr.t
    if dt >= 1 / 30 then
        local measured = (pos - tr.pos) / dt
        tr.vel = tr.vel * 0.35 + measured * 0.65
        tr.pos, tr.t = pos, now
    end

    local physics = Vector3.zero
    pcall(function()
        local part = obj:IsA("BasePart") and obj or getAimPart(obj)
        if part then
            physics = part.AssemblyLinearVelocity
        end
    end)

    if Move.flat(physics):Dot(towardMe) > Move.flat(tr.vel):Dot(towardMe) then
        return physics
    end
    return tr.vel
end

-- altura do chao num ponto (nil = buraco)
function Move.groundY(pos)
    local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -18, 0), directParams)
    return hit and hit.Position.Y
end

-- direcao de fuga: sem parede, com chao NO MESMO NIVEL (o slime consegue seguir),
-- preferindo andar em volta do slime (circular) em vez de fugir em linha reta
function Move.dodgeDirection(root, ideal, character, ignoreObj, far)
    local filter = {character}
    if routeFolder then table.insert(filter, routeFolder) end
    if ignoreObj then table.insert(filter, ignoreObj) end
    directParams.FilterDescendantsInstances = filter

    local D = Move.dodge
    D.side = D.side or 1
    local floor = Move.groundY(root.Position) or (root.Position.Y - 3)
    local base = math.atan2(ideal.Z, ideal.X)
    local steps = far and {3, 6, 9, 12} or {3, 6}

    local function test(deg)
        local a = base + math.rad(deg)
        local dir = Vector3.new(math.cos(a), 0, math.sin(a))
        local reach = steps[#steps]
        if Workspace:Raycast(root.Position, dir * reach, directParams)
            or Workspace:Raycast(root.Position - Vector3.new(0, 1.8, 0), dir * reach, directParams) then
            return nil
        end
        for _, k in ipairs(steps) do
            local gy = Move.groundY(root.Position + dir * k)
            -- sem chao, degrau alto ou descida grande: o slime nao segue
            if not gy or math.abs(gy - floor) > CFG.DODGE_MAX_STEP then
                return nil
            end
        end
        return dir
    end

    -- primeiro o lado preferido (circulando), depois o outro, depois para tras
    for _, deg in ipairs({45, 25, 70, 0, 95, 120}) do
        local dir = test(deg * D.side)
        if dir then
            return dir, true
        end
    end
    D.side = -D.side
    for _, deg in ipairs({45, 25, 70, 95, 120, 150}) do
        local dir = test(deg * D.side)
        if dir then
            return dir, true
        end
    end
    return nil, false
end

function Move.dodgeStep()
    local D = Move.dodge
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not (farmEnabled and CFG.DODGE) or not humanoid or not root
        or humanoid.Health <= 0 then
        if D.active then
            D.active = false
            if humanoid then humanoid.AutoRotate = true end
        end
        return
    end

    local now = os.clock()
    local myPos = root.Position

    -- lista de slimes por perto (atualiza 5x por segundo)
    if now - D.lastNear > 0.2 then
        D.lastNear = now
        table.clear(D.near)
        for obj in pairs(mobs) do
            if obj.Parent and not isIgnored(obj) then
                local p = getMobPos(obj)
                if p and (Move.flat(p - myPos)).Magnitude < CFG.DODGE_SCAN and isAlive(obj) then
                    table.insert(D.near, obj)
                end
            end
        end
        for obj in pairs(D.track) do
            if not obj.Parent then
                D.track[obj] = nil
                D.radius[obj] = nil
            end
        end
    end

    local magicNow = weaponMode == "scepter"
    local keep, range = Move.combatRanges(magicNow)
    -- recua no maximo ate a beirada do alcance (para continuar acertando)
    local releaseGap = math.max(math.min(keep + CFG.DODGE_MARGIN, range - 0.5), keep)
    local lookahead = CFG.DODGE_LOOKAHEAD
    pcall(function()
        lookahead += math.min(player:GetNetworkPing(), 0.3)
    end)

    local push = Vector3.zero
    local danger = false
    local worstGap = math.huge
    local worstObj

    for _, obj in ipairs(D.near) do
        local pos = getMobPos(obj)
        if pos then
            local rel = Move.flat(myPos - pos)
            local d = rel.Magnitude
            local towardMe = d > 0.1 and rel.Unit or Vector3.new(1, 0, 0)
            local r = Move.dodgeRadius(obj)
            local vel = Move.dodgeVelocity(obj, pos, now, towardMe)
            local closing = Move.flat(vel):Dot(towardMe)

            -- pulando na minha direcao: preve mais longe
            local la = lookahead
            if vel.Y > 4 and closing > 0 then
                la *= 1.8
            end

            local gapNow = d - r
            local predicted = pos + Move.flat(vel) * la
            local gapPred = Move.flat(myPos - predicted).Magnitude - r
            local gap = math.min(gapNow, gapPred)

            local limit = keep
            if D.active then
                limit = releaseGap -- so para de recuar com folga, mas dentro do alcance
            end

            -- vindo rapido e a previsao diz que vai invadir a distancia segura
            local coming = closing > CFG.DODGE_SPEED and gapPred < keep + 1

            if gap < limit or coming then
                danger = true
                local weight = math.max(limit + 2 - gap, 0.5) + math.max(closing, 0) * 0.3
                push += towardMe * weight
            end
            if gap < worstGap then
                worstGap, worstObj = gap, obj
            end
        end
    end

    if danger then
        D.holdUntil = now + CFG.DODGE_TIME
    end

    if danger or now < D.holdUntil then
        if push.Magnitude < 0.01 then
            push = D.lastDir or Vector3.new(1, 0, 0)
        end
        local wantFar = CFG.DODGE_MODE ~= "correr"
        local dir, farOk = Move.dodgeDirection(root, push.Unit, character, worstObj, wantFar)
        if not dir and wantFar then
            dir = Move.dodgeDirection(root, push.Unit, character, worstObj, false)
            farOk = false
        end
        -- encurralado: anda de lado colado no slime em vez de subir/pular num lugar ruim
        dir = dir or (push.Unit:Cross(Vector3.yAxis).Unit * D.side)
        D.lastDir = dir
        D.active = true
        D.gap = worstGap

        humanoid.AutoRotate = false
        humanoid:MoveTo(myPos + dir * 12)
        setSprint(autoSprint)

        local vel = root.AssemblyLinearVelocity
        local onGround = humanoid.FloorMaterial ~= Enum.Material.Air
        local canDash = now - (D.lastDash or 0) > CFG.DASH_COOLDOWN

        if CFG.DODGE_MODE == "teleporte" and canDash and danger and farOk then
            -- passo instantaneo para tras
            D.lastDash = now
            root.CFrame = root.CFrame + dir * CFG.DASH_TP
        elseif CFG.DODGE_MODE == "pulo" and canDash and danger and onGround and farOk then
            -- pula para tras com forca
            D.lastDash = now
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
            root.AssemblyLinearVelocity = dir * CFG.DASH_SPEED + Vector3.new(0, CFG.DASH_UP, 0)
        else
            -- garante velocidade de recuo (o andar normal e lento demais)
            local h = Move.flat(vel)
            if h:Dot(dir) < CFG.DODGE_RUN then
                root.AssemblyLinearVelocity = dir * CFG.DODGE_RUN + Vector3.new(0, vel.Y, 0)
            end
        end

        -- continua de frente para o alvo para conseguir bater
        local face = currentTarget and getMobPos(currentTarget)
        if face then
            root.CFrame = CFrame.lookAt(myPos, Vector3.new(face.X, myPos.Y, face.Z))
        end
    elseif D.active then
        D.active = false
        humanoid.AutoRotate = true
        humanoid:MoveTo(myPos)
    end
end

----------------------------------------------------------------
-- VIDA DO ALVO (usada para saber se o recurso perdeu vida)
----------------------------------------------------------------

-- foto de todos os numeros do alvo (vida em atributo, Humanoid, NumberValue...)
function Move.healthSnap(target)
    local snap = {}
    local list = {target}
    local n = 0
    for _, d in ipairs(target:GetDescendants()) do
        n += 1
        if n > 80 then break end
        table.insert(list, d)
    end
    for i, inst in ipairs(list) do
        for k, v in pairs(inst:GetAttributes()) do
            if type(v) == "number" then
                snap[i .. ":" .. k] = v
            end
        end
        if inst:IsA("Humanoid") then
            snap[i .. ":Health"] = inst.Health
        elseif inst:IsA("NumberValue") or inst:IsA("IntValue") then
            snap[i .. ":Value"] = inst.Value
        end
    end
    return snap
end

function Move.tookDamage(target, before)
    if not target.Parent or not isAlive(target) then
        return true
    end
    local after = Move.healthSnap(target)
    for k, v in pairs(before) do
        if after[k] and after[k] < v - 0.001 then
            return true
        end
    end
    return false
end

----------------------------------------------------------------
-- ATAQUE DE VERDADE NO MOB (combate)
-- O Above ataca/lanca a magia na direcao do MOUSE. O script usa a mira virtual:
-- o jogo acha que a camera esta virada para o mob, sem a sua camera nem o seu
-- cursor se mexerem. Se nao der (cursor em cima da interface): o cetro usa o
-- RequestShoot (tiro direto); a espada espera (nunca usa RequestSwing).
----------------------------------------------------------------

function Move.guiAt(point)
    local pg = player:FindFirstChildOfClass("PlayerGui")
    if not pg then
        return false
    end
    local ok, objs = pcall(function()
        return pg:GetGuiObjectsAtPosition(point.X, point.Y)
    end)
    if not ok or not objs then
        return false
    end
    for _, o in ipairs(objs) do
        if (o:IsA("GuiButton") or o:IsA("TextBox") or o.Active) and o.Visible then
            local interactable = true
            pcall(function() interactable = o.Interactable ~= false end)
            local sg = o:FindFirstAncestorWhichIsA("ScreenGui")
            if interactable and (not sg or sg.Enabled) then
                return true
            end
        end
    end
    return false
end

Move.clickParams = RaycastParams.new()
Move.clickParams.FilterType = Enum.RaycastFilterType.Exclude

-- ponto da tela em cima do mob (visivel, sem nada na frente, sem interface)
-- cabeca do mob/boss: parte "Head" (ou com head/hat/helmet no nome); sem isso, a parte mais alta
-- cabeca do boss/minion. Cuidado: os GreenNutcracker ficam DENTRO do NutcrackerBoss,
-- entao a busca ignora pecas que estao dentro de um minion (senao mirava na cabeca dele)
Move.headCache = setmetatable({}, {__mode = "k"})
function Move.headOf(target)
    local c = Move.headCache[target]
    if c and c.part and c.part.Parent and os.clock() - c.at < 2 then
        return c.part
    end
    local function ownPart(d)
        local p = d.Parent
        while p and p ~= target do
            if normalizeName(p.Name) == "greennutcracker" then
                return false -- peca de outro modelo (minion) dentro do boss
            end
            p = p.Parent
        end
        return true
    end
    local exact, named, best, bestY
    for _, d in ipairs(target:GetDescendants()) do
        if d:IsA("BasePart") and ownPart(d) then
            local n = d.Name:lower()
            if n == "head" then
                exact = d
                break
            elseif not named and (n:find("head", 1, true) or n:find("helmet", 1, true)) then
                named = d
            end
            if d.Transparency < 0.95 then
                local top = d.Position.Y + d.Size.Y / 2
                if not bestY or top > bestY then best, bestY = d, top end
            end
        end
    end
    local part = exact or named or best
    Move.headCache[target] = {part = part, at = os.clock()}
    return part
end

function Move.mobScreenPoint(target, prefer)
    local cam = Workspace.CurrentCamera
    local filter = {player.Character}
    if routeFolder then table.insert(filter, routeFolder) end
    Move.clickParams.FilterDescendantsInstances = filter
    local parts = {}
    if target:IsA("BasePart") then
        table.insert(parts, target)
    end
    local preferPart = prefer
    -- cabeca pedida: SEMPRE nela (nada de cair no torso); so precisa estar na tela
    if preferPart and preferPart.Parent then
        local sp, onScreen = cam:WorldToViewportPoint(preferPart.Position)
        local vp0 = cam.ViewportSize
        if onScreen and sp.Z > 0 and sp.X > 2 and sp.Y > 2 and sp.X < vp0.X - 2 and sp.Y < vp0.Y - 2 then
            return Vector2.new(sp.X, sp.Y)
        end
        return nil
    end
    for _, d in ipairs(target:GetDescendants()) do
        if d:IsA("BasePart") then
            table.insert(parts, d)
        end
    end
    -- a maior parte primeiro (o corpo do mob); a preferida (cabeca) antes de todas
    table.sort(parts, function(a, b)
        return a.Size.Magnitude > b.Size.Magnitude
    end)
    if preferPart then
        table.insert(parts, 1, preferPart)
    end
    local vp = cam.ViewportSize
    for _, p in ipairs(parts) do
        local sp, onScreen = cam:WorldToViewportPoint(p.Position)
        if onScreen and sp.Z > 0 and sp.X > 10 and sp.Y > 10 and sp.X < vp.X - 10 and sp.Y < vp.Y - 10 then
            local point = Vector2.new(sp.X, sp.Y)
            local ray = cam:ViewportPointToRay(sp.X, sp.Y)
            local hit = Workspace:Raycast(ray.Origin, ray.Direction * 2000, Move.clickParams)
            local onMob = hit and (hit.Instance == target or hit.Instance:IsDescendantOf(target))
            -- parte invisivel (hitbox) pode nao bater no raio: aceita se nada estiver na frente
            if not hit or onMob or (hit.Position - p.Position).Magnitude < math.max(p.Size.Magnitude, 3) then
                local inset = game:GetService("GuiService"):GetGuiInset()
                if not Move.guiAt(point - Vector2.new(0, inset.Y)) then
                    return point
                end
            end
        end
    end
    return nil
end

function Move.clickMob(target, prefer)
    if not VIM then
        return false, "sem VirtualInputManager"
    end
    if UIS:GetFocusedTextBox() then
        return false, "voce esta digitando"
    end
    local busy = false
    pcall(function()
        busy = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end)
    if busy then
        return false, "voce esta usando o mouse"
    end
    local inset = game:GetService("GuiService"):GetGuiInset()
    local here = UIS:GetMouseLocation()
    if Move.guiAt(Vector2.new(here.X, here.Y - inset.Y)) then
        return false, "mouse em cima da interface"
    end
    local point = Move.mobScreenPoint(target, prefer)
    if not point then
        return false, "mob fora da tela / tapado"
    end
    local x, y = point.X, point.Y
    local RunService = game:GetService("RunService")
    local ok = pcall(function()
        VIM:SendMouseMoveEvent(x - 1, y, game)
        RunService.RenderStepped:Wait()
        VIM:SendMouseMoveEvent(x, y, game)
        RunService.RenderStepped:Wait()
        RunService.RenderStepped:Wait()
        VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
        task.wait(0.05)
        VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
        task.wait(0.05)
        VIM:SendMouseMoveEvent(here.X, here.Y, game) -- cursor volta
    end)
    return ok, ok and "clique no mob" or "erro no clique"
end

-- ===== MAGIA DO CETRO =====
-- Da gravacao: a bola de fogo nasce na ponta do cetro e vai para o mouse; o servidor
-- confirma cada tiro com ProjectileEnded(id, posicao do impacto, SEU UserId, numero do
-- tiro). O numero do tiro sobe 1 a cada magia (306, 307, 308...), entao o cliente
-- provavelmente manda esse contador junto. O script testa os formatos com e sem
-- contador e fica com o que fizer o servidor responder ProjectileEnded com o seu UserId.
Move.lastOwnShot = 0     -- quando chegou o ultimo ProjectileEnded seu
Move.shotSeq = nil       -- ultimo numero de tiro visto
Move.magicCal = {try = 1, rounds = 0}
Move.magicLogged = {}

function Move.magicOrigin()
    local character = player.Character
    if not character then
        return nil
    end
    -- ponta do cetro: a parte do item na mao mais longe do corpo
    local root = character:FindFirstChild("HumanoidRootPart")
    local held = character:FindFirstChild("HeldTool")
    if held and root then
        local best, bestD
        for _, d in ipairs(held:GetDescendants()) do
            if d:IsA("BasePart") then
                local dist = (d.Position - root.Position).Magnitude
                if not bestD or dist > bestD then
                    best, bestD = d, dist
                end
            end
        end
        if best then
            return best.Position
        end
    end
    local head = character:FindFirstChild("Head")
    if head then
        return head.Position
    end
    return root and (root.Position + Vector3.new(0, 1.5, 0))
end

Move.MAGIC_FORMATS = {
    {"RequestShoot", "(origem, posicao)",          function(c) return {c.o, c.p} end},
    {"RequestShoot", "(origem, direcao)",          function(c) return {c.o, c.d} end},
    {"RequestShoot", "(origem, posicao, n)",       function(c) return {c.o, c.p, c.n} end},
    {"RequestShoot", "(origem, direcao, n)",       function(c) return {c.o, c.d, c.n} end},
    {"RequestShoot", "(n, origem, posicao)",       function(c) return {c.n, c.o, c.p} end},
    {"RequestShoot", "(n, origem, direcao)",       function(c) return {c.n, c.o, c.d} end},
    {"RequestShoot", "(posicao)",                  function(c) return {c.p} end},
    {"RequestShoot", "(direcao)",                  function(c) return {c.d} end},
    {"RequestShoot", "(posicao, n)",               function(c) return {c.p, c.n} end},
    {"RequestShoot", "(direcao, n)",               function(c) return {c.d, c.n} end},
    {"RequestShoot", "(CFrame)",                   function(c) return {CFrame.lookAt(c.o, c.p)} end},
    {"RequestShoot", "(CFrame, n)",                function(c) return {CFrame.lookAt(c.o, c.p), c.n} end},
    {"RequestShoot", "(origem, posicao, tempo)",   function(c) return {c.o, c.p, c.t} end},
    {"RequestShoot", "(origem, direcao, tempo)",   function(c) return {c.o, c.d, c.t} end},
    {"RequestShoot", "(item, origem, posicao)",    function(c) return {c.item, c.o, c.p} end},
    {"RequestShoot", "(item, origem, direcao)",    function(c) return {c.item, c.o, c.d} end},
    {"RequestUseItem", "(origem, posicao)",        function(c) return {c.o, c.p} end},
    {"RequestUseItem", "(origem, direcao)",        function(c) return {c.o, c.d} end},
    {"RequestUseItem", "(posicao)",                function(c) return {c.p} end},
    {"RequestUseItem", "(direcao)",                function(c) return {c.d} end},
}

function Move.castMagic(target)
    local origin = Move.magicOrigin()
    local part = getAimPart(target)
    local pos = part and part.Position or getMobPos(target)
    if not origin or not pos then
        return false, "sem origem/posicao"
    end
    -- mira onde o mob vai estar (velocidade x tempo de viagem da magia)
    local vel = Vector3.zero
    pcall(function() vel = part.AssemblyLinearVelocity end)
    local travel = math.clamp((pos - origin).Magnitude / 80, 0, 0.5)
    pos = pos + Vector3.new(vel.X, 0, vel.Z) * travel
    local ctx = {
        o = origin, p = pos, d = (pos - origin).Unit,
        n = (Move.shotSeq or 0) + 1,
        t = Workspace:GetServerTimeNow(),
        item = type(Equip.heldName) == "string" and Equip.heldName or "SoulScepter",
    }

    local C = Move.magicCal
    local function fire(idx)
        local F = Move.MAGIC_FORMATS[idx]
        local r = getRemote(F[1])
        if not r then
            return false
        end
        local args = F[3](ctx)
        local ok = pcall(function() Console.fire(r, table.unpack(args)) end)
        if not Move.magicLogged[idx] then
            Move.magicLogged[idx] = true
            log("[MAGIA] testando " .. F[1] .. F[2])
        end
        return ok
    end

    -- formato confirmado
    if C.fmt then
        fire(C.fmt)
        local F = Move.MAGIC_FORMATS[C.fmt]
        return true, "magia " .. F[1] .. F[2]
    end

    -- resultado do teste anterior: o servidor confirmou um tiro SEU?
    local W = C.window
    if W and os.clock() - W.t >= 1.2 then
        C.window = nil
        if Move.lastOwnShot >= W.t then
            C.fmt = W.idx
            local F = Move.MAGIC_FORMATS[C.fmt]
            log("MAGIA CONFIRMADA: " .. F[1] .. F[2])
            fire(C.fmt)
            return true, "magia " .. F[1] .. F[2]
        end
        C.try += 1
        if C.try > #Move.MAGIC_FORMATS then
            C.try = 1
            C.rounds += 1
            log("Magia: nenhum formato confirmou (volta " .. C.rounds .. ")")
        end
    end
    if not C.window then
        C.window = {t = os.clock(), idx = C.try}
    end
    fire(C.window.idx)
    local F = Move.MAGIC_FORMATS[C.window.idx]
    return true, string.format("testando %d/%d %s%s", C.window.idx, #Move.MAGIC_FORMATS, F[1], F[2])
end

----------------------------------------------------------------
-- GRAVADOR DA MAGIA: voce lanca a magia na mao e o script anota tudo por X segundos
--  * cada clique: onde o mouse apontava, camera, personagem, ponta do cetro, item
--  * cada objeto novo que aparece no mapa logo depois (a magia em si): posicao,
--    direcao e velocidade
--  * tudo que o servidor mandou nesse tempo (remotes recebidos)
-- No fim copia o log (Ctrl+V) e salva em hub_magia.txt
----------------------------------------------------------------
Move.recording = false

function Move.v3(v)
    return v and string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z) or "?"
end

function Move.recordEvent(name, packed)
    if not Move.recording then
        return
    end
    local R = Move.rec
    if #R.events < 300 then
        table.insert(R.events, {t = os.clock() - R.t0, text = name .. "(" .. Console.args(packed) .. ")"})
    end
end

function Move.recordMagic(seconds)
    if Move.recording then
        return
    end
    local R = {t0 = os.clock(), clicks = {}, objects = {}, events = {}}
    Move.rec = R
    Move.recording = true
    local mouse = player:GetMouse()
    local conns = {}
    log("===== GRAVANDO MAGIA por " .. seconds .. "s: lance a magia nos mobs AGORA =====")

    table.insert(conns, UIS.InputBegan:Connect(function(input, processed)
        if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
            return
        end
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local head = character and character:FindFirstChild("Head")
        local cam = Workspace.CurrentCamera
        table.insert(R.clicks, {
            t = os.clock() - R.t0,
            hit = mouse.Hit and mouse.Hit.Position,
            target = mouse.Target and mouse.Target:GetFullName() or "nada",
            cam = cam.CFrame.Position,
            look = cam.CFrame.LookVector,
            root = root and root.Position,
            head = head and head.Position,
            tip = Move.magicOrigin(),
            item = tostring(Equip.heldName) .. " (" .. tostring(Equip.heldCategory) .. ")",
        })
    end))

    -- a magia que aparece no mapa (parte nova perto de voce)
    table.insert(conns, Workspace.DescendantAdded:Connect(function(obj)
        if not obj:IsA("BasePart") or #R.objects >= 60 then
            return
        end
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if not root or (obj.Position - root.Position).Magnitude > 60 then
            return
        end
        if obj:IsDescendantOf(player.Character) or (routeFolder and obj:IsDescendantOf(routeFolder)) then
            return
        end
        local entry = {t = os.clock() - R.t0, path = obj:GetFullName(), class = obj.ClassName,
            p0 = obj.Position, size = obj.Size}
        table.insert(R.objects, entry)
        task.delay(0.2, function()
            if obj.Parent then
                entry.p1 = obj.Position
                local okV, vel = pcall(function() return obj.AssemblyLinearVelocity end)
                entry.vel = okV and vel or nil
            end
        end)
    end))

    task.wait(seconds)
    for _, c in ipairs(conns) do
        c:Disconnect()
    end
    task.wait(0.3)
    Move.recording = false

    -- monta o relatorio
    local out = {}
    local function add(text)
        table.insert(out, text)
    end
    add(string.format("===== MAGIA GRAVADA (%ds): %d cliques, %d objetos novos, %d remotes recebidos =====",
        seconds, #R.clicks, #R.objects, #R.events))
    for i, c in ipairs(R.clicks) do
        add(string.format("-- Clique %d em %.2fs | item: %s", i, c.t, c.item))
        add("   mouse em: " .. Move.v3(c.hit) .. "  alvo: " .. c.target)
        add("   personagem: " .. Move.v3(c.root) .. "  cabeca: " .. Move.v3(c.head) .. "  ponta do cetro: " .. Move.v3(c.tip))
        add("   camera: " .. Move.v3(c.cam) .. "  olhando: " .. Move.v3(c.look))
        if c.hit and c.tip then
            add("   direcao ponta->mouse: " .. Move.v3((c.hit - c.tip).Unit))
        end
    end
    for i, o in ipairs(R.objects) do
        local dir = (o.p1 and (o.p1 - o.p0).Magnitude > 0.05) and Move.v3((o.p1 - o.p0).Unit) or "parado"
        add(string.format("-- Objeto %d em %.2fs: %s [%s] tamanho %s", i, o.t, o.path, o.class, Move.v3(o.size)))
        add("   nasceu em " .. Move.v3(o.p0) .. "  direcao " .. dir .. "  velocidade " .. Move.v3(o.vel))
    end
    for _, e in ipairs(R.events) do
        add(string.format("   %.2fs servidor -> %s", e.t, e.text))
    end
    add("===== FIM DA GRAVACAO =====")

    for _, line in ipairs(out) do
        log(line)
    end
    local text = table.concat(out, "\n")
    if clip then
        pcall(clip, text)
    end
    if writefile then
        pcall(writefile, "hub_magia.txt", text)
    end
    return #R.clicks
end

-- ===== CETRO PELO SISTEMA DO PROPRIO JOGO: segurar o clique no mob =====
-- Na gravacao o jogo lanca uma bola de fogo a cada ~0.8s enquanto o botao fica
-- apertado, sempre na direcao do mouse. O script faz o mesmo: deixa o cursor do
-- Roblox em cima do mob (acompanhando ele) e segura o botao. Quando o mob sai da
-- tela, do alcance ou o ataque para, solta o botao e devolve o cursor.
Move.hold = {down = false, touched = 0, back = nil}

function Move.holdRelease()
    local H = Move.hold
    if not H.down then
        return
    end
    H.down = false
    pcall(function()
        local m = UIS:GetMouseLocation()
        VIM:SendMouseButtonEvent(m.X, m.Y, 0, false, game, 0)
        if H.back then
            VIM:SendMouseMoveEvent(H.back.X, H.back.Y, game)
        end
    end)
    H.back = nil
end

-- chamado a cada ciclo do auto mob com o cetro; retorna se esta lancando
function Move.holdFire(target, prefer)
    local H = Move.hold
    if not VIM then
        return false, "sem VirtualInputManager"
    end
    if UIS:GetFocusedTextBox() then
        Move.holdRelease()
        return false, "voce esta digitando"
    end
    -- voce mexendo no mouse (botao direito = girando a camera): solta
    local rmb = false
    pcall(function() rmb = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end)
    if rmb then
        Move.holdRelease()
        return false, "voce esta girando a camera"
    end
    local point = Move.mobScreenPoint(target, prefer)
    if not point then
        Move.holdRelease()
        return false, "mob fora da tela"
    end
    local x, y = point.X, point.Y
    H.touched = os.clock()
    local ok = pcall(function()
        if not H.down then
            H.back = UIS:GetMouseLocation()
            VIM:SendMouseMoveEvent(x, y, game)
            task.wait()
            VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
            H.down = true
        else
            -- acompanha o mob com o botao apertado
            VIM:SendMouseMoveEvent(x, y, game)
        end
    end)
    return ok, ok and "magia (segurando no mob)" or "erro ao segurar"
end

-- solta sozinho se o auto mob parar de chamar (sem alvo, desligado, morreu...)
function Move.holdWatch()
    if Move.hold.down and (os.clock() - Move.hold.touched > 0.25 or not (farmEnabled or CFG.Boss.on) or unloaded) then
        Move.holdRelease()
    end
end

-- ===== AIM FOV DO CETRO + CAMERA DO AUTO MOB =====
-- Circulo em volta do mouse: branco sem mob dentro, verde com mob dentro.
-- Segurando o clique com o cetro, o cursor gruda no mob mais perto dentro do circulo.
-- Auto Mob: a camera fica atras do personagem olhando para o alvo.
Move.aim = {
    on = false, radius = 120, lockMode = true,
    camFollow = true, camDist = 14, camHeight = 4,
    target = nil, autoTarget = nil, autoAt = 0,
    mobs = {}, circle = nil, stroke = nil,
}

-- busca leve dos mobs para o aim (funciona com o Auto Mob desligado)
function Move.aimScan()
    local A = Move.aim
    local found, stack, checked = {}, {Workspace}, 0
    while #stack > 0 do
        if unloaded or not A.on then return end
        local parent = table.remove(stack)
        local ok, children = pcall(function() return parent:GetChildren() end)
        if ok then
            for _, child in ipairs(children) do
                if mobNameOf(child) and (child:IsA("Model") or child:IsA("BasePart")) then
                    found[child] = true
                elseif not child:IsA("BasePart") or #child:GetChildren() > 0 then
                    if not Players:GetPlayerFromCharacter(child) then
                        table.insert(stack, child)
                    end
                end
                checked += 1
                if checked % 400 == 0 then task.wait() end
            end
        end
    end
    A.mobs = found
end

function Move.aimHoldingScepter()
    local n = Equip.heldName
    return type(n) == "string" and CFG.isScepterName(n)
end

-- mob mais perto do personagem com o ponto dentro do circulo
function Move.aimPick(center)
    local A = Move.aim
    local cam = Workspace.CurrentCamera
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not root or not cam then return nil end
    local best, bestD, bestPoint
    local function check(obj)
        if not obj.Parent or isIgnored(obj) or not isAlive(obj) then return end
        local pos = getMobPos(obj)
        if not pos then return end
        local sp, on = cam:WorldToViewportPoint(pos)
        if not on or sp.Z <= 0 then return end
        local point = Vector2.new(sp.X, sp.Y)
        if (point - center).Magnitude > A.radius then return end
        local d = (pos - root.Position).Magnitude
        if not bestD or d < bestD then
            best, bestD, bestPoint = obj, d, point
        end
    end
    local n = 0
    for obj in pairs(A.mobs) do
        n += 1
        if n > 60 then break end
        pcall(check, obj)
    end
    for obj in pairs(mobs) do
        if not A.mobs[obj] then
            n += 1
            if n > 90 then break end
            pcall(check, obj)
        end
    end
    return best, bestPoint
end

-- mira do proprio jogo: a ScreenGui "Crosshair" no PlayerGui (segue o mouse)
function Move.findCrosshair()
    local A = Move.aim
    if A.cross and A.cross.Parent then
        return A.cross
    end
    if os.clock() - (A.crossAt or 0) < 1 then
        return nil
    end
    A.crossAt = os.clock()
    local pg = player:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    A.cross = pg:FindFirstChild("Crosshair") or pg:FindFirstChild("Crosshair", true)
    return A.cross
end

-- esconde a mira do jogo enquanto o FOV estiver ligado (o FOV vira a mira) e devolve depois
function Move.hideCrosshair(hide)
    local A = Move.aim
    local c = A.cross
    if hide then
        if not c then return end
        if c:IsA("ScreenGui") then
            if A.crossOld == nil then A.crossOld = c.Enabled end
            if c.Enabled then c.Enabled = false end -- o jogo pode religar: desliga de novo
        elseif c:IsA("GuiObject") then
            if A.crossOld == nil then A.crossOld = c.Visible end
            if c.Visible then c.Visible = false end
        end
    elseif A.crossOld ~= nil then
        pcall(function()
            if c:IsA("ScreenGui") then c.Enabled = A.crossOld else c.Visible = A.crossOld end
        end)
        A.crossOld = nil
    end
end

-- desenha o FOV no mesmo espaco do mouse.
-- 1) Drawing (desenha direto em pixels da tela, igual ao mouse)
-- 2) sem Drawing: ScreenGui corrigindo a escala entre a interface e a tela
function Move.drawFov(center, color)
    local A = Move.aim
    if A.drawTried == nil then
        A.drawTried = true
        pcall(function()
            if Drawing and Drawing.new then
                local c = Drawing.new("Circle")
                c.Thickness = 1.5
                c.NumSides = 64
                c.Filled = false
                c.Transparency = 1
                c.Visible = false
                local d = Drawing.new("Circle")
                d.Thickness = 1
                d.NumSides = 12
                d.Filled = true
                d.Radius = 2
                d.Transparency = 1
                d.Visible = false
                A.drawCircle, A.drawDot = c, d
            end
        end)
    end
    if not center then
        if A.drawCircle then
            pcall(function() A.drawCircle.Visible = false; A.drawDot.Visible = false end)
        end
        return
    end
    if A.drawCircle then
        A.circle.Visible = false
        pcall(function()
            A.drawCircle.Position = center
            A.drawCircle.Radius = A.radius
            A.drawCircle.Color = color
            A.drawCircle.Visible = true
            A.drawDot.Position = center
            A.drawDot.Color = color
            A.drawDot.Visible = true
        end)
        return
    end
    -- interface: converte pixels do mouse para pixels da interface
    local vp = Workspace.CurrentCamera.ViewportSize
    local abs = A.gui and A.gui.AbsoluteSize or vp
    local kx = (vp.X > 0) and abs.X / vp.X or 1
    local ky = (vp.Y > 0) and abs.Y / vp.Y or 1
    local circle = A.circle
    circle.Visible = true
    circle.Size = UDim2.fromOffset(A.radius * 2 * kx, A.radius * 2 * ky)
    circle.Position = UDim2.fromOffset(center.X * kx, center.Y * ky)
    A.stroke.Color = color
    if A.dot then A.dot.BackgroundColor3 = color end
end

-- centro da mira = posicao do mouse do Roblox (a bolinha do jogo segue ele)
function Move.aimCenter()
    Move.findCrosshair()
    return UIS:GetMouseLocation()
end

function Move.aimRelease()
    local A = Move.aim
    if A.locking then
        A.locking = false
        local back = A.lockFrom
        A.lockFrom = nil
        if back and VIM then
            task.defer(function()
                pcall(function() VIM:SendMouseMoveEvent(back.X, back.Y, game) end)
            end)
        end
    end
end

function Move.aimStep()
    local A = Move.aim
    local circle = A.circle
    if not circle then return end
    if not A.on then
        circle.Visible = false
        Move.drawFov(nil)
        A.target = nil
        Move.aimRelease()
        Move.hideCrosshair(false)
        return
    end
    -- travado num mob: o circulo fica parado onde voce estava mirando
    local center = A.locking and A.lockFrom or Move.aimCenter()
    Move.hideCrosshair(true)

    local target, point = Move.aimPick(center)
    A.target = target
    local color = target and Color3.fromRGB(60, 220, 90) or Color3.fromRGB(255, 255, 255)
    Move.drawFov(center, color)

    -- segurando o clique com o cetro: o FOV continua livre com o mouse.
    -- So no instante do disparo (o jogo lanca a cada ~0.8s) o cursor vai no mob
    -- por um piscar e volta para onde voce estava; o disparo e detectado pela
    -- bola de fogo nascendo em Workspace.AboveShots.
    local pressed = false
    pcall(function() pressed = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end)
    if not pressed then
        A.lastShot = 0 -- proximo clique: o primeiro tiro ja vai no mob
    end
    if not target or not pressed or Move.hold.down or not Move.aimHoldingScepter()
        or UIS:GetFocusedTextBox() then
        Move.aimRelease()
        return
    end
    if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then
        -- primeira pessoa / shift lock: o mouse fica no meio, entao vira a camera
        local cam = Workspace.CurrentCamera
        local pos = getMobPos(target)
        if pos then
            cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
        end
        return
    end
    if not VIM then return end
    local cd = math.max(tonumber(Equip.cooldown) or 0.8, 0.3)
    local now = os.clock()
    if A.lockMode then
        -- travada: o cursor fica grudado no mob enquanto voce segura
        if not A.locking then
            A.locking = true
            A.lockFrom = center
        end
        A.flickAt = now
    elseif now - (A.lastShot or 0) < cd - 0.12 then
        Move.aimRelease() -- entre um tiro e outro: mouse livre
        return
    end
    if not A.locking then
        A.locking = true
        A.lockFrom = center
        A.flickAt = now
    elseif not A.lockMode and now - (A.flickAt or now) > 0.35 then
        -- o tiro nao saiu: solta e tenta no proximo ciclo
        Move.aimRelease()
        A.lastShot = now
        return
    end
    if now - (A.movedAt or 0) >= 1 / 60 then
        A.movedAt = now
        local x, y = point.X, point.Y
        task.defer(function()
            if A.locking and not unloaded then
                pcall(function() VIM:SendMouseMoveEvent(x, y, game) end)
            end
        end)
    end
end

-- tiro saiu (bola de fogo nova perto de voce): devolve o mouse na hora
function Move.aimShotSeen(part)
    local A = Move.aim
    if not A.on or A.lockMode then return end
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pos
    pcall(function()
        pos = part:IsA("BasePart") and part.Position or part:GetPivot().Position
    end)
    if pos and (pos - root.Position).Magnitude <= 12 then
        A.lastShot = os.clock()
        Move.aimRelease()
    end
end

-- Auto Mob: camera atras do personagem, olhando para o alvo
function Move.camStep()
    local A = Move.aim
    if not A.camFollow or not (farmEnabled or CFG.Boss.on) or unloaded then return end
    local t = A.autoTarget
    if not t or os.clock() - A.autoAt > 0.6 or not t.Parent then return end
    local rmb = false
    pcall(function() rmb = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end)
    if rmb then return end -- voce girando a camera tem prioridade
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    local pos = getMobPos(t)
    if not root or not pos then return end
    local flat = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z)
    if flat.Magnitude < 0.5 then return end
    local dir = flat.Unit
    local right = dir:Cross(Vector3.yAxis)
    local camPos = root.Position - dir * A.camDist + Vector3.new(0, A.camHeight, 0) + right * 1.5
    local cam = Workspace.CurrentCamera
    local goal = CFrame.lookAt(camPos, pos + Vector3.new(0, 1, 0))
    cam.CFrame = cam.CFrame:Lerp(goal, 0.35)
end

-- ataque do combate:
--   cetro: magia pelo RequestShoot na direcao do mob (testa varios formatos sozinho)
--   espada: clique no mob (o jogo bate na direcao do mouse)
function Move.combatAttack(target, inRange, isMagic)
    if not inRange then
        return false, "chegando no alcance"
    end
    if isMagic then
        return Move.castMagic(target)
    end
    local ok, why = Move.clickMob(target)
    if ok then
        return true, "golpe (clique no mob)"
    end
    return false, "esperando: " .. why
end

-- distancias do combate (distancia segura, alcance)
function Move.combatRanges(magic)
    local range = magic and CFG.MAGIC_RANGE or CFG.ATTACK_RANGE
    local keep = magic and CFG.MAGIC_KEEP or CFG.KEEP_DISTANCE
    return math.min(keep, range - 1), range
end

-- roda todo frame
function Move.heartbeat()
    local _, humanoid, root = Move.parts()
    if not humanoid or not root then
        return
    end

    -- SPEED
    if Move.speedOn then
        if not Move.origSpeed then
            Move.origSpeed = humanoid.WalkSpeed
        end
        if humanoid.WalkSpeed ~= Move.speed then
            humanoid.WalkSpeed = Move.speed
        end
    end

end

----------------------------------------------------------------
-- FPS BOOST: deixa o grafico leve (pc batata) + contador de FPS
-- Tudo e so no seu cliente e volta ao normal quando desliga a opcao.
----------------------------------------------------------------
local Boost = {on = {}, saved = setmetatable({}, {__mode = "k"}), fps = 0}

Boost.EFFECT_CLASSES = {"BloomEffect", "BlurEffect", "ColorCorrectionEffect", "SunRaysEffect",
    "DepthOfFieldEffect", "Atmosphere", "Clouds"}
Boost.PARTICLE_CLASSES = {"ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles", "Explosion"}

-- guarda o valor original uma vez (para restaurar depois)
function Boost.save(obj, prop)
    local s = Boost.saved[obj]
    if not s then
        s = {}
        Boost.saved[obj] = s
    end
    if s[prop] == nil then
        local ok, v = pcall(function() return obj[prop] end)
        if ok then
            s[prop] = v
        end
    end
end

function Boost.set(obj, prop, value)
    Boost.save(obj, prop)
    pcall(function() obj[prop] = value end)
end

-- devolve os valores originais das propriedades de um grupo (so dos objetos do filtro)
function Boost.restore(props, filter)
    for obj, s in pairs(Boost.saved) do
        if obj.Parent and (not filter or filter(obj)) then
            for _, prop in ipairs(props) do
                if s[prop] ~= nil then
                    pcall(function() obj[prop] = s[prop] end)
                    s[prop] = nil
                end
            end
        end
    end
end

local function isClass(obj, list)
    for _, c in ipairs(list) do
        if obj:IsA(c) then
            return true
        end
    end
    return false
end

-- o que cada opcao faz com um objeto
Boost.APPLY = {
    texturas = function(d)
        if d:IsA("Decal") or d:IsA("Texture") then
            Boost.set(d, "Transparency", 1)
        end
    end,
    materiais = function(d)
        if d:IsA("BasePart") and not d:IsA("Terrain") then
            Boost.set(d, "Material", Enum.Material.SmoothPlastic)
            Boost.set(d, "Reflectance", 0)
        end
    end,
    sombras = function(d)
        if d:IsA("BasePart") then
            Boost.set(d, "CastShadow", false)
        end
    end,
    particulas = function(d)
        if isClass(d, Boost.PARTICLE_CLASSES) then
            if d:IsA("Explosion") then
                Boost.set(d, "Visible", false)
            else
                Boost.set(d, "Enabled", false)
            end
        end
    end,
    luzes = function(d)
        if d:IsA("Light") then
            Boost.set(d, "Enabled", false)
        end
    end,
}
Boost.PROPS = {
    texturas = {"Transparency"},
    materiais = {"Material", "Reflectance"},
    sombras = {"CastShadow"},
    particulas = {"Enabled", "Visible"},
    luzes = {"Enabled"},
}

-- que objetos cada opcao restaura
Boost.FILTER = {
    texturas = function(o) return o:IsA("Decal") or o:IsA("Texture") end,
    materiais = function(o) return o:IsA("BasePart") end,
    sombras = function(o) return o:IsA("BasePart") end,
    particulas = function(o) return isClass(o, Boost.PARTICLE_CLASSES) end,
    luzes = function(o) return o:IsA("Light") end,
}

-- passa por todo o mapa aos poucos (sem travar)
function Boost.applyAll(key)
    local fn = Boost.APPLY[key]
    task.spawn(function()
        local all = Workspace:GetDescendants()
        for i, d in ipairs(all) do
            if not Boost.on[key] or unloaded then
                return
            end
            if not d:IsDescendantOf(gui) then
                pcall(fn, d)
            end
            if i % 3000 == 0 then
                task.wait()
            end
        end
    end)
end

-- opcoes que mexem no mapa inteiro
function Boost.toggleWorld(key, v)
    Boost.on[key] = v
    if v then
        Boost.applyAll(key)
    else
        Boost.restore(Boost.PROPS[key], Boost.FILTER[key])
    end
end

-- opcoes de iluminacao / terreno / qualidade
function Boost.lighting(v)
    local L = game:GetService("Lighting")
    if v then
        Boost.set(L, "GlobalShadows", false)
        Boost.set(L, "FogEnd", 1e9)
        Boost.set(L, "FogStart", 1e9)
        Boost.set(L, "EnvironmentDiffuseScale", 0)
        Boost.set(L, "EnvironmentSpecularScale", 0)
        for _, e in ipairs(L:GetDescendants()) do
            if isClass(e, Boost.EFFECT_CLASSES) then
                if e:IsA("Atmosphere") then
                    Boost.set(e, "Density", 0)
                    Boost.set(e, "Haze", 0)
                    Boost.set(e, "Glare", 0)
                elseif e:IsA("Clouds") then
                    Boost.set(e, "Enabled", false)
                else
                    Boost.set(e, "Enabled", false)
                end
            end
        end
    else
        local L2 = game:GetService("Lighting")
        Boost.restore({"GlobalShadows", "FogEnd", "FogStart", "EnvironmentDiffuseScale",
            "EnvironmentSpecularScale", "Density", "Haze", "Glare", "Enabled"},
            function(o) return o == L2 or o:IsDescendantOf(L2) end)
    end
end

function Boost.terrain(v)
    local T = Workspace:FindFirstChildOfClass("Terrain")
    if not T then
        return
    end
    if v then
        Boost.set(T, "WaterWaveSize", 0)
        Boost.set(T, "WaterWaveSpeed", 0)
        Boost.set(T, "WaterReflectance", 0)
        Boost.set(T, "WaterTransparency", 1)
        Boost.set(T, "Decoration", false)
    else
        Boost.restore({"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency", "Decoration"},
            function(o) return o == T end)
    end
end

function Boost.quality(v)
    pcall(function()
        if v then
            Boost.oldQuality = Boost.oldQuality or settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        elseif Boost.oldQuality then
            settings().Rendering.QualityLevel = Boost.oldQuality
            Boost.oldQuality = nil
        end
    end)
    pcall(function()
        local ugs = UserSettings():GetService("UserGameSettings")
        if v then
            Boost.oldSaved = Boost.oldSaved or ugs.SavedQualityLevel
            ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
        elseif Boost.oldSaved then
            ugs.SavedQualityLevel = Boost.oldSaved
            Boost.oldSaved = nil
        end
    end)
end

-- tela preta: nao desenha o 3D (otimo para deixar farmando AFK)
function Boost.render3d(off)
    pcall(function()
        game:GetService("RunService"):Set3dRenderingEnabled(not off)
    end)
end

function Boost.setCap(n)
    if setfpscap then
        pcall(setfpscap, n)
        return true
    end
    return false
end

-- objetos novos (o jogo carrega o mapa aos poucos) recebem as opcoes ligadas
function Boost.onAdded(d)
    for key, on in pairs(Boost.on) do
        if on and Boost.APPLY[key] then
            pcall(Boost.APPLY[key], d)
        end
    end
end

-- contador de FPS (canto superior direito)
function Boost.makeCounter()
    if Boost.counter then
        return
    end
    local label = Instance.new("TextLabel")
    label.Name = "FPSCounter"
    label.AnchorPoint = Vector2.new(1, 0)
    label.Position = UDim2.new(1, -10, 0, 10)
    label.Size = UDim2.fromOffset(86, 24)
    label.BackgroundColor3 = COLORS.bg
    label.BackgroundTransparency = 0.25
    label.Text = "FPS: --"
    label.TextColor3 = COLORS.on
    label.Font = Enum.Font.GothamBold
    label.TextSize = 13
    label.Visible = false
    corner(label, 8)
    stroke(label, COLORS.stroke, 1, 0.3)
    label.Parent = gui
    Boost.counter = label

    local frames, last = 0, os.clock()
    connect(game:GetService("RunService").RenderStepped, function()
        frames += 1
        local now = os.clock()
        if now - last >= 0.5 then
            Boost.fps = math.floor(frames / (now - last) + 0.5)
            frames, last = 0, now
            local c = Boost.fps >= 50 and COLORS.on or Boost.fps >= 30
                and Color3.fromRGB(240, 190, 70) or COLORS.danger
            label.Text = "FPS: " .. Boost.fps
            label.TextColor3 = c
            if Boost.statusLabel then
                Boost.statusLabel.Text = string.format("FPS agora: %d", Boost.fps)
            end
        end
    end)
end

----------------------------------------------------------------
-- UNLOAD
----------------------------------------------------------------
local function unload()
    if unloaded then
        return
    end
    unloaded = true
    running = false
    farmEnabled = false
    hitboxesEnabled = false
    namesEnabled = false
    Tree.enabled = false
    pcall(Move.stopAll)
    pcall(Move.holdRelease)
    pcall(function() game:GetService("RunService"):UnbindFromRenderStep("RXHubAim") end)
    pcall(Move.aimRelease)
    pcall(Move.hideCrosshair, false)
    pcall(function() if Move.aim.gui then Move.aim.gui:Destroy() end end)
    pcall(function() Move.aim.drawCircle:Remove() end)
    pcall(function() Move.aim.drawDot:Remove() end)
    pcall(function()
        for key in pairs(Boost.APPLY) do
            Boost.on[key] = false
            Boost.restore(Boost.PROPS[key], Boost.FILTER[key])
        end
        Boost.lighting(false)
        Boost.terrain(false)
        Boost.quality(false)
        Boost.render3d(false)
    end)

    stopMoving()

    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(connections)

    clearAll()

    if routeFolder then
        pcall(function() routeFolder:Destroy() end)
    end

    if gui then
        pcall(function() gui:Destroy() end)
    end

    if env.WorkspaceHub_Unload == unload then
        env.WorkspaceHub_Unload = nil
    end

    log("Hub desativado")
end

----------------------------------------------------------------
-- CARREGAMENTO POR ETAPAS
----------------------------------------------------------------
stage("1/9 Servicos", function()
    Players = game:GetService("Players")
    UIS = game:GetService("UserInputService")
    Workspace = game:GetService("Workspace")
    player = Players.LocalPlayer
end)

stage("2/9 Instancia unica", function()
    if getgenv then
        local ok, g = pcall(getgenv)
        if ok and type(g) == "table" then
            env = g
        end
    end

    if env.WorkspaceHub_Unload then
        pcall(env.WorkspaceHub_Unload)
        env.WorkspaceHub_Unload = nil
    end

    env.WorkspaceHub_Unload = unload
end)

stage("3/9 Tela (ScreenGui)", function()
    gui = Instance.new("ScreenGui")
    gui.Name = "WorkspaceHubGradual"
    gui.ResetOnSpawn = false

    -- PlayerGui e o lugar mais seguro no Xeno (CoreGui pode fechar o jogo)
    local playerGui = player:WaitForChild("PlayerGui", 10)
    local old = playerGui:FindFirstChild("WorkspaceHubGradual")
    if old then
        old:Destroy()
    end

    gui.Parent = playerGui

    visuals = Instance.new("Folder")
    visuals.Name = "ESPVisuals"
    visuals.Parent = gui
end)

stage("4/9 Janela do menu", function()
    menu = Instance.new("Frame")
    menu.Size = UDim2.fromOffset(540, 400)
    -- comeca no canto esquerdo para nao ficar na frente do slime
    menu.Position = UDim2.new(0, 20, 0.5, -200)
    menu.BackgroundColor3 = COLORS.bg
    menu.BorderSizePixel = 0
    corner(menu, 12)
    stroke(menu, COLORS.stroke, 1, 0)
    menu.Parent = gui

    local header = Instance.new("TextButton")
    header.Size = UDim2.new(1, 0, 0, 46)
    header.BackgroundColor3 = COLORS.header
    header.Text = ""
    header.AutoButtonColor = false
    corner(header, 12)
    header.Parent = menu

    -- tampa os cantos arredondados de baixo do cabecalho
    local cover = Instance.new("Frame")
    cover.Size = UDim2.new(1, 0, 0, 12)
    cover.Position = UDim2.new(0, 0, 1, -12)
    cover.BackgroundColor3 = COLORS.header
    cover.BorderSizePixel = 0
    cover.Parent = header

    local accentLine = Instance.new("Frame")
    accentLine.Size = UDim2.new(1, 0, 0, 2)
    accentLine.Position = UDim2.new(0, 0, 1, 0)
    accentLine.BorderSizePixel = 0
    accentLine.BackgroundColor3 = Color3.new(1, 1, 1)
    accentLine.Parent = header
    local lineGrad = Instance.new("UIGradient")
    lineGrad.Color = ColorSequence.new(COLORS.accent, COLORS.accent2)
    lineGrad.Parent = accentLine

    local logo = Instance.new("TextLabel")
    logo.Size = UDim2.fromOffset(28, 28)
    logo.Position = UDim2.new(0, 12, 0.5, -14)
    logo.BackgroundColor3 = Color3.new(1, 1, 1)
    logo.Text = "RX"
    logo.TextColor3 = Color3.new(1, 1, 1)
    logo.Font = Enum.Font.GothamBlack
    logo.TextSize = 12
    logo.Parent = header
    corner(logo, 8)
    local logoGrad = Instance.new("UIGradient")
    logoGrad.Color = ColorSequence.new(COLORS.accent, COLORS.accent2)
    logoGrad.Rotation = 45
    logoGrad.Parent = logo

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -140, 0, 18)
    title.Position = UDim2.fromOffset(48, 7)
    title.BackgroundTransparency = 1
    title.Text = "RX HUB  ·  " .. CFG.VERSION
    title.TextColor3 = COLORS.text
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 14
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local subtitle = Instance.new("TextLabel")
    subtitle.Size = UDim2.new(1, -120, 0, 14)
    subtitle.Position = UDim2.fromOffset(48, 25)
    subtitle.BackgroundTransparency = 1
    subtitle.Text = "Above  •  M esconde  •  - minimiza  •  X fecha"
    subtitle.TextColor3 = COLORS.sub
    subtitle.Font = Enum.Font.Gotham
    subtitle.TextSize = 10
    subtitle.TextXAlignment = Enum.TextXAlignment.Left
    subtitle.Parent = header

    local function headerButton(text, xOffset, size)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(28, 28)
        b.Position = UDim2.new(1, xOffset, 0.5, -14)
        b.BackgroundColor3 = COLORS.item
        b.Text = text
        b.TextColor3 = COLORS.text
        b.Font = Enum.Font.GothamBold
        b.TextSize = size
        b.AutoButtonColor = false
        b.Parent = header
        corner(b, 8)
        return b
    end

    -- X: fecha o hub (desliga tudo). Pede um segundo clique para confirmar.
    local closeBtn = headerButton("X", -40, 13)
    local confirmUntil = 0
    connect(closeBtn.MouseEnter, function()
        tween(closeBtn, {BackgroundColor3 = COLORS.danger})
    end)
    connect(closeBtn.MouseLeave, function()
        if os.clock() > confirmUntil then tween(closeBtn, {BackgroundColor3 = COLORS.item}) end
    end)
    connect(closeBtn.MouseButton1Click, function()
        if os.clock() < confirmUntil then
            unload()
            return
        end
        confirmUntil = os.clock() + 2.5
        closeBtn.Text = "?"
        closeBtn.BackgroundColor3 = COLORS.danger
        task.delay(2.5, function()
            if closeBtn.Parent and os.clock() >= confirmUntil then
                closeBtn.Text = "X"
                closeBtn.BackgroundColor3 = COLORS.item
            end
        end)
    end)

    -- "-": minimiza para um quadradinho que da para arrastar
    local minimize = headerButton("-", -74, 18)
    hover(minimize, COLORS.item, COLORS.itemHover)

    local mini = Instance.new("TextButton")
    mini.Name = "RXMini"
    mini.Size = UDim2.fromOffset(46, 46)
    mini.AnchorPoint = Vector2.new(0.5, 0)
    mini.Position = UDim2.new(0.5, 0, 0, 6) -- em cima, no meio da tela
    mini.BackgroundColor3 = Color3.new(1, 1, 1)
    mini.Text = "RX"
    mini.TextColor3 = Color3.new(1, 1, 1)
    mini.Font = Enum.Font.GothamBlack
    mini.TextSize = 15
    mini.AutoButtonColor = false
    mini.Visible = false
    mini.ZIndex = 20
    mini.Parent = gui
    corner(mini, 12)
    stroke(mini, COLORS.stroke, 1.5, 0)
    local miniGrad = Instance.new("UIGradient")
    miniGrad.Color = ColorSequence.new(COLORS.accent, COLORS.accent2)
    miniGrad.Rotation = 45
    miniGrad.Parent = mini

    CFG.UI = CFG.UI or {}
    function CFG.UI.minimize()
        menuVisible = false
        menu.Visible = false
        mini.Visible = true
    end
    function CFG.UI.restore()
        mini.Visible = false
        menuVisible = true
        menu.Visible = true
    end
    connect(minimize.MouseButton1Click, CFG.UI.minimize)
    -- comeca minimizado, em cima no meio (clique no quadradinho para abrir)
    CFG.UI.minimize()
    print("[RX HUB] versão " .. CFG.VERSION .. " carregada")

    -- quadradinho: segurar e arrastar move; clique rapido (sem arrastar) abre o menu
    local mDrag, mStart, mPos, mMoved = false, nil, nil, false
    connect(mini.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            mDrag, mStart, mPos, mMoved = true, input.Position, mini.Position, false
        end
    end)
    connect(UIS.InputChanged, function(input)
        if mDrag and mStart and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - mStart
            if delta.Magnitude > 4 then mMoved = true end
            mini.Position = UDim2.new(mPos.X.Scale, mPos.X.Offset + delta.X, mPos.Y.Scale, mPos.Y.Offset + delta.Y)
        end
    end)
    connect(UIS.InputEnded, function(input)
        if mDrag and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            mDrag = false
            if not mMoved then CFG.UI.restore() end
        end
    end)

    local dragging, dragStart, startPos = false, nil, nil

    connect(header.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = menu.Position
        end
    end)

    connect(UIS.InputChanged, function(input)
        if dragging and dragStart and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            menu.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)

    connect(UIS.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end)

stage("5/9 Barra de abas", function()
    -- barra das abas com rolagem (muitas abas nao cabem na altura do menu)
    sidebar = Instance.new("ScrollingFrame")
    sidebar.Size = UDim2.new(0, 118, 1, -60)
    sidebar.Position = UDim2.fromOffset(8, 54)
    sidebar.BackgroundColor3 = COLORS.side
    sidebar.BorderSizePixel = 0
    sidebar.ScrollingDirection = Enum.ScrollingDirection.Y
    sidebar.ScrollBarThickness = 4
    sidebar.ScrollBarImageColor3 = COLORS.accent
    sidebar.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
    sidebar.CanvasSize = UDim2.new()
    sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sidebar.ClipsDescendants = true -- nada sai para fora da barra
    sidebar.ScrollingEnabled = true
    corner(sidebar, 10)
    stroke(sidebar, COLORS.stroke, 1, 0.5)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 3)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = sidebar

    padding(sidebar, 6, 6, 8, 8)

    sidebar.Parent = menu

    content = Instance.new("Frame")
    content.Size = UDim2.new(1, -144, 1, -62)
    content.Position = UDim2.fromOffset(134, 54)
    content.BackgroundTransparency = 1
    content.Parent = menu
end)

stage("6/9 Abas", function()
    makeTabHeader("PRINCIPAL", 1)
    makeTabHeader("ADMIN", 20)
    makePage("ESP", function(page)
        makeSection(page, "VISUAL")
        hitToggle = makeToggle(page, "Hitboxes", hitboxesEnabled, function(v)
            hitboxesEnabled = v
            clearAll()
        end)
        nameToggle = makeToggle(page, "Nomes", namesEnabled, function(v)
            namesEnabled = v
            clearAll()
        end)
        makeSection(page, "ALCANCE")
        makeInput(page, "Distância máxima (studs)", CFG.RANGE, function(text, box)
            local n = tonumber(text)
            if n and n >= 10 and n <= 3000 then
                CFG.RANGE = n
                clearAll()
            end
            box.Text = tostring(CFG.RANGE)
        end)
        makeInput(page, "Máximo de objetos", CFG.MAX_OBJECTS, function(text, box)
            local n = tonumber(text)
            if n and n >= 10 and n <= 1500 then CFG.MAX_OBJECTS = math.floor(n) end
            box.Text = tostring(CFG.MAX_OBJECTS)
        end)
        makeInput(page, "Ignorar peças maiores que (studs)", CFG.MAX_PART_SIZE, function(text, box)
            local n = tonumber(text)
            if n and n >= 5 and n <= 5000 then
                CFG.MAX_PART_SIZE = n
                clearAll()
            end
            box.Text = tostring(CFG.MAX_PART_SIZE)
        end)
        makeInfo(page, "Mostra os objetos mais perto primeiro até o máximo escolhido, dentro da distância máxima. O jogo usa StreamingEnabled: coisas muito longe podem nem estar carregadas.")
        espStatus = makeInfo(page, "ESP desligado", "status")

        -- ===== INSPECIONAR ELEMENTO =====
        local I = {sel = nil, nodes = {}, hoverAt = 0}
        CFG.Insp = I

        local function shortVec(v)
            return string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z)
        end

        -- caixas no mundo: azul = em cima do mouse, amarelo = selecionado
        local function makeBox(color)
            local b = Instance.new("SelectionBox")
            b.Color3 = color
            b.LineThickness = 0.05
            b.SurfaceTransparency = 0.85
            b.SurfaceColor3 = color
            b.Parent = visuals
            return b
        end
        I.hoverBox = makeBox(Color3.fromRGB(80, 170, 255))
        I.selBox = makeBox(Color3.fromRGB(255, 210, 60))

        local function adorneeFor(obj)
            if obj and (obj:IsA("BasePart") or obj:IsA("Model")) then return obj end
            return nil
        end

        makeSection(page, "INSPECIONAR ELEMENTO")
        I.mouseToggle = makeToggle(page, "Selecionar com o mouse (clique no objeto)", false, function(v)
            I.mouseOn = v
            if not v then I.hoverBox.Adornee = nil end
        end)
        I.info = makeInfo(page, "Nada selecionado. Ligue a seleção pelo mouse ou escolha no explorador abaixo.", "info")

        -- lista: pais (acima) / selecionado / filhos (abaixo)
        local function listBox(height)
            local frame = Instance.new("ScrollingFrame")
            frame.Size = UDim2.new(1, 0, 0, height)
            frame.BackgroundColor3 = COLORS.bg
            frame.BorderSizePixel = 0
            frame.ScrollBarThickness = 4
            frame.CanvasSize = UDim2.new()
            frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
            frame.LayoutOrder = nextOrder(page)
            corner(frame, 6)
            local l = Instance.new("UIListLayout")
            l.SortOrder = Enum.SortOrder.LayoutOrder
            l.Parent = frame
            local p = Instance.new("UIPadding")
            p.PaddingTop = UDim.new(0, 4)
            p.PaddingLeft = UDim.new(0, 4)
            p.Parent = frame
            frame.Parent = page
            return frame
        end

        local function rowButton(parent, text, color, indent, order, onClick)
            local b = Instance.new("TextButton")
            b.Size = UDim2.new(1, -8, 0, 20)
            b.BackgroundTransparency = 1
            b.AutoButtonColor = false
            b.Text = text
            b.TextColor3 = color
            b.Font = Enum.Font.Code
            b.TextSize = 12
            b.TextXAlignment = Enum.TextXAlignment.Left
            b.TextTruncate = Enum.TextTruncate.AtEnd
            b.LayoutOrder = order
            local pad = Instance.new("UIPadding")
            pad.PaddingLeft = UDim.new(0, indent)
            pad.Parent = b
            b.Parent = parent
            if onClick then connect(b.MouseButton1Click, onClick) end
            return b
        end

        I.hier = listBox(170)

        local function describe(obj)
            local lines = {}
            table.insert(lines, obj.Name .. "  [" .. obj.ClassName .. "]")
            table.insert(lines, obj:GetFullName())
            pcall(function()
                if obj:IsA("BasePart") then
                    table.insert(lines, "Posição: " .. shortVec(obj.Position) .. "  Tamanho: " .. shortVec(obj.Size))
                    table.insert(lines, string.format("Transp: %.2f  Anchored: %s  CanCollide: %s",
                        obj.Transparency, tostring(obj.Anchored), tostring(obj.CanCollide)))
                elseif obj:IsA("Model") then
                    local cf, size = obj:GetBoundingBox()
                    table.insert(lines, "Posição: " .. shortVec(cf.Position) .. "  Tamanho: " .. shortVec(size))
                elseif obj:IsA("ValueBase") then
                    table.insert(lines, "Valor: " .. tostring(obj.Value))
                end
            end)
            local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            pcall(function()
                local p = obj:IsA("Model") and obj:GetPivot().Position or obj.Position
                if root then
                    table.insert(lines, string.format("Distância: %.1f studs", (p - root.Position).Magnitude))
                end
            end)
            table.insert(lines, "Filhos: " .. #obj:GetChildren())
            local attrs = {}
            pcall(function()
                for k, v in pairs(obj:GetAttributes()) do
                    if #attrs < 8 then table.insert(attrs, k .. "=" .. tostring(v)) end
                end
            end)
            if #attrs > 0 then
                table.insert(lines, "Atributos: " .. table.concat(attrs, ", "))
            end
            return table.concat(lines, "\n")
        end

        function I.select(obj, fromTree)
            if not obj then return end
            I.sel = obj
            I.selBox.Adornee = adorneeFor(obj)
            I.info.Text = describe(obj)
            -- pais em cima, filhos embaixo
            for _, c in ipairs(I.hier:GetChildren()) do
                if c:IsA("GuiObject") then c:Destroy() end
            end
            local chain = {}
            local p = obj.Parent
            while p and p ~= game do
                table.insert(chain, 1, p)
                p = p.Parent
            end
            local order = 0
            for depth, a in ipairs(chain) do
                order += 1
                rowButton(I.hier, "▲ " .. a.Name .. "  (" .. a.ClassName .. ")", COLORS.sub, (depth - 1) * 10, order,
                    function() I.select(a) end)
            end
            order += 1
            rowButton(I.hier, "● " .. obj.Name .. "  (" .. obj.ClassName .. ")", Color3.fromRGB(255, 210, 60),
                #chain * 10, order, nil)
            local kids = obj:GetChildren()
            for i, k in ipairs(kids) do
                if i > 150 then
                    order += 1
                    rowButton(I.hier, "... +" .. (#kids - 150) .. " filhos", COLORS.sub, (#chain + 1) * 10, order, nil)
                    break
                end
                order += 1
                rowButton(I.hier, "▼ " .. k.Name .. "  (" .. k.ClassName .. ")" .. (#k:GetChildren() > 0 and "  +" or ""),
                    COLORS.text, (#chain + 1) * 10, order, function() I.select(k) end)
            end
            if not fromTree and I.reveal then I.reveal(obj) end
        end

        makeButton(page, "SUBIR PARA O PARENT", nil, function()
            if I.sel and I.sel.Parent and I.sel.Parent ~= game then I.select(I.sel.Parent) end
        end)
        makeButton(page, "COPIAR CAMINHO", COLORS.accent, function()
            if I.sel and setclipboard then pcall(setclipboard, I.sel:GetFullName()) end
        end)
        makeButton(page, "LIMPAR SELEÇÃO", nil, function()
            I.sel = nil
            I.selBox.Adornee = nil
            I.info.Text = "Nada selecionado."
            for _, c in ipairs(I.hier:GetChildren()) do
                if c:IsA("GuiObject") then c:Destroy() end
            end
        end)

        -- ===== EXPLORADOR (pastas que abrem e fecham) =====
        makeSection(page, "EXPLORADOR (PASTAS)")
        I.tree = listBox(320)
        local MAX_KIDS = 250

        local function makeNode(parentFrame, obj, depth, order)
            local node = {obj = obj, expanded = false, built = false}
            local holder = Instance.new("Frame")
            holder.Size = UDim2.new(1, -4, 0, 0)
            holder.AutomaticSize = Enum.AutomaticSize.Y
            holder.BackgroundTransparency = 1
            holder.LayoutOrder = order
            local l = Instance.new("UIListLayout")
            l.SortOrder = Enum.SortOrder.LayoutOrder
            l.Parent = holder

            local hasKids = #obj:GetChildren() > 0
            local row = rowButton(holder, "", COLORS.text, depth * 12, 0, nil)
            local kidsFrame = Instance.new("Frame")
            kidsFrame.Size = UDim2.new(1, 0, 0, 0)
            kidsFrame.AutomaticSize = Enum.AutomaticSize.Y
            kidsFrame.BackgroundTransparency = 1
            kidsFrame.Visible = false
            kidsFrame.LayoutOrder = 1
            local kl = Instance.new("UIListLayout")
            kl.SortOrder = Enum.SortOrder.LayoutOrder
            kl.Parent = kidsFrame
            kidsFrame.Parent = holder
            node.row, node.kids, node.holder = row, kidsFrame, holder

            local function paint()
                local icon = hasKids and (node.expanded and "▼ " or "▶ ") or "   "
                local isFolder = obj:IsA("Folder") or obj:IsA("Model") or obj == Workspace
                row.Text = icon .. (isFolder and "📁 " or "") .. obj.Name .. "  · " .. obj.ClassName
                row.TextColor3 = (I.sel == obj) and Color3.fromRGB(255, 210, 60) or COLORS.text
            end
            node.paint = paint

            function node.build()
                if node.built then return end
                node.built = true
                local kids = obj:GetChildren()
                table.sort(kids, function(a, b)
                    local fa = #a:GetChildren() > 0
                    local fb = #b:GetChildren() > 0
                    if fa ~= fb then return fa end -- pastas primeiro
                    return a.Name:lower() < b.Name:lower()
                end)
                for i, k in ipairs(kids) do
                    if i > MAX_KIDS then
                        rowButton(kidsFrame, "... +" .. (#kids - MAX_KIDS) .. " itens (use o mouse ou a BUSCA)",
                            COLORS.sub, (depth + 1) * 12, i)
                        break
                    end
                    I.nodes[k] = makeNode(kidsFrame, k, depth + 1, i)
                end
            end

            function node.setExpanded(v)
                node.expanded = v
                if v then node.build() end
                kidsFrame.Visible = v
                paint()
            end

            connect(row.MouseButton1Click, function()
                if hasKids then node.setExpanded(not node.expanded) end
                local prev = I.sel
                I.select(obj, true)
                if prev and I.nodes[prev] then I.nodes[prev].paint() end
                paint()
            end)
            paint()
            holder.Parent = parentFrame
            return node
        end

        -- raizes: o mapa e o que mais importa
        local roots = {Workspace, game:GetService("ReplicatedStorage"), game:GetService("Lighting"),
            player:FindFirstChildOfClass("PlayerGui"), player:FindFirstChild("Backpack")}
        local ord = 0
        for _, r in ipairs(roots) do
            if r then
                ord += 1
                I.nodes[r] = makeNode(I.tree, r, 0, ord)
            end
        end

        -- abre as pastas ate o objeto (quando seleciona pelo mouse)
        function I.reveal(obj)
            local chain = {}
            local p = obj
            while p and p ~= game do
                table.insert(chain, 1, p)
                p = p.Parent
            end
            for idx, a in ipairs(chain) do
                local n = I.nodes[a]
                if not n then return end
                if idx < #chain then n.setExpanded(true) end
                n.paint()
                if idx == #chain then
                    task.defer(function()
                        pcall(function()
                            local y = n.row.AbsolutePosition.Y - I.tree.AbsolutePosition.Y + I.tree.CanvasPosition.Y
                            I.tree.CanvasPosition = Vector2.new(0, math.max(0, y - 60))
                        end)
                    end)
                end
            end
        end

        -- mouse: passa por cima = azul; clique = seleciona
        local function underMouse()
            local cam = Workspace.CurrentCamera
            local m = UIS:GetMouseLocation()
            local ray = cam:ViewportPointToRay(m.X, m.Y)
            local rp = RaycastParams.new()
            rp.FilterType = Enum.RaycastFilterType.Exclude
            rp.FilterDescendantsInstances = {player.Character, routeFolder}
            local hit = Workspace:Raycast(ray.Origin, ray.Direction * 3000, rp)
            return hit and hit.Instance
        end
        connect(game:GetService("RunService").RenderStepped, function()
            if not I.mouseOn or unloaded then return end
            if os.clock() - I.hoverAt < 0.05 then return end
            I.hoverAt = os.clock()
            local obj = underMouse()
            I.hoverBox.Adornee = (obj and obj:IsA("BasePart")) and obj or nil
        end)
        connect(UIS.InputBegan, function(input, processed)
            if processed or not I.mouseOn or unloaded then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                local obj = underMouse()
                if obj then I.select(obj) end
            end
        end)
        makeInfo(page, "Mouse: ligue a seleção e clique em qualquer coisa no mapa (azul = embaixo do mouse, amarelo = selecionado). Na lista de cima: ▲ são as pastas acima (parent), ▼ os filhos (clique para ir até eles). No explorador, ▶ abre e ▼ fecha a pasta; clicar no nome também seleciona.")
    end)

    makePage("AUTO MOB", function(page)
        makeSection(page, "AUTO MOB")
        farmToggle = makeToggle(page, "Ativar Auto Mob", farmEnabled, function(v)
            if v and Tree.enabled and Tree.toggle then
                Tree.toggle.set(false) -- um de cada vez
            end
            farmEnabled = v
            if v then
                Tree.lastPortalSearch = 0
                Tree.findPortals()
            end
            if v and CFG.Boss.on and CFG.Boss.toggle then
                CFG.Boss.toggle.set(false) -- um de cada vez
            end
            if not v then
                Move.dodge.active = false
                pcall(function()
                    player.Character:FindFirstChildOfClass("Humanoid").AutoRotate = true
                end)
                stopMoving()
                setFarmStatus("Auto Mob desligado")
            end
        end)
        local weaponButton
        local weaponLabels = {
            auto = "Arma: AUTOMÁTICA (clique para trocar)",
            sword = "Modo: ESPADA (clique para trocar)",
            scepter = "Modo: CETRO (clique para trocar)",
        }
        local weaponNext = {sword = "scepter", scepter = "sword", auto = "sword"}
        weaponButton = makeButton(page, weaponLabels[weaponMode], nil, function()
            weaponMode = weaponNext[weaponMode]
            weaponButton.Text = weaponLabels[weaponMode]
            Equip.ownedCache = {}
            targetStart = 0
        end)
        makeToggle(page, "Mostrar rota", showRoute, function(v)
            showRoute = v
            if v then
                drawRoute(waypoints)
            else
                clearRoute()
            end
        end)

        makeSection(page, "MOBS")
        local function mobGroup(title, match)
            local body, setBadge = makeDropdown(page, title, false)
            local names = {}
            for _, name in ipairs(CFG.MOB_NAMES) do
                if match(name) then
                    table.insert(names, name)
                end
            end
            local function refresh()
                local on = 0
                for _, name in ipairs(names) do
                    if selectedMobs[name] then
                        on += 1
                    end
                end
                setBadge(on .. "/" .. #names .. " ligados")
            end
            for _, name in ipairs(names) do
                makeToggle(body, name, selectedMobs[name], function(v)
                    selectedMobs[name] = v
                    if currentTarget and mobNameOf(currentTarget) == name and not v then
                        currentTarget = nil
                        waypoints = nil
                    end
                    refresh()
                end)
            end
            refresh()
        end
        mobGroup("Slimes", function(n) return n:lower():find("slime", 1, true) ~= nil end)
        mobGroup("Esqueletos  •  ruínas", function(n) return n:lower():find("skeleton", 1, true) ~= nil end)

        makeSection(page, "DISTÂNCIAS")

        makeInput(page, "Raio de busca (0 = tudo)", CFG.SEARCH_RANGE, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n <= 100000 then
                CFG.SEARCH_RANGE = n
                currentTarget = nil
                waypoints = nil
            end
            box.Text = tostring(CFG.SEARCH_RANGE)
        end)

        makeSection(page, "CÂMERA")
        Move.aim.camToggle = makeToggle(page, "Câmera atrás do personagem seguindo a mira", Move.aim.camFollow, function(v)
            Move.aim.camFollow = v
        end)
        makeInput(page, "Distância da câmera (studs)", Move.aim.camDist, function(text, box)
            local n = tonumber(text)
            if n and n >= 4 and n <= 60 then Move.aim.camDist = n end
            box.Text = tostring(Move.aim.camDist)
        end)

        makeSection(page, "GOLPE")
        makeInput(page, "Espada bate a partir de (studs)", CFG.SWORD_HIT_DIST, function(text, box)
            local n = tonumber(text)
            if n and n >= 1 and n <= 60 then CFG.SWORD_HIT_DIST = n end
            box.Text = tostring(CFG.SWORD_HIT_DIST)
        end)
        makeInfo(page, "Clica no mob como você faria (a espada bate e o cetro lança a magia na direção dele). Cetro com o mob fora da tela: tiro pelo RequestShoot.")

        makeSection(page, "GRAVAR MAGIA")
        local recSeconds = 10
        makeInput(page, "Gravar por (segundos)", recSeconds, function(text, box)
            local n = tonumber(text)
            if n and n >= 2 and n <= 120 then recSeconds = math.floor(n) end
            box.Text = tostring(recSeconds)
        end)
        local recStatus
        makeButton(page, "Gravar a magia (lance na mão)", COLORS.accent, function()
            if Move.recording then
                return
            end
            task.spawn(function()
                local wasOn = farmEnabled
                if wasOn and farmToggle then
                    farmToggle.set(false) -- para o auto mob nao lancar junto
                end
                local endT = os.clock() + recSeconds
                task.spawn(function()
                    while Move.recording or os.clock() < endT do
                        if recStatus then
                            recStatus.Text = string.format("GRAVANDO... %.0fs | cliques: %d",
                                math.max(endT - os.clock(), 0), Move.rec and #Move.rec.clicks or 0)
                        end
                        task.wait(0.25)
                        if os.clock() > endT + 1 then break end
                    end
                end)
                local ok, res = pcall(Move.recordMagic, recSeconds)
                Move.recording = false
                if recStatus then
                    recStatus.Text = ok and (tostring(res) .. " cliques gravados. Log copiado (Ctrl+V) e salvo em hub_magia.txt")
                        or ("Erro: " .. tostring(res))
                end
            end)
        end)
        recStatus = makeInfo(page, "Clique em gravar e lance a magia nos mobs na mão. O auto mob para durante a gravação.", "status")

        makeSection(page, "DESVIO (NÃO TOMAR HIT)")
        makeToggle(page, "Recuar quando o slime vier", CFG.DODGE, function(v)
            CFG.DODGE = v
        end)
        makeToggle(page, "Sempre golpear o alvo", CFG.ALWAYS_SWING, function(v)
            CFG.ALWAYS_SWING = v
        end)
        makeToggle(page, "Tomou hit: aumentar distância", CFG.DODGE_LEARN, function(v)
            CFG.DODGE_LEARN = v
        end)
        makeInput(page, "Sensibilidade (studs/s)", CFG.DODGE_SPEED, function(text, box)
            local n = tonumber(text)
            if n and n >= 0.5 and n <= 30 then CFG.DODGE_SPEED = n end
            box.Text = tostring(CFG.DODGE_SPEED)
        end)
        local modeLabels = {
            pulo = "Recuo: PULO PARA TRÁS (clique para trocar)",
            correr = "Recuo: CORRER PARA TRÁS (clique para trocar)",
            teleporte = "Recuo: PASSO INSTANTÂNEO (clique para trocar)",
        }
        local modeNext = {pulo = "correr", correr = "teleporte", teleporte = "pulo"}
        local modeButton
        modeButton = makeButton(page, modeLabels[CFG.DODGE_MODE], nil, function()
            CFG.DODGE_MODE = modeNext[CFG.DODGE_MODE]
            modeButton.Text = modeLabels[CFG.DODGE_MODE]
        end)
        makeInput(page, "Velocidade do recuo", CFG.DODGE_RUN, function(text, box)
            local n = tonumber(text)
            if n and n >= 10 and n <= 200 then CFG.DODGE_RUN = n end
            box.Text = tostring(CFG.DODGE_RUN)
        end)
        makeInput(page, "Força do pulo para trás", CFG.DASH_SPEED, function(text, box)
            local n = tonumber(text)
            if n and n >= 10 and n <= 300 then CFG.DASH_SPEED = n end
            box.Text = tostring(CFG.DASH_SPEED)
        end)
        makeInput(page, "Altura do pulo", CFG.DASH_UP, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n <= 150 then CFG.DASH_UP = n end
            box.Text = tostring(CFG.DASH_UP)
        end)
        makeInput(page, "Passo do teleporte", CFG.DASH_TP, function(text, box)
            local n = tonumber(text)
            if n and n >= 1 and n <= 40 then CFG.DASH_TP = n end
            box.Text = tostring(CFG.DASH_TP)
        end)
        makeInput(page, "Previsão (s)", CFG.DODGE_LOOKAHEAD, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n <= 2 then CFG.DODGE_LOOKAHEAD = n end
            box.Text = tostring(CFG.DODGE_LOOKAHEAD)
        end)
        makeInput(page, "Folga extra ao recuar", CFG.DODGE_MARGIN, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n <= 20 then CFG.DODGE_MARGIN = n end
            box.Text = tostring(CFG.DODGE_MARGIN)
        end)
        makeInput(page, "Tempo de recuo (s)", CFG.DODGE_TIME, function(text, box)
            local n = tonumber(text)
            if n and n >= 0.1 and n <= 3 then CFG.DODGE_TIME = n end
            box.Text = tostring(CFG.DODGE_TIME)
        end)
        makeInfo(page, "Calcula a posição dos slimes todo frame e recua antes de chegarem. Mais previsão = recua mais cedo.")

        Move.keepBox = makeInput(page, "Distância segura", CFG.KEEP_DISTANCE, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n < CFG.ATTACK_RANGE then
                CFG.KEEP_DISTANCE = n
            end
            box.Text = tostring(CFG.KEEP_DISTANCE)
        end)

        makeInput(page, "Alcance da espada", CFG.ATTACK_RANGE, function(text, box)
            local n = tonumber(text)
            if n and n > CFG.KEEP_DISTANCE and n <= 50 then
                CFG.ATTACK_RANGE = n
            end
            box.Text = tostring(CFG.ATTACK_RANGE)
        end)

        makeInfo(page, "Fica entre a distância segura e o alcance da espada. A segura precisa ser menor que o alcance.")

        makeInput(page, "Distância segura (cetro)", CFG.MAGIC_KEEP, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n < CFG.MAGIC_RANGE then CFG.MAGIC_KEEP = n end
            box.Text = tostring(CFG.MAGIC_KEEP)
        end)

        makeInput(page, "Alcance da magia (cetro)", CFG.MAGIC_RANGE, function(text, box)
            local n = tonumber(text)
            if n and n > CFG.MAGIC_KEEP and n <= 300 then CFG.MAGIC_RANGE = n end
            box.Text = tostring(CFG.MAGIC_RANGE)
        end)

        makeSection(page, "STATUS")
        farmStatus = makeInfo(page, "Auto Mob desligado", "status")

        makeButton(page, "Diagnóstico de slimes (copia log)", COLORS.accent, function()
            task.spawn(function()
                local ok, err = pcall(diagnoseSlimes)
                if not ok then
                    log("ERRO no diagnostico: " .. tostring(err))
                end
            end)
        end)
    end)

    makePage("AUTO BOSS", function(page)
        local Bo = CFG.Boss
        makeSection(page, "AUTO BOSS")
        Bo.toggle = makeToggle(page, "Ativar Auto Boss", false, function(v)
            if v then
                if farmEnabled and farmToggle then farmToggle.set(false) end
                if Tree.enabled and Tree.toggle then Tree.toggle.set(false) end
            end
            Bo.on = v
            if not v and Bo.status then
                Bo.status.Text = "Auto Boss desligado"
            end
        end)
        Bo.status = makeInfo(page, "Auto Boss desligado", "status")

        local labels = {scepter = "Arma: CETRO (clique para trocar)", sword = "Arma: ESPADA (clique para trocar)"}

        -- configuracoes de UM boss (cada um tem as suas)
        local function bossBox(key)
            local C = Bo.cfg[key]
            local body, setBadge = makeDropdown(page, C.label, key == "Nutcracker")
            local function badge()
                setBadge((C.on and "ligado" or "desligado") .. "  •  " .. (C.weapon == "scepter" and "cetro" or "espada"))
            end
            makeToggle(body, "Atacar o " .. C.label, C.on, function(v)
                C.on = v
                badge()
            end)
            makeInfo(body, "Arena: Workspace." .. table.concat(C.arena, "."), "info")
            makeToggle(body, "Lutar só dentro da arena (fora o dano não conta)", C.arenaOnly, function(v)
                C.arenaOnly = v
            end)
            local wb
            wb = makeButton(body, labels[C.weapon], nil, function()
                C.weapon = C.weapon == "scepter" and "sword" or "scepter"
                wb.Text = labels[C.weapon]
                badge()
            end)
            makeInput(body, "Cetro: distância (studs)", C.distMagic, function(text, box)
                local n = tonumber(text)
                if n and n >= 3 and n <= CFG.MAGIC_RANGE then C.distMagic = n end
                box.Text = tostring(C.distMagic)
            end)
            makeInput(body, "Espada: distância (studs)", C.distSword, function(text, box)
                local n = tonumber(text)
                if n and n >= 1 and n <= 30 then C.distSword = n end
                box.Text = tostring(C.distSword)
            end)
            makeToggle(body, "Girar em volta (desviar)", C.orbit, function(v) C.orbit = v end)
            makeInput(body, "Trocar o lado do giro a cada (s)", C.sideTime, function(text, box)
                local n = tonumber(text)
                if n and n >= 0.5 and n <= 30 then C.sideTime = n end
                box.Text = tostring(C.sideTime)
            end)
            badge()
            return body
        end

        makeSection(page, "BOSSES")
        local nut = bossBox("Nutcracker")
        -- so do Nutcracker
        makeToggle(nut, "Matar os minions primeiro (GreenNutcracker)", Bo.cfg.Nutcracker.minionsFirst, function(v)
            Bo.cfg.Nutcracker.minionsFirst = v
        end)
        makeInput(nut, "Minions: só os que estão até (studs)", Bo.cfg.Nutcracker.minionRange, function(text, box)
            local n = tonumber(text)
            if n and n >= 10 and n <= 500 then Bo.cfg.Nutcracker.minionRange = n end
            box.Text = tostring(Bo.cfg.Nutcracker.minionRange)
        end)
        makeInfo(nut, "Ataques conhecidos (desvio com dash): CannonShell, CannonMark, CannonBlast, LungeLane.")
        bossBox("Morten")

        makeSection(page, "DESVIO DE ATAQUES (APRENDE SOZINHO)")
        local D = CFG.BDodge
        makeToggle(page, "Desviar dos ataques do boss", D.on, function(v) D.on = v end)
        makeToggle(page, "Desviar também jogando manual (sem Auto Boss)", D.manual, function(v) D.manual = v end)
        makeToggle(page, "Pular quando o ataque vem por baixo", D.jump, function(v) D.jump = v end)
        makeInput(page, "Distância do passo de desvio (studs)", D.dodgeDist, function(text, box)
            local n = tonumber(text)
            if n and n >= 3 and n <= 40 then D.dodgeDist = n end
            box.Text = tostring(D.dodgeDist)
        end)
        D.panel = makeInfo(page, "Vistos: 0 | Ameaças: 0 | Desvios: 0 | Ragdolls: 0", "status")
        makeButton(page, "COPIAR RELATÓRIO", COLORS.accent, function()
            local text = D.reportText and D.reportText() or ""
            if setclipboard then pcall(setclipboard, text) end
            if writefile then pcall(writefile, "RXHub_boss_relatorio.txt", text) end
        end)
        makeButton(page, "ZERAR APRENDIZADO", COLORS.danger, function()
            D.sigs, D.margin, D.lead, D.watchRadius = {}, 3, 0.8, 120
            D.dashSpeed, D.emergency = 70, 0.4
            D.stats = {seen = 0, threats = 0, dodges = 0, hits = 0, hitsNoObj = 0, streak = 0}
            D.reportLines = {}
            if D.save then D.save() end
        end)
        makeInfo(page, "Vigia os efeitos/objetos novos perto de você, mede a velocidade e, se forem te acertar, dá um passo para o lado antes. Quando você toma ragdoll, ele marca o que estava perto como perigoso e aumenta a margem e a antecedência; quando desvia bem várias vezes, afina a margem. O aprendizado fica salvo (RXHub_boss_aprendizado.json) e o relatório vai para a área de transferência e para RXHub_boss_relatorio.txt.")

        makeInfo(page, "Sistema próprio: só procura os bosses ligados (nunca os mobs do Auto Mob). Cada boss usa a própria arena, arma, distâncias e giro. Sem boss carregado, vai para a arena do primeiro ligado (portal para as ruínas se precisar) e espera lá. A câmera segue o alvo se a opção da aba AUTO MOB estiver ligada.")
    end)

    makePage("FARM", function(page)
        makeSection(page, "AUTO FARM - RECURSOS")
        Tree.toggle = makeToggle(page, "Auto farm de recursos", false, function(v)
            if v and farmEnabled and farmToggle then
                farmToggle.set(false) -- um de cada vez
            end
            if v and CFG.Boss.on and CFG.Boss.toggle then
                CFG.Boss.toggle.set(false)
            end
            Tree.enabled = v
            if v then
                Tree.lastScan = 0
                Tree.lastPortalSearch = 0
                Tree.findPortals()
                log("Auto farm de recursos ligado (" .. table.concat(Tree.words, ", ") .. ")")
            else
                Tree.target = nil
                Tree.aimTarget = nil
                Tree.start = 0
                Tree.setEquipKind(nil)
                stopMoving()
                Tree.setStatus("Auto farm desligado")
            end
        end)

        local function kindToggles(group, title)
            local body, setBadge = makeDropdown(page, title, false)
            local total = 0
            local function refresh()
                local on = 0
                total = 0
                for _, k in ipairs(Tree.KINDS) do
                    if k.group == group then
                        total += 1
                        if Tree.kinds[k.key] then
                            on += 1
                        end
                    end
                end
                setBadge(on .. "/" .. total .. " ligados")
            end
            for _, k in ipairs(Tree.KINDS) do
                if k.group == group then
                    makeToggle(body, k.label, Tree.kinds[k.key], function(v)
                        Tree.kinds[k.key] = v
                        Tree.applyKinds()
                        refresh()
                    end)
                end
            end
            refresh()
        end

        makeSection(page, "RECURSOS")
        kindToggles("tree", "Árvores  •  machado")
        kindToggles("ore", "Minérios  •  picareta")

        makeSection(page, "LIMITE")
        makeInput(page, "Desistir do recurso após (s)", CFG.TREE_TIMEOUT, function(text, box)
            local n = tonumber(text)
            if n and n >= 5 and n <= 300 then CFG.TREE_TIMEOUT = n end
            box.Text = tostring(CFG.TREE_TIMEOUT)
        end)

        makeSection(page, "REQUESTS FIXOS")
        makeInfo(page, "RemoteEvent  -  RequestSwing(part)\nGolpe na árvore ou minério (parte principal do alvo)", "remote")
        makeInfo(page, "RemoteEvent  -  RequestSetEquipment(categoria, item)\nColoca a ferramenta no slot: (\"Axe\", machado) ou (\"Pickaxe\", picareta)", "remote")
        makeInfo(page, "RemoteEvent  -  RequestEquipSlot(categoria)\nSegura na mão: (\"Axe\") para árvore ou (\"Pickaxe\") para minério", "remote")

        makeSection(page, "STATUS")
        Tree.statusLabel = makeInfo(page, "Auto farm desligado", "status")
    end)

    makePage("WEATHER", function(page)
        local W = CFG.Weather
        makeSection(page, "CLIMA ATUAL")
        W.nowLabel = makeInfo(page, "Clima: detectando...", "status")
        makeButton(page, "DETECTAR CLIMA (RELATÓRIO)", COLORS.accent, function()
            local text = W.report and W.report() or ""
            W.reportLabel.Text = text
            if setclipboard then pcall(setclipboard, text) end
        end)
        W.reportLabel = makeInfo(page, "Clique em DETECTAR para ver onde o jogo guarda o clima (copia o relatório também).", "info")

        makeSection(page, "PROCURAR SERVIDOR")
        makeInput(page, "Clima procurado", W.target, function(text, box)
            if text ~= "" then W.target = text end
            box.Text = W.target
            if W.saveState then W.saveState() end
        end)
        W.toggle = makeToggle(page, "Procurar servidor com esse clima (troca sozinho)", W.hunting, function(v)
            W.hunting = v
            if W.saveState then W.saveState() end
            if v and W.startHunt then task.spawn(W.startHunt) end
        end)
        makeInput(page, "Esperar o clima carregar (s)", W.waitTime, function(text, box)
            local n = tonumber(text)
            if n and n >= 3 and n <= 120 then W.waitTime = n end
            box.Text = tostring(W.waitTime)
            if W.saveState then W.saveState() end
        end)
        makeInput(page, "Link do loadstring (raw)", W.url ~= "" and W.url or "", function(text, box)
            W.url = text
            box.Text = text
            if W.saveState then W.saveState() end
        end)
        makeButton(page, "TROCAR DE SERVIDOR AGORA", nil, function()
            if W.hop then task.spawn(W.hop, "manual") end
        end)
        makeButton(page, "LIMPAR SERVIDORES VISITADOS", COLORS.danger, function()
            W.visited, W.history = {}, {}
            if W.saveState then W.saveState() end
            if W.refreshHistory then W.refreshHistory() end
        end)
        W.statusLabel = makeInfo(page, "Procura desligada", "status")
        W.historyLabel = makeInfo(page, "Servidores checados: nenhum", "info")
        makeSection(page, "OUTROS SERVIDORES (LISTA DE HUBS DO JOGO)")
        makeInfo(page, "Lê a lista de hubs do próprio jogo (Showrooms → Hubs) sozinho, a cada X segundos, sem entrar. Quando abrir um hub, ele aparece aqui com jogadores, clima (se o jogo mandar) e ENTRAR. Hub novo com o clima procurado: avisa na tela e manda no webhook.")
        makeToggle(page, "Receber sozinho", true, function(v)
            if W.remote then W.remote.auto = v end
        end)
        makeInput(page, "Atualizar a cada (s)", 15, function(text, box)
            local n = tonumber(text)
            if n and n >= 5 and n <= 300 and W.remote then W.remote.interval = n end
            box.Text = tostring(W.remote and W.remote.interval or 15)
        end)
        W.remoteStatus = makeInfo(page, "Esperando a primeira atualização...", "status")
        makeButton(page, "ATUALIZAR AGORA", COLORS.accent, function()
            W.remoteStatus.Text = "Pedindo a lista de hubs..."
            task.spawn(function()
                local _, why = W.requestHubs()
                if why ~= "resposta recebida" then W.remoteStatus.Text = "Sem resposta do servidor" end
            end)
        end)
        makeButton(page, "COPIAR RELATÓRIO DOS DADOS", nil, function()
            local text = W.remoteReport()
            if setclipboard then pcall(setclipboard, text) end
            if writefile then pcall(writefile, "RXHub_servidores.txt", text) end
            W.remoteStatus.Text = "Relatório copiado e salvo em RXHub_servidores.txt"
        end)
        local list = Instance.new("Frame")
        list.Size = UDim2.new(1, 0, 0, 0)
        list.AutomaticSize = Enum.AutomaticSize.Y
        list.BackgroundTransparency = 1
        list.LayoutOrder = nextOrder(page)
        local ll = Instance.new("UIListLayout")
        ll.SortOrder = Enum.SortOrder.LayoutOrder
        ll.Padding = UDim.new(0, 4)
        ll.Parent = list
        list.Parent = page
        function W.refreshRemote()
            for _, c in ipairs(list:GetChildren()) do
                if c:IsA("GuiObject") then c:Destroy() end
            end
            local rows = W.remoteList()
            local t = (W.target or ""):lower()
            table.sort(rows, function(a, b)
                local am = a.weather and t ~= "" and a.weather:lower():find(t, 1, true) and 1 or 0
                local bm = b.weather and t ~= "" and b.weather:lower():find(t, 1, true) and 1 or 0
                if am ~= bm then return am > bm end
                return (tonumber(a.players) or 0) > (tonumber(b.players) or 0)
            end)
            W.remoteStatus.Text = string.format("Atualizado %s  •  hubs abertos: %d%s",
                tostring(W.remote.lastAtText or "-"), #rows,
                (#rows == 0 and W.remote.empty) and ("\n" .. W.remote.empty) or "")
            for i, e in ipairs(rows) do
                if i > 25 then break end
                local hit = e.weather and t ~= "" and e.weather:lower():find(t, 1, true)
                local b = Instance.new("TextButton")
                b.Size = UDim2.new(1, 0, 0, 32)
                b.BackgroundColor3 = hit and Color3.fromRGB(40, 90, 60) or COLORS.item
                b.TextColor3 = COLORS.text
                b.Font = Enum.Font.GothamMedium
                b.TextSize = 11
                b.TextXAlignment = Enum.TextXAlignment.Left
                b.TextTruncate = Enum.TextTruncate.AtEnd
                local who = e.name and tostring(e.name) or (e.job and e.job:sub(1, 8)) or tostring(e.key)
                local pl = e.players and (tostring(e.players) .. (e.max and ("/" .. tostring(e.max)) or "") .. " jog.") or "? jog."
                b.Text = string.format("   %s  •  %s  •  %s   %s", who, tostring(e.weather or "clima ?"), pl,
                    e.job and "[ENTRAR]" or "[sem JobId]")
                b.LayoutOrder = i
                corner(b, 6)
                b.Parent = list
                connect(b.MouseButton1Click, function()
                    if e.job and CFG.Hook.join then
                        CFG.Hook.join(e.job)
                    elseif W.remoteStatus then
                        W.remoteStatus.Text = "Esse hub não veio com JobId. Dados: " .. tostring(e.raw)
                    end
                end)
            end
        end

        makeInfo(page, "Como funciona: espera o clima carregar; se não for o procurado, pega a lista de servidores públicos, entra num que ainda não visitou e o script volta sozinho lá (pelo link do loadstring, ou pelo RXHub.lua na pasta workspace do Xeno) e continua procurando. Achou: para, avisa na tela e toca um som.")
    end)

    makePage("WEBHOOK", function(page)
        local H = CFG.Hook
        makeSection(page, "WEBHOOK (DISCORD)")
        makeInput(page, "Link do webhook", H.url, function(text, box)
            H.url = text
            box.Text = text
            if H.save then H.save() end
        end)
        makeToggle(page, "Enviar quando achar o clima procurado", H.onFound, function(v)
            H.onFound = v
            if H.save then H.save() end
        end)
        makeToggle(page, "Enviar também cada servidor checado", H.onEach, function(v)
            H.onEach = v
            if H.save then H.save() end
        end)
        makeToggle(page, "Marcar @everyone", H.mention, function(v)
            H.mention = v
            if H.save then H.save() end
        end)
        makeButton(page, "TESTAR WEBHOOK (ESTE SERVIDOR)", COLORS.accent, function()
            local W = CFG.Weather
            local cur = W.current and W.current() or "?"
            if H.send then task.spawn(H.send, "Teste - servidor atual", 0xFEE75C, cur) end
        end)
        makeButton(page, "COPIAR CÓDIGO DESTE SERVIDOR", nil, function()
            if setclipboard and H.joinCode then pcall(setclipboard, H.joinCode()) end
        end)
        H.status = makeInfo(page, "Webhook: " .. (H.url ~= "" and "configurado" or "sem link"), "status")

        makeSection(page, "ENTRAR EM SERVIDOR")
        local box = makeInput(page, "JobId, código ou link", "", function() end)
        box.PlaceholderText = "cole aqui"
        makeButton(page, "ENTRAR NO SERVIDOR", COLORS.on, function()
            if H.join then H.join(box.Text) end
        end)
        makeButton(page, "COLAR DA ÁREA DE TRANSFERÊNCIA E ENTRAR", nil, function()
            local ok, text = pcall(function() return getclipboard and getclipboard() end)
            if ok and type(text) == "string" and text ~= "" then
                box.Text = text
                if H.join then H.join(text) end
            elseif H.status then
                H.status.Text = "O executor não deixa ler a área de transferência: cole no campo acima"
            end
        end)
        makeInfo(page, "Aceita só o JobId, o código inteiro do webhook (TeleportToPlaceInstance(...)) ou o link do navegador. O hub roda de novo sozinho no servidor novo.")

        makeSection(page, "SERVIDORES ENCONTRADOS")
        local list = Instance.new("Frame")
        list.Size = UDim2.new(1, 0, 0, 0)
        list.AutomaticSize = Enum.AutomaticSize.Y
        list.BackgroundTransparency = 1
        list.LayoutOrder = nextOrder(page)
        local l = Instance.new("UIListLayout")
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Padding = UDim.new(0, 4)
        l.Parent = list
        list.Parent = page
        function H.refreshList()
            for _, c in ipairs(list:GetChildren()) do
                if c:IsA("GuiObject") then c:Destroy() end
            end
            if #H.found == 0 then
                local e = Instance.new("TextLabel")
                e.Size = UDim2.new(1, 0, 0, 22)
                e.BackgroundTransparency = 1
                e.Text = "Nenhum ainda (a aba WEATHER preenche quando achar)"
                e.TextColor3 = COLORS.sub
                e.Font = Enum.Font.Gotham
                e.TextSize = 11
                e.Parent = list
                return
            end
            for i = #H.found, 1, -1 do
                local f = H.found[i]
                local b = Instance.new("TextButton")
                b.Size = UDim2.new(1, 0, 0, 30)
                b.BackgroundColor3 = COLORS.item
                b.AutoButtonColor = true
                b.TextColor3 = COLORS.text
                b.Font = Enum.Font.GothamMedium
                b.TextSize = 11
                b.TextXAlignment = Enum.TextXAlignment.Left
                b.Text = string.format("   %s  •  %s  •  %s   [ENTRAR]", f.t or "", tostring(f.weather), (f.job or ""):sub(1, 8))
                b.LayoutOrder = #H.found - i
                corner(b, 6)
                b.Parent = list
                connect(b.MouseButton1Click, function()
                    if H.join then H.join(f.job .. " placeId=" .. tostring(f.place or game.PlaceId)) end
                end)
            end
        end
        H.refreshList()
    end)

    makePage("FPS BOOST", function(page)
        makeSection(page, "CONTADOR")
        makeToggle(page, "Mostrar FPS na tela", false, function(v)
            Boost.makeCounter()
            Boost.counter.Visible = v
        end)
        Boost.makeCounter()
        Boost.statusLabel = makeInfo(page, "FPS agora: --", "status")

        local toggles = {}
        local function opt(key, text, fn)
            toggles[key] = makeToggle(page, text, false, fn)
        end

        makeSection(page, "GRÁFICO")
        opt("qualidade", "Qualidade mínima do Roblox", function(v) Boost.quality(v) end)
        opt("iluminacao", "Sem sombras, neblina e efeitos de luz", function(v) Boost.lighting(v) end)
        opt("terreno", "Água e grama do terreno leves", function(v) Boost.terrain(v) end)

        makeSection(page, "MAPA")
        opt("texturas", "Remover texturas e decalques", function(v) Boost.toggleWorld("texturas", v) end)
        opt("materiais", "Materiais lisos (SmoothPlastic)", function(v) Boost.toggleWorld("materiais", v) end)
        opt("sombras", "Peças sem sombra", function(v) Boost.toggleWorld("sombras", v) end)
        opt("particulas", "Desligar partículas, fumaça e rastros", function(v) Boost.toggleWorld("particulas", v) end)
        opt("luzes", "Desligar luzes (lâmpadas, tochas)", function(v) Boost.toggleWorld("luzes", v) end)

        makeSection(page, "EXTREMO")
        opt("tela", "Tela preta (não desenha o 3D, para AFK)", function(v) Boost.render3d(v) end)
        local capBox = makeInput(page, "Limite de FPS (0 = sem limite)", 0, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n <= 1000 then
                if not Boost.setCap(n == 0 and 999 or n) then
                    box.Text = "sem setfpscap"
                    return
                end
            end
            box.Text = tostring(n or 0)
        end)
        capBox.PlaceholderText = "0"

        makeSection(page, "ATALHO")
        makeButton(page, "ATIVAR TUDO (pc batata)", COLORS.accent, function()
            for key, t in pairs(toggles) do
                if key ~= "tela" and not t.get() then
                    t.set(true)
                end
            end
        end)
        makeButton(page, "Desativar tudo", nil, function()
            for _, t in pairs(toggles) do
                if t.get() then
                    t.set(false)
                end
            end
        end)
    end)

    makePage("PLAYER", function(page)
        makeSection(page, "AIM FOV (CETRO)")
        Move.aim.onToggle = makeToggle(page, "Aim FOV", Move.aim.on, function(v)
            Move.aim.on = v
            if v then task.spawn(Move.aimScan) end
        end)
        makeInput(page, "Tamanho do FOV (raio em px)", Move.aim.radius, function(text, box)
            local n = tonumber(text)
            if n and n >= 20 and n <= 600 then Move.aim.radius = n end
            box.Text = tostring(Move.aim.radius)
        end)
        Move.aim.lockToggle = makeToggle(page, "Mira travada no mob (recomendado)", Move.aim.lockMode, function(v)
            Move.aim.lockMode = v
            Move.aimRelease()
        end)
        makeInfo(page, "Círculo branco: nenhum mob dentro. Verde: tem mob. Segurando o clique com o cetro: travada = o cursor fica no mob mais perto (acerta todos os tiros); destravada = o mouse fica livre e só pula no mob na hora de cada tiro.")

        makeSection(page, "CAVALO")
        local Mt = {on = false, lastTry = 0, fails = 0, pauseUntil = 0}
        Move.mount = Mt
        -- esta montado? (sentado num assento / modelo de montaria no personagem)
        function Mt.isMounted()
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not hum then return false end
            if hum.SeatPart then return true end
            for _, d in ipairs(char:GetChildren()) do
                if d:IsA("Model") then
                    local n = d.Name:lower()
                    if n:find("horse", 1, true) or n:find("mount", 1, true) or n:find("cavalo", 1, true) then
                        return true
                    end
                end
            end
            local ok, attr = pcall(function() return char:GetAttribute("Mounted") or hum:GetAttribute("Mounted") end)
            return ok and attr == true
        end
        Mt.toggle = makeToggle(page, "Auto equipar cavalo (RequestMount)", false, function(v)
            Mt.on = v
            Mt.fails, Mt.pauseUntil = 0, 0
        end)
        Mt.status = makeInfo(page, "Cavalo: desligado", "status")
        makeInfo(page, "RemoteEvent - ReplicatedStorage.Remotes.RequestMount()", "remote")
        task.spawn(function()
            while not unloaded do
                task.wait(0.5)
                if Mt.on then
                    local char = player.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if not hum or hum.Health <= 0 then
                        Mt.status.Text = "Cavalo: aguardando personagem"
                    elseif Mt.isMounted() then
                        Mt.fails = 0
                        Mt.status.Text = "Cavalo: montado"
                    elseif os.clock() < Mt.pauseUntil then
                        Mt.status.Text = string.format("Cavalo: não montou depois de várias tentativas\ntentando de novo em %.0fs",
                            Mt.pauseUntil - os.clock())
                    elseif os.clock() - Mt.lastTry >= 3 then
                        -- so pede quando NAO esta montado (o remote pode alternar montar/desmontar)
                        Mt.lastTry = os.clock()
                        local remote = getRemote("RequestMount")
                        if remote then
                            pcall(function() remote:FireServer() end)
                            Mt.fails += 1
                            Mt.status.Text = "Cavalo: pedindo para montar (tentativa " .. Mt.fails .. ")"
                            if Mt.fails >= 5 then
                                Mt.fails = 0
                                Mt.pauseUntil = os.clock() + 30
                            end
                        else
                            Mt.status.Text = "Cavalo: RequestMount não encontrado"
                        end
                    end
                elseif Mt.status.Text ~= "Cavalo: desligado" then
                    Mt.status.Text = "Cavalo: desligado"
                end
            end
        end)

        makeSection(page, "SPEED")
        Move.speedToggle = makeToggle(page, "Speed", Move.speedOn, function(v)
            Move.speedOn = v
            if not v then
                Move.restoreSpeed()
            end
        end)
        makeInput(page, "Velocidade (normal = 16)", Move.speed, function(text, box)
            local n = tonumber(text)
            if n and n >= 1 and n <= 500 then Move.speed = n end
            box.Text = tostring(Move.speed)
        end)
    end)

    makePage("BUSCA", function(page)
        makeSection(page, "PESQUISAR NO JOGO TODO")

        local searchId = 0
        local lastResults = {}
        local highlight
        local onlyTop, onlyPhysical, onlyEvents, onlyWorkspace = false, false, false, false
        local status, list

        -- caixa de pesquisa (Enter tambem pesquisa)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 32)
        row.BackgroundColor3 = COLORS.item
        row.LayoutOrder = nextOrder(page)
        corner(row, 6)

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -16, 0, 24)
        box.Position = UDim2.fromOffset(8, 4)
        box.BackgroundColor3 = COLORS.bg
        box.Text = ""
        box.PlaceholderText = "Nome, classe ou caminho (vazio = tudo)"
        box.PlaceholderColor3 = COLORS.sub
        box.TextColor3 = COLORS.text
        box.Font = Enum.Font.Gotham
        box.TextSize = 12
        box.ClearTextOnFocus = false
        box.TextXAlignment = Enum.TextXAlignment.Left
        box.Parent = row
        corner(box, 4)
        local boxPad = Instance.new("UIPadding")
        boxPad.PaddingLeft = UDim.new(0, 6)
        boxPad.Parent = box
        row.Parent = page

        local function posOf(obj)
            local ok, p = pcall(function()
                if obj:IsA("BasePart") then
                    return obj.Position
                elseif obj:IsA("Model") then
                    return obj:GetPivot().Position
                end
            end)
            return ok and p or nil
        end

        local function clearList()
            for _, c in ipairs(list:GetChildren()) do
                if c:IsA("GuiButton") then
                    c:Destroy()
                end
            end
        end

        -- clicar num resultado: copia o caminho e destaca o objeto no mundo
        local function pick(obj, path)
            if clip then
                pcall(clip, path)
            end
            print("[HUB] Selecionado: " .. path .. " (" .. obj.ClassName .. ")")
            status.Text = "Copiado: " .. path

            if highlight then
                pcall(function() highlight:Destroy() end)
                highlight = nil
            end
            if obj:IsA("BasePart") or obj:IsA("Model") then
                local sel = Instance.new("SelectionBox")
                sel.Adornee = obj
                sel.Color3 = Color3.fromRGB(80, 255, 120)
                sel.LineThickness = 0.06
                sel.SurfaceTransparency = 0.8
                sel.SurfaceColor3 = Color3.fromRGB(80, 255, 120)
                sel.Parent = visuals
                highlight = sel
                task.delay(8, function()
                    if highlight == sel then
                        pcall(function() sel:Destroy() end)
                        highlight = nil
                    end
                end)
            end
        end

        -- classes de eventos/remotes
        local EVENT_CLASSES = {
            RemoteEvent = true, RemoteFunction = true, UnreliableRemoteEvent = true,
            BindableEvent = true, BindableFunction = true,
        }
        -- servicos que o executor nao deve mexer (podem fechar o jogo)
        local SKIP_SERVICES = {
            CoreGui = true, CorePackages = true, RobloxPluginGuiService = true,
            PluginGuiService = true, PluginDebugService = true, RobloxReplicatedStorage = true,
            VirtualInputManager = true,
        }

        local function searchRoots()
            if onlyWorkspace then
                return {Workspace}
            end
            local roots = {}
            local ok, services = pcall(function()
                return game:GetChildren()
            end)
            if ok then
                for _, svc in ipairs(services) do
                    local okC, cls = pcall(function() return svc.ClassName end)
                    if okC and not SKIP_SERVICES[cls] then
                        table.insert(roots, svc)
                    end
                end
            end
            return roots
        end

        local function runSearch()
            searchId += 1
            local myId = searchId
            local q = box.Text:lower()
            clearList()
            lastResults = {}
            status.Text = "Procurando..."

            task.spawn(function()
                local character = player.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local found, checked, events = {}, 0, 0
                local stack = searchRoots()

                local function consider(c)
                    local okN, name, class = pcall(function()
                        return c.Name, c.ClassName
                    end)
                    if not okN then
                        return false
                    end
                    local isEvent = EVENT_CLASSES[class] == true
                    local physical = c:IsA("BasePart") or c:IsA("Model")
                    local path = "?"
                    pcall(function() path = c:GetFullName() end)
                    if (q == "" or name:lower():find(q, 1, true)
                        or class:lower():find(q, 1, true)
                        or path:lower():find(q, 1, true))
                        and (not onlyPhysical or physical)
                        and (not onlyEvents or isEvent)
                        and #found < 20000 then
                        local p = posOf(c)
                        if isEvent then
                            events += 1
                        end
                        table.insert(found, {
                            obj = c,
                            path = path,
                            event = isEvent,
                            dist = (p and root) and (p - root.Position).Magnitude or math.huge,
                        })
                    end
                    return true
                end

                -- percorre aos poucos para nao travar o jogo
                while #stack > 0 do
                    if myId ~= searchId or unloaded then
                        return
                    end
                    local parent = table.remove(stack)
                    local ok, children = pcall(function()
                        return parent:GetChildren()
                    end)
                    if ok then
                        for _, c in ipairs(children) do
                            checked += 1
                            if c ~= routeFolder and c ~= gui and consider(c) and not onlyTop then
                                table.insert(stack, c)
                            end
                            if checked % 1500 == 0 then
                                status.Text = string.format("Procurando... %d verificados, %d achados",
                                    checked, #found)
                                task.wait()
                                if myId ~= searchId or unloaded then
                                    return
                                end
                            end
                        end
                    end
                end

                -- objetos fora do jogo (nil), se o executor permitir
                if not onlyWorkspace and getnilinstances then
                    local okNil, nils = pcall(getnilinstances)
                    if okNil and type(nils) == "table" then
                        for _, c in ipairs(nils) do
                            checked += 1
                            consider(c)
                        end
                    end
                end

                -- eventos primeiro, depois os mais perto, depois por caminho
                table.sort(found, function(a, b)
                    if a.event ~= b.event then
                        return a.event
                    end
                    if a.dist ~= b.dist then
                        return a.dist < b.dist
                    end
                    return a.path < b.path
                end)
                lastResults = found

                local shown = math.min(#found, 400)
                status.Text = string.format("%d achados (%d eventos) em %d objetos%s. Clique para copiar o caminho.",
                    #found, events, checked, #found > 400 and " (mostrando 400; use Copiar todos)" or "")

                for i = 1, shown do
                    if myId ~= searchId or unloaded then
                        return
                    end
                    local e = found[i]
                    local obj = e.obj
                    local path = e.path

                    local b = Instance.new("TextButton")
                    b.Size = UDim2.new(1, -6, 0, 34)
                    b.BackgroundColor3 = e.event and COLORS.header or COLORS.item
                    b.TextColor3 = COLORS.text
                    b.Font = Enum.Font.Gotham
                    b.TextSize = 11
                    b.TextXAlignment = Enum.TextXAlignment.Left
                    b.TextTruncate = Enum.TextTruncate.AtEnd
                    b.Text = string.format("  %s%s  [%s]%s\n  %s",
                        e.event and "[EVENTO] " or "", obj.Name, obj.ClassName,
                        e.dist < math.huge and string.format("  %.0f studs", e.dist) or "",
                        path)
                    b.LayoutOrder = i
                    corner(b, 4)
                    b.Parent = list
                    b.MouseButton1Click:Connect(function()
                        pick(obj, path)
                    end)

                    if i % 25 == 0 then
                        task.wait()
                    end
                end
            end)
        end

        connect(box.FocusLost, function(enterPressed)
            if enterPressed then
                runSearch()
            end
        end)

        makeCheckbox(page, "Só eventos (RemoteEvent, RemoteFunction, Bindable...)", false, function(v)
            onlyEvents = v
        end)
        makeCheckbox(page, "Só a Workspace", false, function(v)
            onlyWorkspace = v
        end)
        makeCheckbox(page, "Só o primeiro nível (sem entrar nas pastas)", false, function(v)
            onlyTop = v
        end)
        makeCheckbox(page, "Só Models e Parts", false, function(v)
            onlyPhysical = v
        end)

        makeButton(page, "LISTAR / PESQUISAR", COLORS.accent, runSearch)

        makeButton(page, "Copiar todos os resultados", nil, function()
            if #lastResults == 0 then
                status.Text = "Nada para copiar. Pesquise primeiro."
                return
            end
            local lines = {}
            for i, e in ipairs(lastResults) do
                if i > 20000 then
                    table.insert(lines, "... (" .. (#lastResults - 20000) .. " a mais)")
                    break
                end
                local path = e.path or "?"
                table.insert(lines, string.format("%s [%s]%s", path, e.obj.ClassName,
                    e.dist < math.huge and string.format(" %.0f studs", e.dist) or ""))
            end
            local text = table.concat(lines, "\n")
            if clip then
                pcall(clip, text)
            end
            if writefile then
                pcall(writefile, "workspace_lista.txt", text)
            end
            status.Text = #lines .. " linhas copiadas (Ctrl+V no Bloco de Notas)"
        end)

        status = makeInfo(page, "Procura em todos os serviços (Workspace, ReplicatedStorage, Players...). Vazio lista tudo.", "status")

        list = Instance.new("ScrollingFrame")
        list.Size = UDim2.new(1, 0, 0, 260)
        list.BackgroundColor3 = COLORS.side
        list.BorderSizePixel = 0
        list.ScrollBarThickness = 4
        list.CanvasSize = UDim2.new()
        list.AutomaticCanvasSize = Enum.AutomaticSize.Y
        list.LayoutOrder = nextOrder(page)
        corner(list, 6)
        local listLayout = Instance.new("UIListLayout")
        listLayout.Padding = UDim.new(0, 3)
        listLayout.SortOrder = Enum.SortOrder.LayoutOrder
        listLayout.Parent = list
        local listPad = Instance.new("UIPadding")
        listPad.PaddingTop = UDim.new(0, 4)
        listPad.PaddingLeft = UDim.new(0, 4)
        listPad.Parent = list
        list.Parent = page
    end)

    makePage("CONSOLE", function(page)
        makeSection(page, "CONSOLE DE AÇÕES E REMOTES")
        makeCheckbox(page, "Enviados pelo hub (azul)", Console.show.ENVIADO, function(v)
            Console.show.ENVIADO = v
            Console.redraw()
        end)
        makeCheckbox(page, "Recebidos do servidor (verde)", Console.show.RECEBIDO, function(v)
            Console.show.RECEBIDO = v
            Console.redraw()
        end)
        makeCheckbox(page, "Ações / log do hub (cinza)", Console.show.LOG, function(v)
            Console.show.LOG = v
            Console.redraw()
        end)
        makeToggle(page, "Pausar", false, function(v)
            Console.paused = v
        end)
        local filterBox = makeInput(page, "Filtro (nome do remote...)", "", function(text)
            Console.filter = text:lower()
            Console.redraw()
        end)
        filterBox.PlaceholderText = "tudo"

        local list = Instance.new("ScrollingFrame")
        list.Size = UDim2.new(1, 0, 0, 300)
        list.BackgroundColor3 = Color3.fromRGB(10, 11, 16)
        list.BorderSizePixel = 0
        list.ScrollBarThickness = 4
        list.ScrollBarImageColor3 = COLORS.accent
        list.CanvasSize = UDim2.new()
        list.AutomaticCanvasSize = Enum.AutomaticSize.Y
        list.LayoutOrder = nextOrder(page)
        corner(list, 8)
        stroke(list, COLORS.stroke, 1, 0.2)
        padding(list, 8, 10, 6, 6)
        local listLayout = Instance.new("UIListLayout")
        listLayout.Padding = UDim.new(0, 2)
        listLayout.SortOrder = Enum.SortOrder.LayoutOrder
        listLayout.Parent = list
        list.Parent = page
        Console.list = list
        Console.redraw()

        local countLabel
        makeButton(page, "Copiar console (Ctrl+V no Bloco de Notas)", COLORS.accent, function()
            local n = Console.copy()
            if countLabel then
                countLabel.Text = n .. " linhas copiadas (também salvo em hub_console.txt)"
            end
        end)
        makeButton(page, "Limpar", nil, function()
            table.clear(Console.lines)
            Console.redraw()
        end)
        countLabel = makeInfo(page, "Mostra até " .. Console.MAX .. " linhas. Linhas repetidas viram um contador (x5).", "status")
    end)

    makePage("CONFIG", function(page)
        local B = CFG.Binds
        -- funcoes com tecla (padrao das antigas: G, J, H, N, M, F6)
        B.add("automob", "Auto Mob", farmToggle, "G")
        B.add("autoboss", "Auto Boss", CFG.Boss.toggle, nil)
        B.add("farm", "Auto farm de recursos", Tree.toggle, "J")
        B.add("aim", "Aim FOV", Move.aim.onToggle, nil)
        B.add("aimlock", "Mira travada no mob", Move.aim.lockToggle, nil)
        B.add("camera", "Câmera seguindo a mira", Move.aim.camToggle, nil)
        B.add("speed", "Speed", Move.speedToggle, nil)
        B.add("mount", "Auto equipar cavalo", Move.mount and Move.mount.toggle, nil)
        B.add("weather", "Procurar clima (server hop)", CFG.Weather.toggle, nil)
        B.add("hitboxes", "Hitboxes", hitToggle, "H")
        B.add("nomes", "Nomes", nameToggle, "N")
        B.add("menu", "Abrir / fechar menu", nil, "M", function()
            if menu then
                if menuVisible then
                    menuVisible = false
                    menu.Visible = false
                elseif CFG.UI and CFG.UI.restore then
                    CFG.UI.restore()
                else
                    menuVisible = true
                    menu.Visible = true
                end
            end
        end)
        B.add("unload", "Desativar tudo (descarregar)", nil, "F6", unload)

        makeSection(page, "KEYBINDS")
        makeInfo(page, "Clique na tecla e aperte a nova. Esc cancela, Backspace deixa sem tecla. Fica salvo no executor (RXHub_keybinds.json).")
        for _, b in ipairs(B.list) do
            B.makeRow(page, b)
        end
        makeButton(page, "RESTAURAR TECLAS PADRÃO", COLORS.accent, B.resetAll)

        makeSection(page, "AUTO EXECUTAR")
        local A = CFG.AutoExec
        makeToggle(page, "Executar de novo ao trocar de servidor", A.on, function(v)
            A.on = v
            A.save()
        end)
        makeInput(page, "Link do loadstring (raw)", A.url, function(text, box)
            A.url = text
            box.Text = text
            A.save()
        end)
        makeInput(page, "Esperar depois de carregar (s)", A.delay, function(text, box)
            local n = tonumber(text)
            if n and n >= 0 and n <= 60 then A.delay = n end
            box.Text = tostring(A.delay)
            A.save()
        end)
        local hasQ = A.queueFn() ~= nil
        makeInfo(page, hasQ
            and "queue_on_teleport disponível. Ao trocar de servidor o hub roda de novo sozinho, pelo link acima (ou pelo RXHub.lua na pasta workspace do Xeno, se não tiver link)."
            or "Seu executor não tem queue_on_teleport. Para rodar sozinho em todo servidor, coloque o loadstring num arquivo .lua na pasta autoexec do Xeno.",
            hasQ and "status" or "warn")

        makeSection(page, "NA TELA")
        makeToggle(page, "Mostrar caixinha com o que está ativo", B.showActive, function(v)
            B.showActive = v
            B.save()
        end)
        B.makeOverlay(gui)

        makeSection(page, "MENU")
        makeButton(page, "DESATIVAR TUDO", COLORS.danger, unload)
    end)

    selectTab("AUTO MOB")
end)

stage("7/9 Sistema de ESP", function()
    params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.MaxParts = 5000

    task.spawn(function()
        while running do
            if namesEnabled or hitboxesEnabled then
                local ok, result = pcall(refreshESP)
                if espStatus then
                    espStatus.Text = ok and ("Objetos renderizados: " .. tostring(result))
                        or "Erro no ESP"
                end
                if not ok then
                    warn("[HUB] ESP: " .. tostring(result))
                end
            elseif next(elements) then
                clearAll()
            end
            task.wait(CFG.UPDATE_RATE)
        end
    end)
end)

stage("8/9 Sistema de Farm", function()
    PathfindingService = game:GetService("PathfindingService")

    pcall(function()
        VIM = game:GetService("VirtualInputManager")
    end)
    pcall(Equip.listen)
    pcall(Console.listenAll)

    log("   clique: VIM=" .. tostring(VIM ~= nil)
        .. " mouse1click=" .. tostring(mouse1click ~= nil)
        .. " keypress=" .. tostring(keypress ~= nil))

    -- a linha fica dentro da Camera: so voce ve e nao atrapalha a rota
    routeFolder = Instance.new("Folder")
    routeFolder.Name = "HubRoute"
    routeFolder.Parent = Workspace.CurrentCamera

    local RunService = game:GetService("RunService")
    connect(RunService.Heartbeat, function()
        pcall(Move.holdWatch)
        pcall(Move.heartbeat)
        local ok, e = pcall(Move.dodgeStep)
        if not ok then
            warn("[HUB] Desvio: " .. tostring(e))
        end
    end)
    -- personagem novo (morreu/respawn): comeca limpo
    if player.Character then
        task.spawn(Move.watchHealth, player.Character)
    end
    connect(player.CharacterAdded, function(char)
        Tree.portalChoice = nil
        Tree.portalWait = 0
        Tree.portalArrived = true
        Tree.portalFrom = nil
        Tree.target = nil
        Tree.lastArea = nil
        Tree.animCache = {}
        Tree.animPlaying = false
        waypoints = nil
        task.spawn(Move.watchHealth, char)
        Move.origSpeed = nil
    end)

    log("   StreamingEnabled=" .. tostring(Workspace.StreamingEnabled))

    -- slime que aparece/carrega entra na lista na hora, sem esperar a busca
    connect(Workspace.DescendantAdded, function(obj)
        if next(Boost.on) then
            pcall(Boost.onAdded, obj)
        end
        if farmEnabled and (obj:IsA("Model") or obj:IsA("BasePart")) and mobNameOf(obj) then
            mobs[obj] = true
        elseif Tree.enabled and Tree.matches(obj) then
            Tree.list[obj] = true
        elseif obj.Name == "TouchPart" and Tree.addPortal then
            task.defer(Tree.addPortal, obj)
        end
    end)

    currentPath = PathfindingService:CreatePath({
        AgentRadius = 2,
        AgentHeight = 5,
        AgentCanJump = true,
        WaypointSpacing = 4,
    })
    widePath = PathfindingService:CreatePath({
        AgentRadius = 3.5,
        AgentHeight = 6,
        AgentCanJump = true,
        WaypointSpacing = 3,
    })

    task.spawn(function()
        while running do
            if farmEnabled then
                if not scanning and os.clock() - lastScan > CFG.SCAN_INTERVAL then
                    task.spawn(function()
                        local ok, e = pcall(scanMobs)
                        if not ok then
                            scanning = false
                            warn("[HUB] Busca: " .. tostring(e))
                        end
                    end)
                end

                local ok, err = pcall(farmStep)
                if not ok then
                    setFarmStatus("Erro no farm (veja o F9)")
                    warn("[HUB] Farm: " .. tostring(err))
                end
            elseif Tree.enabled then
                if not Tree.scanning and os.clock() - Tree.lastScan > 3 then
                    task.spawn(function()
                        local ok, e = pcall(Tree.scan)
                        if not ok then
                            Tree.scanning = false
                            warn("[HUB] Busca arvores: " .. tostring(e))
                        end
                    end)
                end

                local ok, err = pcall(Tree.step)
                if not ok then
                    Tree.setStatus("Erro no auto farm (veja o F9)")
                    warn("[HUB] Arvores: " .. tostring(err))
                end
            end
            task.wait(0.03)
        end
    end)
end)

-- ===== AUTO BOSS: sistema proprio (nao usa a lista nem o loop do Auto Mob) =====
stage("8c Auto Boss", function()
    local Bo = CFG.Boss
    Bo.found = {}       -- [obj] = chave do boss ("Morten" / "Nutcracker")
    Bo.minions = {}
    Bo.lastSeen = {}    -- [chave] = posicao
    Bo.side = 1
    Bo.sideAt = 0
    Bo.lastHit = 0
    Bo.boxes = {}       -- [chave] = {cf, half} da arena
    Bo.curBox = nil     -- arena do boss atual (usada pelo desvio)

    -- qual boss e esse objeto? (so os ligados)
    function Bo.nameOf(obj)
        local key = Bo.keys[normalizeName(obj.Name)]
        if key and Bo.cfg[key] and Bo.cfg[key].on and (obj:IsA("Model") or obj:IsA("BasePart")) then
            return key
        end
        return nil
    end

    -- qualquer GreenNutcracker (do boss OU de jogador): so para o desvio ignorar o corpo
    function Bo.isMinionName(obj)
        return Bo.minionKeys[normalizeName(obj.Name)] ~= nil
    end

    -- minion do BOSS: so Workspace.NutcrackerBoss.GreenNutcracker (os de jogador ficam de fora)
    function Bo.minionOf(obj)
        local key = Bo.minionKeys[normalizeName(obj.Name)]
        if not key or not (obj:IsA("Model") or obj:IsA("BasePart")) then
            return nil
        end
        local parent = obj.Parent
        if parent and parent.Name == "NutcrackerBoss" and parent.Parent == Workspace then
            return key
        end
        return nil
    end

    function Bo.scan()
        local found, minions, stack, checked = {}, {}, {Workspace}, 0
        while #stack > 0 do
            if unloaded or not Bo.on then return end
            local parent = table.remove(stack)
            local ok, children = pcall(function() return parent:GetChildren() end)
            if ok then
                for _, child in ipairs(children) do
                    local key = Bo.nameOf(child)
                    if key then
                        found[child] = key
                    elseif Bo.minionOf(child) then
                        minions[child] = true
                    elseif not child:IsA("BasePart") or #child:GetChildren() > 0 then
                        if not Players:GetPlayerFromCharacter(child) then
                            table.insert(stack, child)
                        end
                    end
                    checked += 1
                    if checked % 500 == 0 then task.wait() end
                end
            end
        end
        Bo.found = found
        Bo.minions = minions
    end

    ----------------------------------------------------------------
    -- ARENAS (caminho fixo de cada boss; fora delas o dano nao conta)
    ----------------------------------------------------------------
    local function boxOf(plat)
        local box
        pcall(function()
            if plat:IsA("BasePart") then
                box = {cf = plat.CFrame, half = plat.Size / 2}
            elseif plat:IsA("Model") then
                local cf, size = plat:GetBoundingBox()
                box = {cf = cf, half = size / 2}
            else
                local mn, mx
                for _, d in ipairs(plat:GetDescendants()) do
                    if d:IsA("BasePart") then
                        local h = d.Size / 2
                        local a, b = d.Position - h, d.Position + h
                        mn = mn and Vector3.new(math.min(mn.X, a.X), math.min(mn.Y, a.Y), math.min(mn.Z, a.Z)) or a
                        mx = mx and Vector3.new(math.max(mx.X, b.X), math.max(mx.Y, b.Y), math.max(mx.Z, b.Z)) or b
                    end
                end
                if mn then box = {cf = CFrame.new((mn + mx) / 2), half = (mx - mn) / 2} end
            end
        end)
        return box
    end

    -- arena do boss pelo caminho (ex.: Workspace.Ruins.Toyland.BossFightPlatform)
    function Bo.arena(key)
        local C = Bo.cfg[key]
        if not C then return nil end
        local cache = Bo.boxes[key]
        if cache and os.clock() - cache.at < 3 and cache.obj and cache.obj.Parent then
            return cache.box
        end
        local obj = Workspace
        for _, name in ipairs(C.arena) do
            obj = obj and obj:FindFirstChild(name)
        end
        local box = obj and boxOf(obj)
        Bo.boxes[key] = {at = os.clock(), obj = obj, box = box}
        if box then C.arenaCenter = box.cf.Position end -- lembra onde fica
        return box
    end

    function Bo.insideBox(box, pos, inset)
        if not box then return true end
        local lp = box.cf:PointToObjectSpace(pos)
        local hx, hz = box.half.X - (inset or 0), box.half.Z - (inset or 0)
        return math.abs(lp.X) <= hx and math.abs(lp.Z) <= hz
            and lp.Y >= -box.half.Y - 6 and lp.Y <= box.half.Y + 60
    end

    function Bo.clampBox(box, pos, inset)
        if not box then return pos end
        local lp = box.cf:PointToObjectSpace(pos)
        local hx = math.max(box.half.X - (inset or 0), 0.5)
        local hz = math.max(box.half.Z - (inset or 0), 0.5)
        local c = box.cf:PointToWorldSpace(Vector3.new(math.clamp(lp.X, -hx, hx), lp.Y, math.clamp(lp.Z, -hz, hz)))
        return Vector3.new(c.X, pos.Y, c.Z)
    end

    -- usados pelo desvio: arena do boss que esta sendo atacado agora
    function Bo.useArena() return Bo.curBox ~= nil end
    function Bo.inside(pos, inset) return Bo.insideBox(Bo.curBox, pos, inset) end
    function Bo.clamp(pos, inset) return Bo.clampBox(Bo.curBox, pos, inset) end

    ----------------------------------------------------------------
    -- ALVOS
    ----------------------------------------------------------------
    -- boss vivo mais perto (dentro da arena DELE, se a opcao do boss estiver ligada)
    function Bo.pick(root)
        local best, bestD, bestKey
        for obj, key in pairs(Bo.found) do
            local C = Bo.cfg[key]
            if obj.Parent and C and C.on and isAlive(obj) then
                local p = getMobPos(obj)
                local box = C.arenaOnly and Bo.arena(key) or nil
                if p and Bo.insideBox(box, p, -12) then
                    local d = (p - root.Position).Magnitude
                    if not bestD or d < bestD then best, bestD, bestKey = obj, d, key end
                end
            end
        end
        return best, bestKey
    end

    -- minion (so do Nutcracker): perto de voce e dentro da arena do Nutcracker
    function Bo.pickMinion(root)
        local C = Bo.cfg.Nutcracker
        if not C.on or not C.minionsFirst then return nil end
        local box = C.arenaOnly and Bo.arena("Nutcracker") or nil
        -- direto da pasta do boss: Workspace.NutcrackerBoss.GreenNutcracker
        local nb = Workspace:FindFirstChild("NutcrackerBoss")
        if nb then
            for _, c in ipairs(nb:GetChildren()) do
                if Bo.minionOf(c) then Bo.minions[c] = true end
            end
        end
        pcall(function()
            local p = OverlapParams.new()
            p.FilterType = Enum.RaycastFilterType.Exclude
            p.FilterDescendantsInstances = {player.Character}
            for _, part in ipairs(Workspace:GetPartBoundsInRadius(root.Position, C.minionRange, p)) do
                local o = part
                for _ = 1, 4 do
                    if not o or o == Workspace then break end
                    if Bo.minionOf(o) then
                        Bo.minions[o] = true
                        break
                    end
                    o = o.Parent
                end
            end
        end)
        local best, bestD
        for obj in pairs(Bo.minions) do
            if obj.Parent and isAlive(obj) then
                local p = getMobPos(obj)
                if p then
                    local d = (p - root.Position).Magnitude
                    if d <= C.minionRange and (not bestD or d < bestD) and Bo.insideBox(box, p, -6) then
                        best, bestD = obj, d
                    end
                end
            else
                Bo.minions[obj] = nil
            end
        end
        return best
    end

    function Bo.release()
        Bo.curBox = nil
        pcall(Move.holdRelease)
        pcall(stopMoving)
        pcall(function()
            player.Character:FindFirstChildOfClass("Humanoid").AutoRotate = true
        end)
        if Bo.oldWeapon then
            weaponMode = Bo.oldWeapon
            Bo.oldWeapon = nil
        end
    end

    local function status(t)
        if Bo.status then Bo.status.Text = t end
    end

    -- vai ate um lugar: pelo portal se for outra area, pela rota se estiver longe
    local function goTo(humanoid, root, pos, label)
        local area = Tree.areaAt and Tree.areaAt(pos) or nil
        local here = Tree.currentArea and Tree.currentArea(root) or nil
        if area and here and area ~= here then
            local spot = Tree.portalFor(root, area)
            if spot then
                Tree.usePortal(humanoid, root, spot, 9999, label)
                return
            end
        end
        if (pos - root.Position).Magnitude > 40 then
            setSprint(true)
            pcall(requestStreamAt, pos)
            followPath(humanoid, root, pos)
        else
            setSprint(false)
            waypoints = nil
            humanoid:MoveTo(pos)
        end
    end

    ----------------------------------------------------------------
    -- LOOP
    ----------------------------------------------------------------
    function Bo.step()
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not humanoid or not root or humanoid.Health <= 0 then
            Move.holdRelease()
            status("Aguardando personagem...")
            return
        end
        if os.clock() < Tree.portalWait then
            status("Atravessando o portal...")
            return
        end
        if not Tree.portalArrived then
            Tree.portalArrived = true
            pcall(Tree.afterPortal, root)
            return
        end

        local boss, key = Bo.pick(root)
        local minion = nil
        if key == "Nutcracker" or not boss then
            minion = Bo.pickMinion(root)
            if minion then key = "Nutcracker" end
        end
        local target = minion or boss

        -- SEM ALVO: vai para a arena do primeiro boss ligado e espera la
        if not target then
            Move.holdRelease()
            Bo.curBox = nil
            local wantKey
            for _, k in ipairs(Bo.order) do
                if Bo.cfg[k].on then wantKey = k; break end
            end
            if not wantKey then
                status("Nenhum boss ligado")
                return
            end
            local C = Bo.cfg[wantKey]
            local box = Bo.arena(wantKey)
            local spot = (box and box.cf.Position) or C.arenaCenter or Bo.lastSeen[wantKey]
            if box and Bo.insideBox(box, root.Position, 0) then
                setSprint(false)
                status("Na arena do " .. C.label .. "\nEsperando o boss aparecer...")
            elseif spot then
                goTo(humanoid, root, box and Bo.clampBox(box, root.Position, 8) or spot, C.label)
                status(string.format("Indo para a arena do %s\n(%s) %.0f studs", C.label,
                    table.concat(C.arena, "."), (spot - root.Position).Magnitude))
            else
                -- arena ainda nao carregou: vai para as ruinas pelo portal
                local here = Tree.currentArea and Tree.currentArea(root)
                local portal = here ~= C.area and Tree.portalFor(root, C.area) or nil
                if portal then
                    Tree.usePortal(humanoid, root, portal, 9999, C.label)
                    status("Indo para " .. C.area .. " (arena do " .. C.label .. ")")
                else
                    status("Arena do " .. C.label .. " não carregada\n(" .. table.concat(C.arena, ".") .. ")")
                end
            end
            return
        end

        local C = Bo.cfg[key]
        local box = C.arenaOnly and Bo.arena(key) or nil
        Bo.curBox = box

        -- fora da arena DESTE boss: volta antes de qualquer coisa
        if box and not Bo.insideBox(box, root.Position, 0) then
            Move.holdRelease()
            local back = Bo.clampBox(box, root.Position, 6)
            goTo(humanoid, root, back, C.label)
            status(string.format("Fora da arena do %s\nVoltando para dentro (%.0f studs)", C.label,
                (back - root.Position).Magnitude))
            return
        end

        local pos = getMobPos(target)
        if not minion then Bo.lastSeen[key] = pos end
        Move.aim.autoTarget = target -- camera atras do personagem olhando pro alvo
        Move.aim.autoAt = os.clock()

        -- arma DESTE boss
        weaponMode = C.weapon
        local tool, equipped = ensureSword(character, humanoid)
        local magic = C.weapon == "scepter"

        local flat = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
        local edge = math.max(flat.Magnitude - Tree.radius(target), 0)
        local want = magic and C.distMagic or C.distSword

        -- MOVIMENTO
        if os.clock() < (CFG.BDodge.dodgeUntil or 0) then
            -- desviando de um ataque: o desvio comanda o movimento
        elseif edge > want + 25 then
            setSprint(true)
            followPath(humanoid, root, box and Bo.clampBox(box, pos, 4) or pos)
        else
            setSprint(false)
            waypoints = nil
            local away = flat.Magnitude > 0.1 and flat.Unit or Vector3.xAxis
            local goal
            if C.orbit then
                if os.clock() - Bo.sideAt > C.sideTime then
                    Bo.sideAt = os.clock()
                    Bo.side = -Bo.side
                end
                local tangent = Vector3.new(-away.Z, 0, away.X) * Bo.side
                goal = root.Position + tangent * 6 + away * math.clamp(want - edge, -6, 6)
            else
                goal = root.Position + away * math.clamp(want - edge, -6, 6)
            end
            if box then goal = Bo.clampBox(box, goal, 4) end -- nunca sai da arena girando
            humanoid:MoveTo(goal)
        end

        -- ATAQUE
        local head = Move.headOf(target) -- sempre a cabeca (boss e minion)
        local what = "andando"
        if not equipped then
            what = "equipando " .. (magic and "cetro" or "espada")
            Move.holdRelease()
        elseif magic then
            if edge <= CFG.MAGIC_RANGE then
                local _, why = Move.holdFire(target, head)
                what = why
            else
                Move.holdRelease()
                what = "chegando no alcance da magia"
            end
        else
            Move.holdRelease()
            local cd = math.max(CFG.ATTACK_DELAY, Equip.cooldown or 0.5)
            if edge <= want + 3 and os.clock() - Bo.lastHit >= cd then
                local ok, why = Move.clickMob(target, head)
                if ok then Bo.lastHit = os.clock() end
                what = why or "golpe"
            else
                what = "chegando perto"
            end
        end

        status(string.format("[%s] %s: %s (%.0f studs)\n%s | %s", C.label, minion and "Minion" or "Boss",
            target.Name, edge, tool and tool.Name or (magic and "cetro" or "espada"), tostring(what)))
    end

    task.spawn(function()
        while not unloaded do
            if Bo.on then pcall(Bo.scan) end
            task.wait(1.5)
        end
    end)
    task.spawn(function()
        local wasOn = false
        while not unloaded do
            if Bo.on then
                if not wasOn then
                    Bo.oldWeapon = weaponMode
                    wasOn = true
                end
                local ok, err = pcall(Bo.step)
                if not ok then warn("[HUB] Auto Boss: " .. tostring(err)) end
            elseif wasOn then
                wasOn = false
                Bo.release()
            end
            task.wait(0.05)
        end
    end)
end)

-- ===== DESVIO DOS ATAQUES DO BOSS (detecta, desvia, relata e aprende) =====
-- Vigia pecas novas que aparecem perto (efeitos/projeteis), mede a velocidade
-- de cada uma e preve se vai passar em voce. Se for, anda para o lado antes.
-- Quando voce toma ragdoll, ve o que estava perto naquele momento e aprende
-- que aquele tipo de efeito e perigoso (e aumenta a margem de seguranca).
stage("8d Desvio do boss", function()
    local D = CFG.BDodge
    local Http = game:GetService("HttpService")
    local RunService = game:GetService("RunService")
    D.tracked = {}      -- [part] = {sig, pos, vel, born, minDist, threat, dodged, fromBoss}
    D.count = 0
    D.stats = {seen = 0, threats = 0, dodges = 0, hits = 0, hitsNoObj = 0, streak = 0}
    D.reportLines = {}
    D.dodgeUntil = 0
    D.lastHit = 0

    -- aprendizado salvo
    pcall(function()
        if isfile and readfile and isfile(D.file) then
            local data = Http:JSONDecode(readfile(D.file))
            if type(data) == "table" then
                D.sigs = type(data.sigs) == "table" and data.sigs or {}
                D.margin = tonumber(data.margin) or D.margin
                D.lead = tonumber(data.lead) or D.lead
                D.dashSpeed = tonumber(data.dashSpeed) or D.dashSpeed
                D.emergency = tonumber(data.emergency) or D.emergency
            end
        end
    end)

    function D.save()
        if not writefile then return end
        pcall(function()
            writefile(D.file, Http:JSONEncode({sigs = D.sigs, margin = D.margin, lead = D.lead,
                dashSpeed = D.dashSpeed, emergency = D.emergency}))
        end)
    end

    function D.report(text)
        local line = os.date("%H:%M:%S") .. "  " .. text
        table.insert(D.reportLines, line)
        if #D.reportLines > 300 then table.remove(D.reportLines, 1) end
        log("[DESVIO] " .. text)
    end

    function D.reportText()
        local st = D.stats
        local out = {
            "RX HUB - RELATORIO DE DESVIO DO BOSS",
            string.format("Objetos vistos: %d | Ameacas: %d | Desvios: %d | Ragdolls: %d (sem objeto: %d)",
                st.seen, st.threats, st.dodges, st.hits, st.hitsNoObj),
            string.format("Margem aprendida: %.1f studs | Antecedencia: %.2f s | Dash: %d | Emergencia abaixo de %.2f s",
                D.margin, D.lead, D.dashSpeed, D.emergency),
            "",
            "TIPOS APRENDIDOS (perigo | acertos | perto | vistos | assinatura):",
        }
        local list = {}
        for sig, s in pairs(D.sigs) do
            table.insert(list, {sig = sig, s = s, danger = D.danger(sig)})
        end
        table.sort(list, function(a, b) return a.danger > b.danger end)
        for i = 1, math.min(#list, 40) do
            local e = list[i]
            table.insert(out, string.format("  %3d%% | %d | %d | %d | %s",
                math.floor(e.danger * 100), e.s.hits or 0, e.s.near or 0, e.s.seen or 0, e.sig))
        end
        table.insert(out, "")
        table.insert(out, "EVENTOS:")
        for _, l in ipairs(D.reportLines) do table.insert(out, l) end
        return table.concat(out, "\n")
    end

    -- perigo de 0 a 1 para cada tipo de objeto
    function D.danger(sig)
        local known = D.KNOWN[(sig:match("^([^|]+)"))]
        if known then return 1 end
        local s = D.sigs[sig]
        if not s then return 0.35 end -- desconhecido: desconfia um pouco
        return ((s.hits or 0) * 3 + 0.5) / ((s.near or 0) + (s.hits or 0) * 3 + 2)
    end

    local function signature(part)
        local parent = part.Parent
        return part.Name .. "|" .. part.ClassName .. "|" .. (parent and parent.Name or "?")
    end

    local function rootPart()
        local c = player.Character
        return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
    end

    local function bossPos()
        local Bo = CFG.Boss
        for obj in pairs(Bo.found or {}) do
            if obj.Parent then
                local p = getMobPos(obj)
                if p then return p, obj end
            end
        end
        return nil
    end

    local function active()
        return D.on and (CFG.Boss.on or D.manual)
    end

    -- peca nova no mapa
    local function onAdded(part)
        if not active() or D.count >= 200 or not part:IsA("BasePart") then return end
        local root = rootPart()
        if not root or part:IsDescendantOf(player.Character) or part == Workspace.Terrain then return end
        local pos = part.Position
        local dist = (pos - root.Position).Magnitude
        if dist > D.watchRadius then return end
        if dist < 3.5 and not D.KNOWN[part.Name] then return end -- tiro seu saindo
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character and part:IsDescendantOf(plr.Character) then return end
        end
        if routeFolder and part:IsDescendantOf(routeFolder) then return end
        if part:IsDescendantOf(Workspace.CurrentCamera) then return end
        local known = D.KNOWN[part.Name]
        if not known then
            if D.IGNORE_NAMES[part.Name] then return end
            local par = part.Parent
            if par and (D.IGNORE_PARENTS[par.Name] or Tree.kindByKey[Tree.normName(par.Name)]) then
                return -- viewmodel, minerio/arvore carregando etc.
            end
            if CFG.Boss.isMinionName and CFG.Boss.isMinionName(part) then return end
        end
        if not known then -- parte de um minion (GreenNutcracker) andando: nao e ataque
            local o = part.Parent
            for _ = 1, 5 do
                if not o or o == Workspace then break end
                if CFG.Boss.isMinionName and CFG.Boss.isMinionName(o) then return end
                o = o.Parent
            end
        end
        local bp, bossObj = bossPos()
        -- corpo do boss (mesma montagem fisica dele) nao e ataque
        if bossObj and part:IsDescendantOf(bossObj) then
            local body = false
            pcall(function()
                local bossRoot = bossObj:IsA("Model") and (bossObj.PrimaryPart
                    or bossObj:FindFirstChild("HumanoidRootPart")) or bossObj
                body = bossRoot and part.AssemblyRootPart == bossRoot.AssemblyRootPart
            end)
            if body then return end
        end
        local sig = signature(part)
        local s = D.sigs[sig]
        if not s then
            s = {seen = 0, near = 0, hits = 0}
            D.sigs[sig] = s
        end
        s.seen += 1
        D.stats.seen += 1
        D.tracked[part] = {
            sig = sig, pos = pos, vel = Vector3.zero, born = os.clock(), last = os.clock(),
            minDist = dist, size = part.Size.Magnitude / 2,
            fromBoss = known ~= nil or (bp and (pos - bp).Magnitude <= 45) or false,
            kind = known and known.kind or "proj", part = part,
        }
        D.count += 1
    end

    -- desvio: passo normal (MoveTo) ou DASH (velocidade direto no personagem)
    -- quando nao da tempo de andar
    local function dodge(t, root, humanoid, dir, need, urgent, why)
        local now = os.clock()
        if not urgent and now < D.dodgeUntil then return end
        dir = Vector3.new(dir.X, 0, dir.Z)
        if dir.Magnitude < 0.05 then dir = Vector3.xAxis end
        dir = dir.Unit
        local dist = math.max(need or D.dodgeDist, D.dodgeDist)
        local Bo = CFG.Boss
        if Bo.useArena and Bo.useArena() then
            -- escolhe a direcao que desvia sem sair da arena (para o lado, o outro lado, ou de lado)
            local perp = Vector3.new(-dir.Z, 0, dir.X)
            local best, bestLen
            for _, c in ipairs({dir, -dir, perp, -perp}) do
                local dest = Bo.clamp(root.Position + c * dist, 3)
                local len = (dest - root.Position).Magnitude
                if len >= dist * 0.7 then best, bestLen = c, len; break end
                if not bestLen or len > bestLen then best, bestLen = c, len end
            end
            dir = best
            dist = math.max(bestLen, 2)
        end
        humanoid:MoveTo(root.Position + dir * dist)
        if urgent then
            D.dashDir = dir
            D.dashUntil = now + math.clamp(dist / D.dashSpeed, 0.12, 0.5)
            if D.jump then humanoid.Jump = true end
        elseif D.jump and t.pos.Y < root.Position.Y + 1 then
            humanoid.Jump = true
        end
        D.dodgeUntil = math.max(D.dodgeUntil, now + (urgent and math.max(D.dodgeTime, D.dashUntil - now + 0.1) or D.dodgeTime))
        t.dodged = true
        t.dodgedAt = now
        D.stats.dodges += 1
        if urgent then D.stats.dashes = (D.stats.dashes or 0) + 1 end
        D.report(string.format("%s de %s (%s)", urgent and "DASH" or "DESVIO", t.sig, why))
    end

    -- todo frame: mede velocidade, preve a passagem e decide desviar
    function D.step(dt)
        if not active() then
            if D.count > 0 then D.tracked = {}; D.count = 0 end
            return
        end
        local root, humanoid = rootPart()
        if not root or not humanoid or humanoid.Health <= 0 then return end
        local now = os.clock()
        local me = root.Position
        if now < (D.dashUntil or 0) and D.dashDir then
            local v = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(D.dashDir.X * D.dashSpeed, v.Y, D.dashDir.Z * D.dashSpeed)
        end
        for part, t in pairs(D.tracked) do
            local alive = part.Parent ~= nil
            if alive then
                local p = part.Position
                local dtt = now - t.last
                if dtt > 0 then
                    local v = (p - t.pos) / dtt
                    t.vel = t.vel:Lerp(v, 0.5)
                end
                t.pos, t.last = p, now
                local d = (p - me).Magnitude
                if d < t.minDist then t.minDist = d end
            end
            local hitR = t.size + D.margin
            -- fim da vida do registro: passou perto e nao derrubou = aprende que e menos perigoso
            if not alive or now - t.born > 4 then
                if t.minDist <= hitR + 4 and now - D.lastHit > 1.2 then
                    local s = D.sigs[t.sig]
                    if s then s.near += 1 end
                    if t.dodged then
                        D.stats.streak += 1
                        if D.stats.streak >= 6 then
                            D.stats.streak = 0
                            D.margin = math.max(D.MIN_MARGIN, D.margin - 0.2)
                        end
                    end
                end
                D.tracked[part] = nil
                D.count -= 1
            else
                local part = t.part
                local danger = D.danger(t.sig)
                local again = not t.dodged or (now - (t.dodgedAt or 0) > 0.25)
                if t.kind == "zone" and again then
                    -- marca no chao / explosao: sai do raio dela agora
                    local flat = Vector3.new(me.X - t.pos.X, 0, me.Z - t.pos.Z)
                    local r = math.max(part.Size.X, part.Size.Z) / 2 + D.margin
                    if flat.Magnitude < r then
                        if not t.threat then t.threat = true; D.stats.threats += 1 end
                        dodge(t, root, humanoid, flat.Magnitude > 0.1 and flat or Vector3.new(math.random() - 0.5, 0, math.random() - 0.5),
                            r - flat.Magnitude + 3, true, "dentro da área")
                    end
                elseif t.kind == "lane" and again then
                    -- faixa do avanco: sai pela lateral mais curta
                    local lp = part.CFrame:PointToObjectSpace(me)
                    local hx, hz = part.Size.X / 2 + D.margin, part.Size.Z / 2 + D.margin
                    if math.abs(lp.X) < hx and math.abs(lp.Z) < hz then
                        if not t.threat then t.threat = true; D.stats.threats += 1 end
                        local dir, need
                        if part.Size.X <= part.Size.Z then
                            local sgn = lp.X >= 0 and 1 or -1
                            dir, need = part.CFrame.RightVector * sgn, hx - math.abs(lp.X) + 3
                        else
                            local sgn = lp.Z >= 0 and 1 or -1
                            dir, need = part.CFrame.LookVector * -sgn, hz - math.abs(lp.Z) + 3
                        end
                        dodge(t, root, humanoid, dir, need, true, "dentro da faixa do avanço")
                    end
                elseif (t.fromBoss or danger >= 0.3) and again then
                    local speed = t.vel.Magnitude
                    local rel = me - t.pos
                    if speed > 4 then
                        local tc = rel:Dot(t.vel) / (speed * speed) -- tempo ate o ponto mais perto
                        if tc > 0 and tc < D.lead then
                            local closest = (rel - t.vel * tc).Magnitude
                            if closest < hitR then
                                if not t.threat then t.threat = true; D.stats.threats += 1 end
                                local v = t.vel / speed
                                local side = rel - v * rel:Dot(v)
                                if Vector3.new(side.X, 0, side.Z).Magnitude < 0.5 then
                                    side = Vector3.new(-v.Z, 0, v.X) * (math.random() < 0.5 and -1 or 1)
                                end
                                -- pouco tempo (ou ataque conhecido) = dash
                                local urgent = tc < D.emergency or D.KNOWN[part.Name] ~= nil
                                dodge(t, root, humanoid, side, hitR - closest + 4, urgent,
                                    string.format("chega em %.2fs", tc))
                            end
                        end
                    elseif rel.Magnitude < hitR and danger >= 0.45 then
                        if not t.threat then t.threat = true; D.stats.threats += 1 end
                        dodge(t, root, humanoid, Vector3.new(rel.X, 0, rel.Z), hitR - rel.Magnitude + 3, true, "área no chão")
                    end
                end
            end
        end
    end

    -- ragdoll = levou o golpe: aprende com o que estava perto
    function D.onHit()
        local now = os.clock()
        if now - D.lastHit < 1.5 then return end
        D.lastHit = now
        D.stats.hits += 1
        D.stats.streak = 0
        local root = rootPart()
        local culprits = {}
        for _, t in pairs(D.tracked) do
            if now - t.born < 3 and t.minDist <= t.size + D.margin + 8 then
                table.insert(culprits, t)
            end
        end
        if #culprits == 0 then
            D.stats.hitsNoObj += 1
            -- nao viu nada vindo: olha mais longe e com mais antecedencia
            D.lead = math.min(D.MAX_LEAD, D.lead + 0.1)
            D.watchRadius = math.min(250, D.watchRadius + 10)
            D.report("RAGDOLL sem objeto detectado -> aumentou antecedência para "
                .. string.format("%.2fs", D.lead))
        else
            table.sort(culprits, function(a, b) return a.minDist < b.minDist end)
            for i = 1, math.min(#culprits, 3) do
                local t = culprits[i]
                local s = D.sigs[t.sig]
                if s then s.hits += 1 end
                D.report(string.format("RAGDOLL por %s (passou a %.1f studs, %s)", t.sig, t.minDist,
                    t.dodged and "desviou tarde" or "não desviou"))
            end
            -- levou mesmo assim: margem maior, reage antes e o dash fica mais rapido
            D.margin = math.min(D.MAX_MARGIN, D.margin + 0.6)
            D.lead = math.min(D.MAX_LEAD, D.lead + 0.05)
            D.dashSpeed = math.min(D.MAX_DASH, D.dashSpeed + 12)
            D.emergency = math.min(1.2, D.emergency + 0.08)
            D.report(string.format("aprendeu: dash %d, emergência abaixo de %.2fs, margem %.1f",
                D.dashSpeed, D.emergency, D.margin))
        end
        D.save()
    end

    local RAGDOLL = {
        [Enum.HumanoidStateType.Physics] = true,
        [Enum.HumanoidStateType.Ragdoll] = true,
        [Enum.HumanoidStateType.FallingDown] = true,
        [Enum.HumanoidStateType.PlatformStanding] = true,
    }
    local function watchChar(char)
        local hum = char:WaitForChild("Humanoid", 10)
        if not hum then return end
        connect(hum.StateChanged, function(_, new)
            if RAGDOLL[new] and active() then pcall(D.onHit) end
        end)
        connect(hum:GetPropertyChangedSignal("PlatformStand"), function()
            if hum.PlatformStand and active() then pcall(D.onHit) end
        end)
    end
    if player.Character then task.spawn(watchChar, player.Character) end
    connect(player.CharacterAdded, function(c) task.spawn(watchChar, c) end)

    connect(Workspace.DescendantAdded, function(obj)
        if D.on and (CFG.Boss.on or D.manual) and D.count < 200 then pcall(onAdded, obj) end
    end)
    connect(RunService.Heartbeat, function(dt)
        local ok, err = pcall(D.step, dt)
        if not ok and os.clock() - (D.errAt or 0) > 5 then
            D.errAt = os.clock()
            warn("[HUB] Desvio: " .. tostring(err))
        end
    end)

    -- salva o aprendizado de tempos em tempos e atualiza o painel
    task.spawn(function()
        local t = 0
        while not unloaded do
            task.wait(1)
            t += 1
            if D.panel then
                local st = D.stats
                D.panel.Text = string.format(
                    "Vistos: %d | Ameaças: %d | Desvios: %d (dash: %d) | Ragdolls: %d\nMargem: %.1f | Antecedência: %.2fs | Dash: %d | Seguindo: %d",
                    st.seen, st.threats, st.dodges, st.dashes or 0, st.hits, D.margin, D.lead, D.dashSpeed, D.count)
            end
            if t % 30 == 0 and active() then D.save() end
        end
    end)
end)

-- ===== WEATHER: le o clima e troca de servidor ate achar o procurado =====
stage("8e Weather", function()
    local W = CFG.Weather
    local Http = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    W.lastEvent = nil
    W.lastEventFrom = nil

    function W.saveState()
        if not writefile then return end
        pcall(function()
            writefile(W.file, Http:JSONEncode({
                hunting = W.hunting, target = W.target, waitTime = W.waitTime, url = W.url,
                visited = W.visited, history = W.history,
            }))
        end)
    end

    local KEYS = {"weather", "clima", "climate"}
    local function isKey(name)
        local n = name:lower()
        for _, k in ipairs(KEYS) do
            if n:find(k, 1, true) then return true end
        end
        return false
    end

    -- eventos do servidor com "weather" no nome: guarda o ultimo texto recebido
    pcall(function()
        for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
            if r:IsA("RemoteEvent") and isKey(r.Name) then
                connect(r.OnClientEvent, function(...)
                    for _, a in ipairs({...}) do
                        if type(a) == "string" then
                            W.lastEvent, W.lastEventFrom = a, r.Name
                            break
                        elseif type(a) == "table" then
                            for k, v in pairs(a) do
                                if type(v) == "string" and (isKey(tostring(k)) or k == "Name" or k == "name") then
                                    W.lastEvent, W.lastEventFrom = v, r.Name
                                end
                            end
                        end
                    end
                end)
            end
        end
    end)

    local function roots()
        return {Workspace, game:GetService("Lighting"), game:GetService("ReplicatedStorage")}
    end

    -- todos os lugares que parecem guardar o clima: {caminho, valor}
    -- (leve: Workspace so ate 2 niveis; Lighting e ReplicatedStorage limitados; cache de 4s)
    local function scanInto(list, inst, depth, budget)
        if budget.n <= 0 then return end
        pcall(function()
            for k, v in pairs(inst:GetAttributes()) do
                if isKey(k) then table.insert(list, {inst:GetFullName() .. " @" .. k, tostring(v)}) end
            end
        end)
        if depth <= 0 then return end
        for _, d in ipairs(inst:GetChildren()) do
            budget.n -= 1
            if budget.n <= 0 then return end
            if d:IsA("ValueBase") and (isKey(d.Name) or isKey(inst.Name)) then
                table.insert(list, {d:GetFullName(), tostring(d.Value)})
            end
            if not d:IsA("BasePart") and not d:IsA("Model") then
                scanInto(list, d, depth - 1, budget)
            elseif isKey(d.Name) then
                scanInto(list, d, 1, budget)
            end
        end
    end

    -- o jogo mostra o clima no topo da tela: PlayerGui.AboveTopStrip.Stats.Frame.Weather
    function W.fromHud()
        local pg = player:FindFirstChildOfClass("PlayerGui")
        local strip = pg and pg:FindFirstChild("AboveTopStrip")
        local stats = strip and strip:FindFirstChild("Stats")
        if not stats then return nil end
        for _, f in ipairs(stats:GetChildren()) do
            local lbl = f:FindFirstChild("Weather")
            if lbl and lbl:IsA("TextLabel") and lbl.Text ~= "" then
                return lbl.Text, lbl:GetFullName()
            end
        end
        return nil
    end

    function W.candidates()
        if W.cache and os.clock() - W.cacheAt < 4 then
            return W.cache
        end
        local list = {}
        local hud, hudPath = W.fromHud()
        if hud then table.insert(list, {hudPath, hud}) end
        scanInto(list, Workspace, 2, {n = 3000})
        scanInto(list, game:GetService("Lighting"), 4, {n = 1500})
        scanInto(list, game:GetService("ReplicatedStorage"), 4, {n = 4000})
        if W.lastEvent then
            table.insert(list, {"evento " .. tostring(W.lastEventFrom), W.lastEvent})
        end
        W.cache, W.cacheAt = list, os.clock()
        return list
    end

    -- objeto visual com o nome do clima no mapa/ceu (ex.: "Aurora" no Lighting)
    function W.visual(target)
        local t = target:lower()
        for _, root in ipairs({Workspace, game:GetService("Lighting"), Workspace.CurrentCamera}) do
            for _, c in ipairs(root:GetChildren()) do
                if c.Name:lower():find(t, 1, true) then return c:GetFullName() end
            end
        end
        local wf = Workspace:FindFirstChild("Weather") or game:GetService("Lighting"):FindFirstChild("Weather")
        if wf then
            for _, c in ipairs(wf:GetDescendants()) do
                if c.Name:lower():find(t, 1, true) then return c:GetFullName() end
            end
        end
        return nil
    end

    -- clima atual (texto) e se bate com o procurado
    function W.current()
        local hud, hudPath = W.fromHud()
        if hud then return hud, hudPath end
        local cands = W.candidates()
        -- prefere texto (StringValue/atributo de texto)
        for _, c in ipairs(cands) do
            if c[2] ~= "" and not tonumber(c[2]) and c[2] ~= "true" and c[2] ~= "false" then
                return c[2], c[1]
            end
        end
        return nil
    end

    function W.matches()
        local t = W.target:lower()
        local hud, hudPath = W.fromHud()
        if hud and hud:lower():find(t, 1, true) then return true, hudPath .. " = " .. hud end
        for _, c in ipairs(W.candidates()) do
            if c[2]:lower():find(t, 1, true) then return true, c[1] .. " = " .. c[2] end
        end
        local vis = W.visual(W.target)
        if vis then return true, "objeto " .. vis end
        return false
    end

    function W.report()
        local lines = {"CLIMA - RELATORIO (" .. game.JobId:sub(1, 8) .. ")"}
        local cands = W.candidates()
        if #cands == 0 then
            table.insert(lines, "Nenhum valor/atributo com weather/clima no nome.")
        end
        for i, c in ipairs(cands) do
            if i > 25 then break end
            table.insert(lines, c[1] .. " = " .. c[2])
        end
        local vis = W.visual(W.target)
        table.insert(lines, "Objeto '" .. W.target .. "' no mapa/céu: " .. (vis or "não"))
        return table.concat(lines, "\n")
    end

    ----------------------------------------------------------------
    -- LER OUTROS SERVIDORES (pelo proprio jogo)
    -- O Above tem uma lista de hubs grandes (aba Showrooms -> Hubs):
    -- RequestLargeHubs (pedido) -> LargeHubsState (resposta). Tambem escuta
    -- ServerEventUpdate / NewsFeed / Announcement / NotificationFeed.
    -- Tudo que chegar e salvo; servidores com JobId viram uma lista com ENTRAR,
    -- e o clima aparece se o jogo mandar junto.
    ----------------------------------------------------------------
    W.remote = {payloads = {}, servers = {}, lastAt = 0}
    local WATCH = {"LargeHubsState", "ServerEventUpdate", "NewsFeed", "Announcement",
        "NotificationFeed", "IslandsData", "ShowroomsState"}
    local UUID = "%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x"
    local WEATHER_WORDS = {"weather", "clima", "aurora", "rain", "storm", "snow", "fog", "clear",
        "thunder", "blizzard", "sunny", "cloud", "wind"}

    -- transforma qualquer coisa em texto legivel (tabelas com profundidade limitada)
    local function dump(v, depth, seen)
        depth = depth or 0
        seen = seen or {}
        local t = typeof(v)
        if t == "table" then
            if seen[v] then return "{...}" end
            if depth > 6 then return "{...}" end
            seen[v] = true
            local parts, n = {}, 0
            for k, x in pairs(v) do
                n += 1
                if n > 60 then table.insert(parts, "..."); break end
                table.insert(parts, tostring(k) .. "=" .. dump(x, depth + 1, seen))
            end
            return "{" .. table.concat(parts, ", ") .. "}"
        elseif t == "string" then
            return string.format("%q", #v > 200 and (v:sub(1, 200) .. "...") or v)
        elseif t == "Instance" then
            return "<" .. v:GetFullName() .. ">"
        end
        return tostring(v)
    end

    -- procura entradas de servidor (tabela com um JobId dentro)
    local function findServers(v, out, depth, seen)
        depth = depth or 0
        seen = seen or {}
        if type(v) ~= "table" or depth > 6 or seen[v] then return end
        seen[v] = true
        local job, info = nil, {}
        for k, x in pairs(v) do
            if type(x) == "string" and x:match(UUID) then
                job = job or x:match(UUID)
            end
            if type(x) == "string" or type(x) == "number" or type(x) == "boolean" then
                info[tostring(k)] = x
            end
        end
        if job then
            local weather
            for k, x in pairs(info) do
                local kl = k:lower()
                if kl:find("weather", 1, true) or kl:find("clima", 1, true) then
                    weather = tostring(x)
                end
            end
            if not weather then
                for _, x in pairs(info) do
                    if type(x) == "string" then
                        local xl = x:lower()
                        for _, w in ipairs(WEATHER_WORDS) do
                            if w ~= "weather" and xl:find(w, 1, true) then weather = x break end
                        end
                    end
                    if weather then break end
                end
            end
            out[job] = {job = job, weather = weather, info = info, at = os.clock()}
        end
        for _, x in pairs(v) do
            if type(x) == "table" then findServers(x, out, depth + 1, seen) end
        end
    end

    W.remote.auto = true
    W.remote.interval = 15
    W.remote.hubs = {}       -- [chave] = hub atual (da ultima LargeHubsState)
    W.remote.empty = nil     -- texto do jogo quando nao tem hub ("No hubs are open right now.")
    W.remote.lastText = {}
    W.remote.updates = 0

    local function firstUUID(v, depth)
        depth = depth or 0
        if type(v) == "string" then return v:match(UUID) end
        if type(v) ~= "table" or depth > 4 then return nil end
        for _, x in pairs(v) do
            local u = firstUUID(x, depth + 1)
            if u then return u end
        end
        return nil
    end

    local function pick(t, names)
        for _, n in ipairs(names) do
            if t[n] ~= nil then return t[n] end
        end
        return nil
    end

    -- um hub da lista do jogo -> entrada da nossa lista
    local function hubEntry(h, i)
        local info = {}
        if type(h) == "table" then
            for k, x in pairs(h) do
                if type(x) ~= "table" then info[tostring(k)] = x end
            end
        else
            info.value = h
        end
        local job = firstUUID(h)
        local weather = type(h) == "table" and pick(h, {"weather", "Weather", "clima", "WeatherName", "weatherName"}) or nil
        if not weather then
            for _, x in pairs(info) do
                if type(x) == "string" then
                    local xl = x:lower()
                    for _, w in ipairs(WEATHER_WORDS) do
                        if w ~= "weather" and xl:find(w, 1, true) then weather = x break end
                    end
                end
                if weather then break end
            end
        end
        return {
            key = job or tostring(type(h) == "table" and pick(h, {"id", "Id", "hubId", "HubId", "code", "name", "Name"}) or i),
            job = job,
            weather = weather and tostring(weather) or nil,
            name = type(h) == "table" and pick(h, {"name", "Name", "title", "Title", "owner", "Owner"}) or nil,
            players = type(h) == "table" and pick(h, {"players", "Players", "playing", "count", "Count", "playerCount"}) or nil,
            max = type(h) == "table" and pick(h, {"max", "Max", "maxPlayers", "capacity", "Capacity"}) or nil,
            info = info, raw = dump(h), at = os.clock(), source = "LargeHubsState",
        }
    end

    local function onPayload(name, ...)
        local args = {...}
        local text = dump(args)
        W.remote.lastAt = os.clock()
        W.remote.lastAtText = os.date("%H:%M:%S")
        W.remote.updates += 1
        -- so guarda no relatorio quando mudou (antes repetia o mesmo pacote varias vezes)
        if W.remote.lastText[name] ~= text then
            W.remote.lastText[name] = text
            table.insert(W.remote.payloads, os.date("%H:%M:%S") .. "  " .. name .. "  " .. text)
            if #W.remote.payloads > 40 then table.remove(W.remote.payloads, 1) end
        end

        if name == "LargeHubsState" and type(args[1]) == "table" then
            local data = args[1]
            local list = data.hubs or data.Hubs or data.list or data
            local new, newKeys = {}, {}
            if type(list) == "table" then
                local i = 0
                for _, h in pairs(list) do
                    if type(h) == "table" then
                        i += 1
                        local e = hubEntry(h, i)
                        new[e.key] = e
                        if not W.remote.hubs[e.key] then table.insert(newKeys, e) end
                    end
                end
            end
            W.remote.hubs = new
            W.remote.empty = type(data.empty) == "string" and data.empty or nil
            -- hub novo com o clima procurado: avisa e manda no webhook
            local t = (W.target or ""):lower()
            for _, e in ipairs(newKeys) do
                if e.weather and t ~= "" and e.weather:lower():find(t, 1, true) then
                    pcall(function()
                        game:GetService("StarterGui"):SetCore("SendNotification",
                            {Title = "RX HUB", Text = W.target .. " em outro servidor! (aba WEATHER)", Duration = 12})
                    end)
                    if CFG.Hook.sendRemote then task.spawn(CFG.Hook.sendRemote, e) end
                end
            end
        else
            local found = {}
            findServers(args, found)
            for job, e in pairs(found) do
                e.key, e.source = job, name
                W.remote.servers[job] = e
            end
        end
        if W.refreshRemote then pcall(W.refreshRemote) end
    end

    -- todos os servidores conhecidos (hubs atuais + os vistos em outros avisos nos ultimos 10 min)
    function W.remoteList()
        local rows = {}
        for _, e in pairs(W.remote.hubs) do table.insert(rows, e) end
        for k, e in pairs(W.remote.servers) do
            if os.clock() - (e.at or 0) > 600 then
                W.remote.servers[k] = nil
            elseif not W.remote.hubs[k] then
                table.insert(rows, e)
            end
        end
        return rows
    end

    -- formatos do pedido: testa um por vez ate o servidor responder e guarda o que funcionou
    W.remote.variants = {
        {label = "()", args = {}},
        {label = "(\"refresh\")", args = {"refresh"}},
        {label = "(true)", args = {true}},
        {label = "(\"open\")", args = {"open"}},
        {label = "(\"list\")", args = {"list"}},
        {label = "({})", args = {{}}},
        {label = "(\"Hubs\")", args = {"Hubs"}},
        {label = "(\"get\")", args = {"get"}},
    }
    W.remote.vi = 1           -- formato atual
    W.remote.works = nil      -- formato que ja respondeu
    W.remote.sent = 0

    -- manda um pedido e espera a resposta; troca de formato se nao responder
    function W.remote.ask(wait)
        local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local r = folder and folder:FindFirstChild("RequestLargeHubs")
        if not r then return false end
        local v = W.remote.works or W.remote.variants[W.remote.vi]
        local before = W.remote.updates
        W.remote.sent += 1
        pcall(function() r:FireServer(table.unpack(v.args)) end)
        local t0 = os.clock()
        while W.remote.updates == before and os.clock() - t0 < (wait or 3) do task.wait(0.1) end
        if W.remote.updates ~= before then
            if not W.remote.works then
                W.remote.works = v
                log("[WEATHER] RequestLargeHubs respondeu com " .. v.label)
            end
            return true
        end
        if not W.remote.works then
            W.remote.vi = W.remote.vi % #W.remote.variants + 1
        end
        return false
    end

    -- recebe sozinho: pede a lista a cada X segundos
    task.spawn(function()
        task.wait(8)
        while not unloaded do
            local quick = false
            if W.remote.auto then
                local ok = W.remote.ask(3)
                -- ainda procurando o formato certo: tenta o proximo logo
                quick = not ok and not W.remote.works
            end
            task.wait(quick and 2 or math.max(5, W.remote.interval))
        end
    end)

    pcall(function()
        local folder = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 10)
        if not folder then return end
        for _, name in ipairs(WATCH) do
            local r = folder:FindFirstChild(name)
            if r and r:IsA("RemoteEvent") then
                connect(r.OnClientEvent, function(...)
                    pcall(onPayload, name, ...)
                end)
            end
        end
    end)

    -- pede a lista de hubs ao servidor (varios formatos, sem argumento primeiro)
    -- pede a lista agora (sem argumento: e o formato que o jogo responde)
    function W.requestHubs()
        for _ = 1, (W.remote.works and 1 or #W.remote.variants) do
            if W.remote.ask(3) then return true, "resposta recebida" end
        end
        return false, "sem resposta"
    end

    function W.remoteReport()
        local rows = W.remoteList()
        local lines = {"RX HUB - LEITURA DE OUTROS SERVIDORES",
            "Pedidos enviados: " .. W.remote.sent .. " | formato que respondeu: "
                .. (W.remote.works and W.remote.works.label or ("nenhum ainda (testando " .. W.remote.variants[W.remote.vi].label .. ")")),
            "Atualizações recebidas: " .. W.remote.updates .. " (última " .. tostring(W.remote.lastAtText or "-") .. ")",
            "Hubs abertos agora: " .. #rows .. (W.remote.empty and ("  (" .. W.remote.empty .. ")") or ""), ""}
        for _, e in ipairs(rows) do
            table.insert(lines, string.format("%s | clima: %s | jogadores: %s | JobId: %s | via %s",
                tostring(e.name or e.key), tostring(e.weather or "?"), tostring(e.players or "?"),
                tostring(e.job or "-"), e.source or "?"))
            if e.raw then table.insert(lines, "    " .. e.raw) end
        end
        -- a lista de hubs na tela do jogo (Showrooms -> Hubs), se ja tiver sido aberta
        pcall(function()
            local pg = player:FindFirstChildOfClass("PlayerGui")
            local hubs = pg and pg:FindFirstChild("AboveShowrooms", true)
            hubs = hubs and hubs:FindFirstChild("Hubs", true)
            if hubs then
                table.insert(lines, "")
                table.insert(lines, "TELA Showrooms > Hubs:")
                for _, d in ipairs(hubs:GetDescendants()) do
                    if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
                        table.insert(lines, "  " .. d:GetFullName():gsub("^.*Hubs%.", "") .. " = " .. d.Text)
                    end
                end
            end
        end)
        table.insert(lines, "")
        table.insert(lines, "DADOS RECEBIDOS (" .. #W.remote.payloads .. "):")
        for _, p in ipairs(W.remote.payloads) do table.insert(lines, p) end
        return table.concat(lines, "\n")
    end

    function W.refreshHistory()
        if not W.historyLabel then return end
        local lines = {"Servidores checados: " .. #W.history}
        for i = #W.history, math.max(1, #W.history - 7), -1 do
            local h = W.history[i]
            table.insert(lines, string.format("%s  %s  %s", h.t or "", (h.job or ""):sub(1, 8), h.weather or "?"))
        end
        W.historyLabel.Text = table.concat(lines, "\n")
    end

    local function setStatus(t)
        if W.statusLabel then W.statusLabel.Text = t end
    end

    -- lista de servidores publicos (pula cheios, o atual e os ja visitados)
    function W.pickServer()
        local visited = {}
        for _, id in ipairs(W.visited) do visited[id] = true end
        local cursor, options = nil, {}
        for _ = 1, 5 do
            local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100%s",
                game.PlaceId, math.random() < 0.5 and "Asc" or "Desc", cursor and ("&cursor=" .. cursor) or "")
            local ok, body = pcall(function() return game:HttpGet(url) end)
            if not ok then break end
            local ok2, data = pcall(function() return Http:JSONDecode(body) end)
            if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then break end
            for _, sv in ipairs(data.data) do
                if sv.id ~= game.JobId and not visited[sv.id]
                    and (tonumber(sv.playing) or 0) < (tonumber(sv.maxPlayers) or 0) - 1 then
                    table.insert(options, sv.id)
                end
            end
            if #options >= 15 or not data.nextPageCursor then break end
            cursor = data.nextPageCursor
        end
        if #options == 0 then return nil end
        return options[math.random(1, #options)]
    end

    -- o script volta sozinho no servidor novo
    local function queueSelf()
        return CFG.AutoExec.queue(true)
    end

    function W.hop(why)
        if W.hopping then return end
        W.hopping = true
        for attempt = 1, 6 do
            local id = W.pickServer()
            if not id then
                setStatus("Não achei servidor livre (tentativa " .. attempt .. "). Tentando de novo...")
                task.wait(5)
            else
                table.insert(W.visited, id)
                if #W.visited > 300 then table.remove(W.visited, 1) end
                W.saveState()
                local queued = queueSelf()
                setStatus("Trocando para o servidor " .. id:sub(1, 8) .. "..." ..
                    (queued and "" or "\n(sem link/RXHub.lua: o script não volta sozinho!)"))
                local ok = pcall(function()
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, id, player)
                end)
                task.wait(10) -- se ainda estiver aqui, o teleporte falhou
                if not ok then setStatus("Teleporte falhou, tentando outro...") end
            end
            if not W.hunting and why ~= "manual" then break end
        end
        W.hopping = false
    end

    local function found(where)
        if CFG.Hook.onWeatherFound then pcall(CFG.Hook.onWeatherFound, W.target) end
        W.hunting = false
        if W.toggle then W.toggle.set(false, true) end
        W.saveState()
        setStatus("ACHOU " .. W.target .. "!\n" .. where)
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification",
                {Title = "RX HUB", Text = W.target .. " encontrado neste servidor!", Duration = 15})
        end)
        pcall(function()
            local s = Instance.new("Sound")
            s.SoundId = "rbxassetid://9118823101"
            s.Volume = 1
            s.Parent = Workspace.CurrentCamera
            s:Play()
            game:GetService("Debris"):AddItem(s, 5)
        end)
    end

    -- verifica este servidor e troca se nao for
    function W.startHunt()
        if W.running then return end
        W.running = true
        local t0 = os.clock()
        while W.hunting and not unloaded do
            local ok, where = W.matches()
            if ok then
                table.insert(W.history, {job = game.JobId, weather = W.target, t = os.date("%H:%M")})
                W.refreshHistory()
                found(where)
                break
            end
            local left = W.waitTime - (os.clock() - t0)
            -- o clima do topo da tela ja apareceu e nao e o procurado: troca na hora
            -- (nao precisa esperar o tempo todo; deixa 2s para o texto estabilizar)
            if W.fromHud() and os.clock() - t0 >= 2 then
                left = 0
            end
            if left <= 0 then
                table.insert(W.history, {job = game.JobId, weather = W.current() or "?", t = os.date("%H:%M")})
                if CFG.Hook.onWeatherChecked then pcall(CFG.Hook.onWeatherChecked, W.current() or "?") end
                if #W.history > 100 then table.remove(W.history, 1) end
                table.insert(W.visited, game.JobId)
                W.refreshHistory()
                W.saveState()
                W.hop("auto")
                t0 = os.clock()
            else
                setStatus(string.format("Procurando %s... clima aqui: %s\nTrocando em %.0fs", W.target,
                    W.current() or "?", left))
            end
            task.wait(1)
        end
        W.running = false
        if not W.hunting then
            if W.statusLabel and not W.statusLabel.Text:find("ACHOU", 1, true) then
                setStatus("Procura desligada")
            end
        end
    end

    -- painel do clima atual
    task.spawn(function()
        task.wait(10) -- deixa o jogo terminar de carregar
        while not unloaded do
            if W.nowLabel then
                local cur, where = W.current()
                W.nowLabel.Text = "Clima: " .. (cur or "não detectado") .. (where and ("\n(" .. where .. ")") or "")
            end
            task.wait(6)
        end
    end)

    W.refreshHistory()
    -- voltou de um teleporte com a procura ligada: continua sozinho
    if W.hunting then
        task.delay(5, W.startHunt) -- da tempo do webhook carregar
    end
end)

stage("8b Aim FOV", function()
    local A = Move.aim
    local c = Instance.new("Frame")
    c.Name = "AimFov"
    c.AnchorPoint = Vector2.new(0.5, 0.5)
    c.BackgroundTransparency = 1
    c.Active = false
    c.Visible = false
    c.ZIndex = 50
    -- tela propria com IgnoreGuiInset: as coordenadas batem 1:1 com o mouse
    local sg = Instance.new("ScreenGui")
    sg.Name = "RXHubAim"
    sg.IgnoreGuiInset = true
    pcall(function() sg.ScreenInsets = Enum.ScreenInsets.None end)
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999
    local pg = player:WaitForChild("PlayerGui")
    local old = pg:FindFirstChild("RXHubAim")
    if old then old:Destroy() end
    sg.Parent = pg
    A.gui = sg
    c.Parent = sg
    local uc = Instance.new("UICorner")
    uc.CornerRadius = UDim.new(1, 0)
    uc.Parent = c
    local st = Instance.new("UIStroke")
    st.Thickness = 1.5
    st.Color = Color3.fromRGB(255, 255, 255)
    st.Parent = c
    -- ponto no meio: o FOV vira a mira
    local dot = Instance.new("Frame")
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.Position = UDim2.fromScale(0.5, 0.5)
    dot.Size = UDim2.fromOffset(4, 4)
    dot.BorderSizePixel = 0
    dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    dot.Active = false
    dot.ZIndex = 51
    dot.Parent = c
    local dc = Instance.new("UICorner")
    dc.CornerRadius = UDim.new(1, 0)
    dc.Parent = dot
    A.circle, A.stroke, A.dot = c, st, dot

    local RunService = game:GetService("RunService")
    RunService:BindToRenderStep("RXHubAim", Enum.RenderPriority.Camera.Value + 1, function()
        if unloaded then return end
        pcall(Move.camStep)
        pcall(Move.aimStep)
    end)
    task.spawn(function()
        while not unloaded do
            if A.on then pcall(Move.aimScan) end
            task.wait(2)
        end
    end)
    -- disparos do jogo aparecem em Workspace.AboveShots
    task.spawn(function()
        local shots = Workspace:WaitForChild("AboveShots", 30)
        if shots and not unloaded then
            connect(shots.ChildAdded, function(p)
                pcall(Move.aimShotSeen, p)
            end)
        end
    end)
end)

-- ===== WEBHOOK + ENTRAR EM SERVIDOR =====
stage("8g Webhook", function()
    local H = CFG.Hook
    local Http = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")

    function H.save()
        if not writefile then return end
        pcall(function()
            writefile(H.file, Http:JSONEncode({url = H.url, onFound = H.onFound, onEach = H.onEach,
                mention = H.mention, found = H.found}))
        end)
    end

    local function requestFn()
        return (syn and syn.request) or http_request or request or (http and http.request)
            or (fluxus and fluxus.request)
    end

    -- codigo que entra direto neste servidor (cole no executor)
    function H.joinCode(placeId, jobId)
        return string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%d,\'%s\')',
            placeId or game.PlaceId, jobId or game.JobId)
    end

    local function setStatus(t)
        if H.status then H.status.Text = t end
    end

    -- manda a mensagem (embed) para o Discord
    function H.send(title, color, weather)
        if not H.url:match("^https://[%w%.]*discord[%w%.]*%.com/api/webhooks/") then
            setStatus("Webhook: cole um link válido do Discord (…/api/webhooks/…)")
            return false
        end
        local req = requestFn()
        if not req then
            setStatus("Webhook: o executor não tem request()")
            return false
        end
        local players = #game:GetService("Players"):GetPlayers()
        local maxp = game:GetService("Players").MaxPlayers
        local job = game.JobId
        local body = {
            content = H.mention and "@everyone" or nil,
            embeds = {{
                title = title,
                color = color,
                fields = {
                    {name = "🔗 Join Server", value = "```lua\n" .. H.joinCode(game.PlaceId, job) .. "\n```"},
                    {name = "🌌 Clima", value = "`" .. tostring(weather or "?") .. "`", inline = true},
                    {name = "👥 Jogadores", value = "`" .. players .. "/" .. maxp .. "`", inline = true},
                    {name = "🆔 JobId", value = "`" .. job .. "`"},
                    {name = "🌐 Link", value = string.format(
                        "[Entrar pelo navegador](https://www.roblox.com/games/start?placeId=%d&gameInstanceId=%s)",
                        game.PlaceId, job)},
                },
                footer = {text = "RX HUB | Webhook"},
                timestamp = DateTime.now():ToIsoDate(),
            }},
        }
        local ok, res = pcall(req, {
            Url = H.url, Method = "POST",
            Headers = {["Content-Type"] = "application/json"},
            Body = Http:JSONEncode(body),
        })
        local code = ok and type(res) == "table" and (res.StatusCode or res.Status) or nil
        if ok and (not code or (tonumber(code) and tonumber(code) < 300)) then
            setStatus("Webhook enviado: " .. title .. " (" .. os.date("%H:%M:%S") .. ")")
            return true
        end
        setStatus("Webhook falhou: " .. tostring(code or res))
        return false
    end

    -- hub de OUTRO servidor com o clima procurado (vem da lista de hubs do jogo)
    function H.sendRemote(e)
        if not H.onFound or H.url == "" then return end
        local req = requestFn()
        if not req or not e.job then return end
        local body = {
            content = H.mention and "@everyone" or nil,
            embeds = {{
                title = "🌌 " .. tostring(e.weather) .. " em outro servidor!",
                color = 0x57F287,
                fields = {
                    {name = "🔗 Join Server", value = "```lua\n" .. H.joinCode(game.PlaceId, e.job) .. "\n```"},
                    {name = "🌌 Clima", value = "`" .. tostring(e.weather) .. "`", inline = true},
                    {name = "👥 Jogadores", value = "`" .. tostring(e.players or "?") .. "`", inline = true},
                    {name = "🆔 JobId", value = "`" .. e.job .. "`"},
                },
                footer = {text = "RX HUB | Webhook (lista de hubs)"},
                timestamp = DateTime.now():ToIsoDate(),
            }},
        }
        pcall(req, {Url = H.url, Method = "POST", Headers = {["Content-Type"] = "application/json"},
            Body = Http:JSONEncode(body)})
    end

    -- chamado pela aba WEATHER
    function H.onWeatherFound(weather)
        table.insert(H.found, {job = game.JobId, place = game.PlaceId, weather = weather, t = os.date("%d/%m %H:%M")})
        if #H.found > 20 then table.remove(H.found, 1) end
        H.save()
        if H.refreshList then H.refreshList() end
        if H.onFound and H.url ~= "" then
            task.spawn(H.send, "🌌 " .. tostring(weather) .. " encontrado!", 0x57F287, weather)
        end
    end

    function H.onWeatherChecked(weather)
        if H.onEach and H.url ~= "" then
            task.spawn(H.send, "Servidor checado", 0x5865F2, weather)
        end
    end

    -- pega JobId (e PlaceId, se tiver) de um texto colado: so o JobId, o codigo inteiro ou o link
    function H.parse(text)
        local job = text:match("%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x")
        local place = tonumber(text:match("TeleportToPlaceInstance%(%s*(%d+)") or text:match("placeId=(%d+)") or "")
        return job, place or game.PlaceId
    end

    function H.join(text)
        local job, place = H.parse(text or "")
        if not job then
            setStatus("Não achei um JobId nesse texto")
            return
        end
        if job == game.JobId then
            setStatus("Você já está nesse servidor")
            return
        end
        pcall(CFG.AutoExec.queue)
        setStatus("Entrando no servidor " .. job:sub(1, 8) .. "...")
        local ok, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(place, job, player)
        end)
        if not ok then setStatus("Falhou: " .. tostring(err)) end
    end

    connect(TeleportService.TeleportInitFailed, function(plr, result, msg)
        if plr == player then
            setStatus("Não entrou: " .. tostring(result) .. "\n" .. tostring(msg) .. "\n(servidor cheio ou fechado?)")
        end
    end)
end)

stage("8f Auto executar", function()
    connect(player.OnTeleport, function(state)
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
            CFG.AutoExec.queue()
        end
    end)
end)

stage("9/9 Teclas", function()
    connect(UIS.InputBegan, function(input, processed)
        if unloaded or input.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        -- escolhendo tecla nova: pega mesmo com o foco no menu
        if processed and not CFG.Binds.capturing then
            return
        end
        CFG.Binds.onKey(input)
    end)
end)

if loadFailed then
    log("=== Carregamento interrompido. Cole o log aqui para ver o erro ===")
else
    log("=== RX HUB carregado! H/N/G/J/M/F6 ===")
end
