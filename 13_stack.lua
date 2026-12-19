-- STACK E STACK TP: usa Teleport / Shunkanido em uma criatura para se mover rapido
setDefaultTab("Main")
local cfg = JZ.cfg
local s, t = cfg.stack, cfg.stacktp

local function guardar(destino)
  return function(novo) for k, v in pairs(novo) do destino[k] = v end end
end

JZ.painel("Stack", s, "on", function()
  JZ.editar("Stack", {
    { id = "tecla", tipo = "tecla", titulo = "Segurar a tecla (junto com a direcao)" },
    { id = "modo", tipo = "tecla", titulo = "Direcao usando", opcoes = { "W A S D", "Setinhas", "Numpad 8 4 6 2" } },
    { id = "teleport", tipo = "check", titulo = "Usar Teleport" },
    { id = "shunkanido", tipo = "check", titulo = "Usar Shunkanido" },
    { id = "outros", tipo = "check", titulo = "Usar tambem jogador fora da guild" },
  }, s, guardar(s))
end)

JZ.painel("Stack TP", t, "on", function()
  JZ.editar("Stack TP", {
    { id = "tecla", tipo = "tecla", titulo = "Segurar a tecla (vai para a escada perto)" },
    { id = "teleport", tipo = "check", titulo = "Usar Teleport" },
    { id = "shunkanido", tipo = "check", titulo = "Usar Shunkanido" },
    { id = "outros", tipo = "check", titulo = "Usar tambem jogador fora da guild" },
  }, t, guardar(t))
end)

-- NUCLEO
-- magia propria de algumas vocacoes: nome, recarga em segundos, distancia
local DA_VOCACAO = {
  ["paikuhan"] = { "Blazing Zephyr", 3, 7 },
  ["hitto"] = { "Time Skip Vital Point Attack", 7, 7 },
}
-- JZ.stackAte (do motor): enquanto o alvo e do stack, especiais, follow e attack target esperam
local espera, alvoStack, anterior, acabaEm = 0, nil, nil, 0

local function livre(magia)
  local estado = JZ.estado(magia)
  return estado ~= "recarga" and estado ~= "suspensa"
end

local function magiaPara(dist, o)
  if o.teleport and dist <= 4 then return "Teleport" end
  local propria = DA_VOCACAO[JZ.norm(cfg.voc)]
  if propria and dist <= propria[3] and livre(propria[1]) then return propria[1] end
  if o.shunkanido and dist <= 8 and level() >= 400 and magic() >= 150 and livre("Shunkanido") then return "Shunkanido" end
end

local function pode(c, o)
  if c == player or c:isNpc() then return false end
  return c:isMonster() or c:getEmblem() == 1 or o.outros
end

-- nota(posicao dela, minha posicao): maior = melhor; nil = nao serve. Devolve a magia para falar.
function JZ.stackar(o, nota)
  if now < espera or isInPz() then return end
  local eu = player:getPosition()
  local melhor
  for _, c in ipairs(getSpectators()) do
    local p = c:getPosition()
    if p and p.z == eu.z and pode(c, o) then
      local dist = getDistanceBetween(eu, p)
      local n = dist >= 1 and nota(p, eu)
      if n and (not melhor or n > melhor.n or (n == melhor.n and dist < melhor.dist)) then
        local magia = magiaPara(dist, o)
        if magia and c:canShoot() then melhor = { c = c, n = n, dist = dist, magia = magia } end
      end
    end
  end
  if not melhor then return end

  local atual = JZ.alvo()
  if not alvoStack then anterior = atual end
  alvoStack = melhor.c
  if atual ~= melhor.c then g_game.attack(melhor.c) end
  espera = now + 150
  acabaEm = now + 400
  JZ.stackAte = acabaEm + 150
  JZ.pausaCombo = now + 500
  JZ.tentei(melhor.magia, melhor.magia ~= "Teleport")
  return melhor.magia
end

-- saiu a magia: respeita o tempo dela e solta o alvo do stack
onTalk(function(name, level, mode, text)
  if mode ~= 44 or name ~= JZ.nome then return end
  local dita = JZ.norm(text)
  local propria = DA_VOCACAO[JZ.norm(cfg.voc)]
  if dita == "teleport" then
    espera = now + 1850
  elseif dita == "shunkanido" then
    espera = now + 850
  elseif propria and dita == JZ.norm(propria[1]) then
    espera = now + 850
    if JZ.falta(dita) < propria[2] * 1000 - 1000 then JZ.recarregar(dita, propria[2] * 1000) end
  else
    return
  end
  if alvoStack then acabaEm = now + 100 end
end)

-- acabou: volta para quem voce estava atacando, ou para de atacar
macro(50, function()
  if not alvoStack or now < acabaEm then return end
  local dele, antes = alvoStack, anterior
  alvoStack, anterior = nil, nil
  JZ.stackAte = now + 50
  if JZ.alvo() ~= dele or antes == dele then return end
  local ok, p = pcall(function() return antes:getPosition() end)
  if antes and ok and p and p.z == player:getPosition().z and getDistanceBetween(p, player:getPosition()) <= 8 then
    g_game.attack(antes)
  else
    g_game.cancelAttack()
  end
end)

-- STACK: tecla + direcao, vai na criatura mais longe naquele lado
JZ.fonte(45, "stack", function()
  if not s.on or not JZ.segurando(s.tecla) then return end
  local k = JZ.DIRECOES[s.modo] or JZ.DIRECOES["W A S D"]
  local dy = (JZ.segurando(k[2]) and 1 or 0) - (JZ.segurando(k[1]) and 1 or 0)
  local dx = (JZ.segurando(k[4]) and 1 or 0) - (JZ.segurando(k[3]) and 1 or 0)
  if dx == 0 and dy == 0 then return end
  return JZ.stackar(s, function(p, eu)
    local x, y = (p.x - eu.x) * dx, (p.y - eu.y) * dy
    if (dx ~= 0 and x <= 0) or (dy ~= 0 and y <= 0) then return nil end
    return x + y
  end)
end)

-- So criatura que deixa voce mais perto do destino (usado tambem pelo TP Warp)
function JZ.stackarPara(o, destino)
  return JZ.stackar(o, function(p, eu)
    local dela = getDistanceBetween(p, destino)
    if dela >= getDistanceBetween(eu, destino) then return nil end
    return -dela
  end)
end

-- STACK TP: vai na criatura que deixa mais perto da escada ou passagem
local PASSAGENS = {}
for _, id in ipairs({ 1949, 1666, 6207, 1948, 435, 5542, 6264, 1646, 1648, 1678, 5291, 1680, 6905, 6262, 1664, 1067,
                      6896, 6205, 1947, 1958, 1956, 6915, 1951, 1954, 1113, 469 }) do PASSAGENS[id] = true end

local function passagemPerto()
  local eu = player:getPosition()
  local melhor, menor
  for _, tile in pairs(g_map.getTiles(eu.z) or {}) do
    local p = tile:getPosition()
    local dist = getDistanceBetween(eu, p)
    if not menor or dist < menor then
      for _, item in pairs(tile:getItems()) do
        if PASSAGENS[item:getId()] then melhor, menor = p, dist break end
      end
    end
  end
  return melhor, menor
end

JZ.fonte(46, "stack tp", function()
  if not t.on or now < espera or not JZ.segurando(t.tecla) then return end
  local lugar, dist = passagemPerto()
  if not lugar or dist <= 1 then return end
  return JZ.stackarPara(t, lugar)
end)
