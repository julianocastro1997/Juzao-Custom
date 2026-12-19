-- MOTOR: so este arquivo fala magia.
-- Cada script registra uma "fonte" com uma prioridade (numero menor = mais importante).
-- A cada 50ms, a primeira fonte que tiver algo para soltar fala, e as outras esperam a proxima vez.

local cfg = JZ.cfg
local norm = JZ.norm
local MODO_MAGIA = 44

-- magias que dividem o mesmo tempo de recarga
local DIVIDEM = {
  ["blink"] = { "blink defensive" },
  ["blink defensive"] = { "blink" },
  ["power impact"] = { "power impact reverse" },
  ["power impact reverse"] = { "power impact" },
  ["time skip molotov"] = { "time skip tremor pulse" },
  ["time skip tremor pulse"] = { "time skip molotov" },
  ["heros flute"] = { "heros flute alone" },
  ["heros flute alone"] = { "heros flute" },
}

JZ.pausaCombo = 0
JZ.stackAte = 0         -- ate quando o alvo atual e so do stack
JZ.fugaAte = 0          -- enquanto uma fuga ou a pedra estiver ativa, nenhuma outra sai sozinha
local pronto = {}       -- quando cada magia volta
local ativo = {}        -- ate quando cada magia esta ativa
local tentativas = {}

-- tempos longos continuam valendo depois de recarregar o bot
for k, fim in pairs(cfg.cds) do
  local falta = fim - os.time()
  if falta > 0 and falta < 7200 then pronto[k] = now + falta * 1000 else cfg.cds[k] = nil end
end

function JZ.falta(nome) return math.max(0, (pronto[norm(nome)] or 0) - now) end
function JZ.ativa(nome) return math.max(0, (ativo[norm(nome)] or 0) - now) end

local function gravar(k, ms)
  pronto[k] = now + ms
  if ms >= 5000 then cfg.cds[k] = os.time() + math.ceil(ms / 1000) end
end

function JZ.recarregar(nome, ms)
  local k = norm(nome)
  gravar(k, ms)
  for _, outra in ipairs(DIVIDEM[k] or {}) do gravar(outra, ms) end
end

function JZ.marcarFuga(nome, segundos)
  local ms = (segundos or 0) * 1000
  ativo[norm(nome)] = now + ms
  JZ.fugaAte = math.max(JZ.fugaAte, now + math.max(ms, 1000))
end

-- "recarga", "suspensa", "espera" ou "pronta"
function JZ.estado(nome)
  local k = norm(nome)
  if (pronto[k] or 0) > now then return "recarga" end
  local t = tentativas[k]
  if t and t.ate > now then return "suspensa" end
  if t and now - t.ultima < 150 then return "espera" end
  return "pronta"
end

-- Conta as tentativas automaticas. Se nao sair em 8, descansa 3s para nao travar o resto.
function JZ.tentei(nome, automatica)
  local k = norm(nome)
  local t = tentativas[k]
  if not t or now - t.ultima > 3000 then t = { n = 0, ate = 0, ultima = 0 } tentativas[k] = t end
  t.ultima = now
  t.n = t.n + 1
  if automatica and t.n >= 8 then t.n = 0 t.ate = now + 3000 end
end

local function tenteiAgora(nome)
  local t = tentativas[norm(nome)]
  return t and now - t.ultima < 1500
end

-- TECLAS
JZ.janelas = 0   -- janelas de configuracao abertas
local function escrevendoNoChat()
  local ok, r = pcall(function()
    local console = modules.game_console
    return console.isChatEnabled() and console.consoleTextEdit:getText():find("%a") ~= nil
  end)
  return ok and r
end
function JZ.apertou(tecla)
  if not tecla or tecla == "Nenhuma" or JZ.janelas > 0 then return false end
  local ok, r = pcall(function()
    -- fora da janela do jogo nada vale: no Alt+Tab, a tecla podia ficar "presa"
    if not g_window.hasFocus() then return false end
    local teclado = modules.corelib.g_keyboard
    if tecla == "Ctrl" then return teclado.isCtrlPressed() end
    if tecla == "Shift" then return teclado.isShiftPressed() end
    if tecla == "Alt" then return teclado.isAltPressed() end
    return teclado.isKeyPressed(tecla)
  end)
  if not ok or not r then return false end
  if #tecla == 1 and escrevendoNoChat() then return false end
  return true
