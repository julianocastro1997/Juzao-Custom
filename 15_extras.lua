-- SEMPRE LIGADOS, sem botao: auto turn, no red, trocar gold e zoom
-- ABA OTHERS, so ligar e desligar: anti-push, party, comer, collect e runar
setDefaultTab("Others")
local cfg = JZ.cfg
local GOLD, PLATINA, CRISTAL = 3031, 3035, 3043

-- AUTO TURN: vira para o lado do alvo (mesma regra dos especiais em linha reta)
macro(100, function()
  if now < JZ.stackAte or player:isWalking() then return end
  local alvo = JZ.alvo()
  if not alvo then return end
  local eu, ele = player:getPosition(), alvo:getPosition()
  local dx, dy = ele.x - eu.x, ele.y - eu.y
  local ax, ay = math.abs(dx), math.abs(dy)
  if eu.z ~= ele.z or (ax >= 2 and ay >= 2) or ax > 7 or ay > 7 or (ax == 0 and ay == 0) then return end
  local quero
  if ax >= ay then quero = dx > 0 and 1 or 3 else quero = dy > 0 and 2 or 0 end
  if player:getDirection() ~= quero then turn(quero) end
end)

-- NO RED: ve os frags ao entrar e a cada morte injusta; no limite desliga o PvP, abaixo dele liga
local LIMITE = { 6, 14, 30 }   -- dia, semana, mes
local parado, falta, perguntouEm, alarmeEm, falar = false, 3, -10000, nil, nil

JZ.fonte(95, "no red", function()
  if falar then
    local f = falar
    falar = nil
    return f
  end
  -- sem resposta, pergunta de novo, no maximo 3 vezes
  if falta > 0 and now - perguntouEm > 5000 then
    falta = falta - 1
    perguntouEm = now
    return "!frags"
  end
end)

onTextMessage(function(mode, text)
  if text:lower():find("was not justified", 1, true) then
    falta, perguntouEm = 3, -10000
    return
  end
  local contas = text:match("atualmente tem (%d+ frags no dia.*)")
  if not contas then return end
  local n = {}
  for x in contas:gmatch("%d+") do n[#n + 1] = tonumber(x) end
  if #n < 3 then return end
  falta = 0
  parado = n[1] >= LIMITE[1] or n[2] >= LIMITE[2] or n[3] >= LIMITE[3]
  falar = parado and "!pvp off" or "!pvp on"
end)

macro(765, function()
  if not parado or (alarmeEm and now - alarmeEm < 3600000) then return end
  alarmeEm = now
  playSound("/sounds/alarm.ogg")
end)

-- TROCAR GOLD: 100 gold viram 1 platina, 100 platinas viram 1 cristal
macro(1000, function()
  if cfg.antipush.on then return end   -- o anti-push quebra as moedas grandes; os dois juntos nao param nunca
  for _, c in pairs(g_game.getContainers()) do
    for _, item in ipairs(c:getItems()) do
      local id = item:getId()
      if (id == GOLD or id == PLATINA) and item:getCount() == 100 then g_game.use(item) return end
    end
  end
end)

-- ZOOM: volta para 14 quando voce anda
onPlayerPositionChange(function(novo, velho)
  if not velho or novo.x ~= velho.x or novo.y ~= velho.y or novo.z ~= velho.z then
    modules.game_interface.getMapPanel():setZoom(14)
  end
end)

-- ANTI-PUSH: joga gold e platina no seu pe, sem parar
local ap = cfg.antipush
JZ.painel("Anti-Push", ap, "on")
local quebrouEm = -1000
local function antiPush()
  if not ap.on or now - quebrouEm < 300 then return end
  local eu = player:getPosition()
  local tile = g_map.getTile(eu)
  local topo = tile and tile:getTopThing()
  if not topo or topo:isNotMoveable() then return end
  for _, id in ipairs({ GOLD, PLATINA }) do
    if id ~= topo:getId() then
      local item = findItem(id)
      if item then
        g_game.move(item, eu, 1)
      else
        local aberta = false
        for _ in pairs(g_game.getContainers()) do aberta = true end
        if not aberta then return end
        quebrouEm = now
        use(id == GOLD and PLATINA or CRISTAL)
        return
      end
    end
  end
end
macro(50, antiPush)
onPlayerPositionChange(antiPush)

-- INVITE & ACCEPT: guild e nomes da lista. Quem chama e o lider da party.
local NOMES = {}
for _, nome in ipairs({ "Dasser Zikao", "Okay", "neto paralyza", "Junin Kapiroto", "Joninha The King" }) do NOMES[JZ.norm(nome)] = true end
local pt = cfg.party
JZ.painel("Invite & Accept", pt, "on")
macro(100, function()
  if not pt.on then return end
  local lider = player:isPartyLeader()
  if player:isPartyMember() and not lider then return end
  for _, c in ipairs(getSpectators(true)) do
    if c ~= player and c:isPlayer() and (c:getEmblem() == 1 or NOMES[JZ.norm(c:getName())]) then
      if c:getShield() > 0 and not lider then
        g_game.partyJoin(c:getId())
      elseif lider and c:getShield() == 0 then
        g_game.partyInvite(c:getId())
        return
      end
    end
  end
end)

-- COMER FOOD: a cada 30s, se a soul nao estiver cheia e voce nao acabou de atacar um jogador
local co = cfg.comer
JZ.painel("Comer Food", co, "on")
local comeuEm, atacouEm = -30000, -5000
onTextMessage(function(mode, text) if text == "Crunch." then comeuEm = now end end)
onAttackingCreatureChange(function(c)
  if c and c:isPlayer() then atacouEm = now end
end)
macro(500, function()
  if not co.on or now - atacouEm < 5000 or now - comeuEm < 30000 or player:getSoul() >= 200 then return end
  comeuEm = now
  use(3582)
end)

-- COLLECT: pega do chao o que estiver em volta
local ju = cfg.juntar
JZ.painel("Collect", ju, "on")
macro(50, function()
  if not ju.on then return end
  local destino
  for _, c in pairs(g_game.getContainers()) do
    if c:getCapacity() > #c:getItems() then destino = c:getSlotPosition(0) break end
  end
  if not destino then return end
  local eu = player:getPosition()
  for x = -1, 1 do
    for y = -1, 1 do
      local tile = g_map.getTile({ x = eu.x + x, y = eu.y + y, z = eu.z })
      local item = tile and tile:getTopUseThing()
      if item and item:isPickupable() then
        g_game.move(item, destino, item:getCount())
        return
      end
    end
  end
end)

-- RUNAR: manda seguir o proprio personagem
local ru = cfg.runar
JZ.painel("Runar", ru, "on")
macro(50, function()
  if not ru.on or isInPz() or (cfg.follow.on and JZ.alvo()) then return end
  local msg = modules._G.OutputMessage.create()
  msg:addU8(162)
  msg:addU32(player:getId())
  g_game.getProtocolGame():send(msg)
end)
