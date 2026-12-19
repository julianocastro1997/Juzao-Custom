-- MYSTIC E PEDRA
setDefaultTab("Main")
local cfg = JZ.cfg
local norm = JZ.norm
local m, p = cfg.mystic, cfg.pedra

local function guardar(destino)
  return function(novo) for k, v in pairs(novo) do destino[k] = v end end
end

-- MYSTIC
JZ.painel("Mystic", m, "on", function()
  JZ.editar("Mystic", {
    { id = "defMagia", tipo = "texto", titulo = "Magia de defesa" },
    { id = "defHp", tipo = "barra", titulo = "Defesa com HP em", min = 1, max = 100, suf = "%" },
    { id = "kaiOn", tipo = "check", titulo = "Tirar a defesa sozinho" },
    { id = "kaiMagia", tipo = "texto", titulo = "Magia para tirar" },
    { id = "kaiHp", tipo = "barra", titulo = "Tirar com HP em", min = 1, max = 100, suf = "%" },
    { id = "kaiParado", tipo = "barra", titulo = "Tirar depois de parado por", min = 0, max = 2000, passo = 50, suf = "ms" },
  }, m, guardar(m))
end)

local iconeFunciona = false
local function temEscudo()
  local ok, r = pcall(hasManaShield)
  if ok and r then iconeFunciona = true return true end
  if iconeFunciona then return false end
  return m.emDefesa
end

onTalk(function(name, level, mode, text)
  if mode ~= 44 or name ~= JZ.nome then return end
  local dita = norm(text)
  if dita == norm(m.defMagia) then m.emDefesa = true JZ.defFalhas = 0 JZ.defSaiu = now
  elseif dita == norm(m.kaiMagia) then m.emDefesa = false end
end)

local andouEm, ultimaDef, ultimoKai = 0, -10000, -10000
JZ.defFalhas = 0   -- vezes seguidas que a defesa nao saiu
JZ.defSaiu = -10000

-- O mystic ainda pode segurar? (a pedra espera por ele)
local function sobraMystic()
  if JZ.escudoSegurando() then return true end
  if now - JZ.defSaiu < 1000 then return true end   -- acabou de sair, o icone do escudo ainda vai aparecer
  return m.on and manapercent() >= 40 and not temEscudo() and JZ.defFalhas < 2
end

JZ.fonte(20, "mystic defense", function(hp)
  if not m.on or isInPz() or hp > m.defHp or now < JZ.fugaAte or temEscudo() then return end
  if now - ultimaDef < 1000 then return end
  if now - ultimaDef > 10000 then JZ.defFalhas = 0 end
  JZ.defFalhas = JZ.defFalhas + 1
  ultimaDef = now
  JZ.pausaCombo = now + 300
  return m.defMagia
end)

JZ.fonte(70, "mystic kai", function(hp)
  if player:isWalking() then andouEm = now end
  if not m.on or not m.kaiOn or isInPz() or hp < m.kaiHp or not temEscudo() then return end
  if now - andouEm < m.kaiParado or now - ultimoKai < 1000 then return end
  ultimoKai = now
  JZ.pausaCombo = now + 300
  return m.kaiMagia
end)

-- PEDRA: revive, entao e o ultimo recurso. So sai sozinha sem fuga e sem mystic sobrando.
-- Na tecla sai na hora. Segura o senzu enquanto tenta.
local PEDRA_CD = 600
local PEDRA_MSG = "the immortality of a god!"
local PEDRA_NOME = "rinnegan"   -- nome que o servidor usa na mensagem de exausto

JZ.painel("Pedra", p, "on", function()
  JZ.editar("Pedra", {
    { id = "item", tipo = "texto", titulo = "Id da pedra" },
    { id = "hp", tipo = "barra", titulo = "Usar com HP em", min = 0, max = 100, suf = "%", zero = "Nao usar sozinho" },
    { id = "dur", tipo = "barra", titulo = "Tempo ativo", min = 0, max = 30, suf = "s" },
    { id = "tecla", tipo = "tecla", titulo = "Tecla" },
    { id = "tela", tipo = "check", titulo = "Mostrar tempo na tela" },
  }, p, function(novo)
    novo.item = tonumber(novo.item)
    if not novo.item then return false end
    guardar(p)(novo)
  end)
end)

onTalk(function(name, level, mode, text)
  if mode ~= 44 or name ~= JZ.nome or norm(text) ~= PEDRA_MSG then return end
  JZ.recarregar(PEDRA_NOME, PEDRA_CD * 1000)
  JZ.marcarFuga(PEDRA_NOME, p.dur)
  JZ.pedraTentando = 0
end)

JZ.pedraTentando = 0
local tentou, ultima, descanso = 0, -10000, 0

JZ.fonte(25, "pedra", function()
  if not p.on or isInPz() or now < descanso or JZ.falta(PEDRA_NOME) > 0 then return end
  local naTecla = JZ.apertou(p.tecla)
  if not naTecla and (p.hp == 0 or hppercent() > p.hp or now < JZ.fugaAte
     or JZ.sobraFuga() or sobraMystic()) then return end
  if now - ultima < 200 then return end
  if now - ultima > 3000 then tentou = 0 end
  -- 3 tentativas sem sair (sem pedra na bag, por exemplo): descansa 30s
  if tentou >= 3 then
    tentou = 0
    if not naTecla then descanso = now + 30000 end
    return
  end
  tentou = tentou + 1
  ultima = now
  JZ.pedraTentando = now + 250
  g_game.stop()
  pcall(function() player:lockWalk(300) end)
  g_game.useInventoryItemWith(p.item, player, 0)
end)