end

function JZ.chatAberto()
  local ok, r = pcall(function() return modules.game_console.isChatEnabled() end)
  return ok and r or false
end
-- Tecla segurada, para andar: letra e espaco nao valem com o chat aberto
function JZ.segurando(tecla)
  if not JZ.apertou(tecla) then return false end
  return not ((#tecla == 1 or tecla == "Space") and JZ.chatAberto())
end
-- Um toque: verdadeiro so uma vez por aperto
local tocadas = {}
function JZ.toque(id, tecla)
  local agora = JZ.segurando(tecla)
  local antes = tocadas[id]
  tocadas[id] = agora
  return agora and not antes
end

function JZ.alvo()
  local ok, c = pcall(g_game.getAttackingCreature)
  if ok and c and c:getPosition() then return c end
  return nil
end

-- FONTES
function JZ.fonte(prioridade, nome, f)
  table.insert(JZ.fontes, { p = prioridade, nome = nome, f = f })
  table.sort(JZ.fontes, function(a, b) return a.p < b.p end)
end

local hpAntes = 100
macro(50, function()
  local hp = hppercent()
  -- subiu muito de uma vez: a vida extra ja foi gasta, libera a proxima fuga
  if hp - hpAntes > 50 then JZ.fugaAte = 0 end
  hpAntes = hp

  for _, fonte in ipairs(JZ.fontes) do
    local ok, magia = pcall(fonte.f, hp)
    if not ok then
      if not JZ.falhas[fonte.nome] then
        JZ.falhas[fonte.nome] = true
        warn("Erro em " .. fonte.nome .. ": " .. tostring(magia))
      end
    elseif type(magia) == "string" and magia ~= "" then
      say(magia)
      return
    end
  end
end)

-- CONFIRMACAO: a mensagem laranja diz que a magia saiu
onTalk(function(name, level, mode, text)
  if mode ~= MODO_MAGIA or name ~= JZ.nome then return end
  local dita = norm(text)
  local espera = {}
  local function ver(e, ms)
    if norm(e.msg) ~= dita and norm(e.nome) ~= dita then return false end
    espera[e.nome] = math.max(espera[e.nome] or 0, ms)
    return true
  end
  for _, e in ipairs(cfg.combo) do ver(e, math.max(0, e.cd - 150)) end
  for _, e in ipairs(cfg.especiais) do
    if ver(e, math.max(e.cd, e.auto and e.dur or 0) * 1000) then ativo[norm(e.nome)] = now + e.dur * 1000 end
  end
  for _, e in ipairs(cfg.fugas) do
    if e.on and ver(e, e.cd * 1000) then JZ.marcarFuga(e.nome, e.dur) end
  end
  for nome, ms in pairs(espera) do
    if ms > 0 then JZ.recarregar(nome, ms) end
    tentativas[norm(nome)] = nil
  end
end)

onTextMessage(function(mode, text)
  if text:lower():find("you are dead") then
    ativo = {}
    JZ.fugaAte = 0
    cfg.buffAte = 0
    cfg.mystic.emDefesa = false
    return
  end

  local magia, seg = text:match("[Yy]ou are exhausted in (.-) for:?%s*(%d+)")
  if not magia then return end
  seg = tonumber(seg)
  local k = norm(magia)
  local longa = false
  for _, lista in ipairs({ cfg.especiais, cfg.fugas }) do
    for _, e in ipairs(lista) do
      if norm(e.nome) == k then longa = true end
    end
  end
  -- segundos arredondados atrasariam o combo
  if seg <= 2 and not longa then return end

  -- recarga cheia logo depois de tentar: a fuga saiu, mesmo com a mensagem laranja configurada errada
  if JZ.falta(k) == 0 and tenteiAgora(k) then
    for _, e in ipairs(cfg.fugas) do
      if norm(e.nome) == k and e.cd >= 5 and seg >= e.cd - 2 then JZ.marcarFuga(e.nome, e.dur) end
    end
  end
  JZ.recarregar(k, seg * 1000 + 200)
end)
