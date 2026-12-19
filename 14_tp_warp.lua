-- TP WARP: mostra os nomes nos teleportes e vai sozinho para o que voce escolher na tecla
setDefaultTab("Main")
local cfg = JZ.cfg
local w = cfg.warp

JZ.painel("TP Warp", w, "on", function()
  JZ.editar("TP Warp", {
    { id = "tecla1", tipo = "tecla", titulo = "Tecla da opcao 1" },
    { id = "tecla2", tipo = "tecla", titulo = "Tecla da opcao 2" },
    { id = "stack", tipo = "check", titulo = "Usar Stack quando estiver cercado" },
  }, w, function(novo)
    if novo.tecla1 == novo.tecla2 and novo.tecla1 ~= "Nenhuma" then warn("TP Warp: escolha duas teclas diferentes.") return false end
    for k, v in pairs(novo) do w[k] = v end
  end)
end)

-- x, y, andar, nome, opcao
local LUGARES = {
  { 756, 1784, 10, "SAIR", 1 },
  { 756, 1784, 10, "CRUZ", 2 },
  { 880, 1802, 10, "PORTAL CIMA", 1 },
  { 870, 1795, 10, "LAB", 2 },
  { 870, 1794, 10, "INICIO", 1 },
  { 829, 1811, 10, "ALAVANCA", 1 },
  { 885, 1813, 10, "LABIRINTO", 1 },
  { 754, 1782, 9, "INICIO", 1 },
  { 828, 1798, 9, "NORTH", 1 },
  { 827, 1798, 9, "SOUTH", 2 },
  { 828, 1831, 9, "NORTH", 1 },
  { 827, 1831, 9, "SOUTH", 2 },
  { 806, 1813, 9, "DIREITA", 1 },
  { 806, 1814, 9, "ESQUERDA", 2 },
  { 848, 1813, 9, "DIREITA", 1 },
  { 848, 1814, 9, "ESQUERDA", 2 },
  { 843, 1844, 9, "CRUZ", 2 },
  { 843, 1845, 9, "INICIO", 1 },
  { 843, 1846, 9, "CRUZ", 2 },
  { 883, 1798, 9, "SAIR", 1 },
  { 884, 1798, 9, "CRUZ", 2 },
  { 769, 1800, 9, "SAIR", 1 },
  { 769, 1799, 9, "CRUZ", 2 },
}
local pontos, porLugar = {}, {}
for _, l in ipairs(LUGARES) do
  local p = { x = l[1], y = l[2], z = l[3], nome = l[4], opcao = l[5] }
  pontos[#pontos + 1] = p
  local chave = p.x .. " " .. p.y .. " " .. p.z
  porLugar[chave] = porLugar[chave] or {}
  table.insert(porLugar[chave], p)
end

local function tecla(opcao) return opcao == 1 and w.tecla1 or w.tecla2 end

-- NOMES NO CHAO, com a tecla que voce escolheu
local escrito = false
macro(500, function()
  if not w.on and not escrito then return end
  escrito = w.on
  for _, lista in pairs(porLugar) do
    local tile = g_map.getTile(lista[1])
    if tile then
      local partes = {}
      if w.on then for _, p in ipairs(lista) do partes[#partes + 1] = p.nome .. " - " .. tecla(p.opcao) end end
      tile:setText(table.concat(partes, " / "))
    end
  end
end)

-- IR: um toque comeca; a mesma tecla de novo ou Esc cancela
local indo, desde, cercado, cliqueEm = nil, 0, false, 0

local function maisPerto(opcao)
  local eu = player:getPosition()
  local melhor, menor
  for _, p in ipairs(pontos) do
    local dist = getDistanceBetween(eu, p)
    if p.opcao == opcao and p.z == eu.z and dist <= 30 and (not menor or dist < menor) then melhor, menor = p, dist end
  end
  return melhor
end

macro(50, function()
  if not w.on then indo = nil return end
  for opcao = 1, 2 do
    if JZ.toque("warp" .. opcao, tecla(opcao)) then
      local p = maisPerto(opcao)
      if p == indo then p = nil end
      indo, desde, cercado = p, now, false
    end
  end
end)
onKeyDown(function(keys) if keys == "Escape" then indo = nil end end)

local function ocupado(p)
  for _, c in ipairs(getSpectators()) do
    local q = c:getPosition()
    if c ~= player and q and q.x == p.x and q.y == p.y and q.z == p.z then return true end
  end
  return false
end

local function presoEm(eu)
  local lados = 0
  for _, d in ipairs({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }) do
    local p = { x = eu.x + d[1], y = eu.y + d[2], z = eu.z }
    local tile = g_map.getTile(p)
    if not tile or not tile:isWalkable(true) or ocupado(p) then lados = lados + 1 end
  end
  return lados >= 3
end

local function usarTile(p)
  local tile = g_map.getTile(p)
  local coisa = tile and tile:getTopUseThing()
  if not coisa then return false end
  g_game.use(coisa)
  return true
end

macro(200, function()
  cercado = false
  if not indo then return end
  local eu = player:getPosition()
  local dist = getDistanceBetween(eu, indo)
  -- mudou de andar, foi teleportado para longe ou demorou demais
  if eu.z ~= indo.z or dist > 30 or now - desde > 20000 then indo = nil return end
  if dist == 0 then
    if usarTile(indo) then indo = nil end
    return
  end
  local caminho = findPath(eu, indo, 30, { ignoreCreatures = false, allowOnlyVisibleTiles = false })
  if not caminho and w.stack then
    cercado = findPath(eu, indo, 30, { ignoreCreatures = true, allowOnlyVisibleTiles = false }) ~= nil
              and (ocupado(indo) or presoEm(eu))
    if cercado then return end
  end
  if now < cliqueEm then return end
  cliqueEm = now + 300
  if dist < 7 then
    usarTile(indo)
  elseif not usarTile({ x = indo.x, y = indo.y + 1, z = indo.z }) and not player:isWalking() then
    autoWalk(indo, 30, { ignoreNonPathable = true, precision = 0 })
  end
end)

JZ.fonte(47, "tp warp", function()
  if indo and cercado then return JZ.stackarPara({ teleport = true, shunkanido = true }, indo) end
end)

JZ.hudExtras = JZ.hudExtras or {}
table.insert(JZ.hudExtras, { k = "_warp", f = function()
  if indo then return "Indo: " .. indo.nome, "#40c0ff" end
end })
