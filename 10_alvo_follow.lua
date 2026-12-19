-- ATTACK TARGET E FOLLOW
setDefaultTab("Main")
local cfg = JZ.cfg
local a, f = cfg.alvo, cfg.follow
JZ.hudExtras = JZ.hudExtras or {}

local function guardar(destino)
  return function(novo) for k, v in pairs(novo) do destino[k] = v end end
end

-- ATTACK TARGET: volta a atacar o ultimo jogador que voce atacou. Esc esquece o alvo.
JZ.painel("Attack Target", a, "on")

local alvoNome, ultimaVolta = nil, 0
JZ.ultimoAlvo = nil   -- usado pelo sense

onKeyDown(function(keys)
  if keys == "Escape" and a.on and alvoNome and JZ.janelas == 0 then
    alvoNome = nil
    g_game.cancelAttack()
  end
end)

macro(100, function()
  if now < JZ.stackAte then return end   -- alvo do stack nao conta
  local atual = JZ.alvo()
  if atual then
    if atual:isPlayer() then
      alvoNome = atual:getName()
      JZ.ultimoAlvo = alvoNome
    end
    return
  end
  if not a.on or not alvoNome or isInPz() or now - ultimaVolta < 500 then return end
  for _, c in ipairs(getSpectators()) do
    if c:isPlayer() and c:getName() == alvoNome then
      ultimaVolta = now
      g_game.attack(c)
      return
    end
  end
end)

table.insert(JZ.hudExtras, { k = "_alvo", f = function()
  if a.on and alvoNome then return "Alvo: " .. alvoNome, "#ff4040" end
end })

-- FOLLOW: anda atras do alvo e usa Teleport / Shunkanido para chegar nele
local TELEPORT_ESPERA = 4000   -- depois de um teleport do follow, anda a pe por este tempo
local painel = JZ.painel("Follow", f, "on", function()
  JZ.editar("Follow", {
    { id = "tecla", tipo = "tecla", titulo = "Tecla para ligar e desligar" },
    { id = "soPlayer", tipo = "check", titulo = "So em jogador" },
    { id = "teleport", tipo = "check", titulo = "Usar Teleport" },
    { id = "shunkanido", tipo = "check", titulo = "Usar Shunkanido" },
    { id = "tela", tipo = "check", titulo = "Mostrar na tela quando ligado" },
  }, f, guardar(f))
end)

local SETAS = { "Up", "Down", "Left", "Right", "Numpad1", "Numpad2", "Numpad3", "Numpad4", "Numpad6", "Numpad7", "Numpad8", "Numpad9", "Space" }
local LETRAS = { "W", "A", "S", "D", "Q", "E", "Z", "C" }
local function andandoNaMao()
  for _, k in ipairs(SETAS) do if JZ.apertou(k) then return true end end
  if JZ.chatAberto() then return false end
  for _, k in ipairs(LETRAS) do if JZ.apertou(k) then return true end end
  return false
end

local function perseguido()
  if not f.on or isInPz() then return nil end
  local alvo = JZ.alvo()
  if not alvo or (f.soPlayer and not alvo:isPlayer()) then return nil end
  local eu, ele = player:getPosition(), alvo:getPosition()
  if eu.z ~= ele.z then return nil end
  return alvo, getDistanceBetween(eu, ele), eu, ele
end

local perseguindo, ultimoFollow = false, 0
macro(50, function()
  if JZ.toque("follow", f.tecla) then
    f.on = not f.on
    painel.title:setOn(f.on)
    JZ.salvar()
  end
  if now < JZ.stackAte then return end
  local alvo, dist = perseguido()
  -- so mexe no modo de perseguir quando muda, para nao brigar com o botao do jogo
  if (alvo ~= nil) ~= perseguindo then
    perseguindo = alvo ~= nil
    g_game.setChaseMode(perseguindo and 1 or 0)
  end
  if not alvo or dist <= 1 or now - ultimoFollow < 300 then return end
  if player:isWalking() or andandoNaMao() then return end
  ultimoFollow = now
  g_game.follow(alvo)
  g_game.attack(alvo)
end)

local teleportAte, caminhoEm, semCaminho = 0, 0, false
onTalk(function(name, level, mode, text)
  if mode ~= 44 or name ~= JZ.nome then return end
  local dita = JZ.norm(text)
  if dita == "teleport" then teleportAte = now + TELEPORT_ESPERA
  elseif dita == "shunkanido" and JZ.falta("shunkanido") < 9000 then JZ.recarregar("shunkanido", 10000) end
end)

-- Perto mas sem caminho (parede, gente na frente). Conta de novo so a cada 300ms, porque e pesada.
local function bloqueado(eu, ele)
  if now - caminhoEm >= 300 then
    caminhoEm = now
    local ok, caminho = pcall(findPath, eu, ele, 15, { ignoreLastCreature = true, ignoreNonPathable = true, precision = 1 })
    semCaminho = ok and caminho == nil
  end
  return semCaminho
end

JZ.fonte(65, "follow", function()
  if now < JZ.stackAte then return end
  local alvo, dist, eu, ele = perseguido()
  if not alvo or dist < 2 or dist > 8 then return end
  local magia
  if dist >= 5 then
    if f.shunkanido and level() >= 400 and magic() >= 150 then magia = "Shunkanido" end
  elseif f.teleport and now >= teleportAte and (dist == 4 or bloqueado(eu, ele)) then
    magia = "Teleport"
  end
  if not magia or JZ.estado(magia) ~= "pronta" then return end
  local ok, ve = pcall(function() return alvo:canShoot(15) end)
  if ok and not ve then return end
  JZ.tentei(magia, true)
  JZ.pausaCombo = now + 300
  return magia
end)

table.insert(JZ.hudExtras, { k = "_follow", f = function()
  if f.on and f.tela then return "FOLLOW", "#00ff00" end
end })
