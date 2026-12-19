-- DADOS DO PERSONAGEM
-- Cada personagem tem o proprio arquivo em storage/<mundo>/<nome>.lua.
-- Um cliente so grava no arquivo do personagem dele, por isso varios clientes abertos nao se misturam.
-- Na primeira vez de cada personagem, os ajustes sao importados do /elfo_scripts (so leitura).

JZ = { fontes = {}, falhas = {} }

local BASE = (configDir:gsub("/$", ""))
local ELFO = "/elfo_scripts/storage"

local function limpar(txt) return ((txt or ""):gsub("[^%w%s_%-]", ""):gsub("^%s+", ""):gsub("%s+$", "")) end

JZ.nome = g_game.getCharacterName() or ""
local mundo = limpar(g_game.getWorldName())
if mundo == "" then mundo = "mundo" end
local PASTA = BASE .. "/storage/" .. mundo
local ARQUIVO = PASTA .. "/" .. limpar(JZ.nome) .. ".lua"
local ARQUIVO_BAK = PASTA .. "/" .. limpar(JZ.nome) .. ".bak"

function JZ.norm(txt)
  return ((txt or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "))
end

local function serializar(v, nivel)
  local t = type(v)
  if t == "string" then return string.format("%q", v) end
  if t == "number" or t == "boolean" then return tostring(v) end
  if t ~= "table" or nivel > 10 then return "nil" end
  local chaves = {}
  for k in pairs(v) do
    if type(k) == "string" or type(k) == "number" then chaves[#chaves + 1] = k end
  end
  table.sort(chaves, function(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
  end)
  local partes = {}
  for _, k in ipairs(chaves) do
    local nomeChave = type(k) == "string" and string.format("[%q]", k) or ("[" .. k .. "]")
    partes[#partes + 1] = nomeChave .. "=" .. serializar(v[k], nivel + 1)
  end
  return "{" .. table.concat(partes, ",\n") .. "}"
end

local function ler(arquivo, prefixo)
  if not g_resources.fileExists(arquivo) then return nil end
  local ok, t = pcall(function()
    return load(prefixo .. g_resources.readFileContents(arquivo))()
  end)
  if ok and type(t) == "table" then return t end
  return nil
end

local PADRAO = {
  voc = "",
  comboOn = true, combo = {},
  espOn = true, especiais = {},
  fugaOn = true, fugas = {},
  hudPos = {},
  cds = {},
  curaOn = true, curaHp = 99,
  hpOn = true, hpId = 3587, hpPct = 70, hpDelay = 0,
  manaOn = true, manaId = 3587, manaPct = 35, manaDelay = 0,
  hasteOn = true, hasteMagia = "Super Speed",
  buffOn = true, buffMagia = "", buffDur = 60, buffAte = 0, buffTela = false,
  mystic = { on = false, defHp = 20, defMagia = "Mystic Defense",
             kaiOn = true, kaiHp = 100, kaiParado = 300, kaiMagia = "Mystic Kai", emDefesa = false },
  pedra = { on = false, item = 3062, hp = 35, dur = 10, tecla = "Nenhuma", tela = true },
  alvo = { on = false },
  follow = { on = false, tecla = "PageDown", soPlayer = true, teleport = true, shunkanido = true, tela = true },
  sense = { on = false, magia = "sense", teclaAlvo = "T", teclaUltimo = "V", tempo = 30 },
  escada = { on = false, tecla = "Space" },
  bugmap = { on = false, modo = "Setinhas" },
  stack = { on = false, tecla = "Shift", modo = "W A S D", teleport = true, shunkanido = true, outros = false },
  stacktp = { on = false, tecla = "Space", teleport = true, shunkanido = true, outros = true },
  warp = { on = false, tecla1 = "1", tecla2 = "2", stack = true },
  antipush = { on = false },
  party = { on = false },
  comer = { on = false },
  juntar = { on = false },
  runar = { on = false },
}

local function completar(destino, padrao)
  for k, v in pairs(padrao) do
    if type(v) == "table" then
      if type(destino[k]) ~= "table" then destino[k] = {} end
      completar(destino[k], v)
    elseif destino[k] == nil then
      destino[k] = v
    end
  end
end

-- IMPORTACAO DO ELFO_SCRIPTS
local function num(v, padrao) return tonumber(v) or padrao end

local function tecla(v)
  if type(v) ~= "string" or v == "" or v == "AUTO" or v == "None" then return "Nenhuma" end
  return v
end

local function base(e)
  local nome = JZ.norm(e.spellName)
  local msg = JZ.norm(e.orangeMsg)
  return {
    on = e.enabled == true,
    nome = nome,
    msg = msg ~= "" and msg or nome,
    hud = type(e.showMsg) == "string" and e.showMsg ~= "" and e.showMsg or nome,
    cd = num(e.cooldownTotal, 0),
    dur = num(e.activeTotal, 0),
    tecla = tecla(e.key),
  }
end

local function importar(d)
  local c = {}
  c.voc = type(d.vocation) == "string" and d.vocation or ""

  local combo = d.comboConfig
  if type(combo) == "table" and type(combo.spells) == "table" then
    c.comboOn = combo.enabled == true
    c.combo = {}
    for _, e in ipairs(combo.spells[combo.selected_type or "Combo 1"] or {}) do
      if type(e.spellName) == "string" and JZ.norm(e.spellName) ~= "" then
        local n = base(e)
        table.insert(c.combo, { on = n.on, nome = n.nome, msg = n.msg, cd = num(e.cooldownTotal, 0), dist = num(e.distance, 10) })
      end
    end
  end

  local esp = d.especiaisConfig
  if type(esp) == "table" and type(esp.spells) == "table" then
    c.espOn = esp.enabled == true
    c.fugaOn = esp.enabled == true
    c.especiais, c.fugas, c.hudPos = {}, {}, {}
    for _, tipo in ipairs({ "Fugas", "Traps", "Retas", "Outros", "Buffs" }) do
      for _, e in ipairs(esp.spells[tipo] or {}) do
        if type(e.spellName) == "string" and JZ.norm(e.spellName) ~= "" then
          local n = base(e)
          local pct = num(e.percent, 0)
          if tipo == "Fugas" then
            -- "100" e "AUTO" sem porcentagem querem dizer automatico: 45%, o mesmo valor do fuga_ordenada
            n.hp = (pct == 100 or (pct == 0 and e.key == "AUTO")) and 45 or pct
            table.insert(c.fugas, n)
          else
            n.reta = tipo == "Retas"
            n.semAlvo = tipo == "Buffs"
            n.soPlayer = true
            n.alvoHp = pct > 0 and pct or 100
            n.auto = pct > 0 or (e.key == "AUTO" and tipo ~= "Outros")
            table.insert(c.especiais, n)
          end
          if type(e.pos) == "table" and tonumber(e.pos.x) and tonumber(e.pos.y) then
            c.hudPos[n.nome] = { x = e.pos.x, y = e.pos.y }
          end
        end
      end
    end
  end

  local barras = type(d.scrollBars) == "table" and d.scrollBars or {}
  local marcas = type(d.checkBoxs) == "table" and d.checkBoxs or {}
  c.curaHp = num(barras.regenPercent)
  c.hpOn, c.hpId, c.hpPct = marcas.healthSenzu, num(d.healthSenzuId), num(barras.healthSenzu)
  c.manaOn, c.manaId, c.manaPct = marcas.manaSenzu, num(d.manaSenzuId), num(barras.manaSenzu)
  c.hasteMagia = type(d.hasteSpell) == "string" and JZ.norm(d.hasteSpell) or nil

  local m = d.configMystic
  if type(m) == "table" then
    c.mystic = { on = m.macroActive == true, defHp = num(m.defenseCast), defMagia = m.defenseSpell,
                 kaiOn = m.enabledKai == true, kaiHp = num(m.kaiCast), kaiMagia = m.kaiSpell }
  end
  return c
end

-- CARREGAR
for _, dir in ipairs({ BASE .. "/storage", PASTA }) do
  if not g_resources.directoryExists(dir) then g_resources.makeDir(dir) end
end

local podeSalvar = true
local cfg = ler(ARQUIVO, "return ")
if cfg then
  g_resources.writeFileContents(ARQUIVO_BAK, g_resources.readFileContents(ARQUIVO))
elseif g_resources.fileExists(ARQUIVO) then
  -- arquivo estragado: guarda uma copia e volta para o ultimo que abriu certo
  g_resources.writeFileContents(PASTA .. "/" .. limpar(JZ.nome) .. "_estragado.txt", g_resources.readFileContents(ARQUIVO))
  cfg = ler(ARQUIVO_BAK, "return ")
  warn("Ajustes estragados. " .. (cfg and "Voltei para a ultima copia boa." or "Comecei do zero."))
end

if not cfg then
  local elfo = ler(ELFO .. "/" .. mundo .. "/" .. JZ.nome .. ".lua", "return ")
  if elfo then
    local ok, r = pcall(importar, elfo)
    if ok then
      cfg = r
    else
      warn("Nao consegui importar do elfo_scripts: " .. tostring(r))
    end
  end
  cfg = cfg or {}
end
-- "tela" = mostrar o tempo na tela. Quem tinha a antiga caixinha geral desligada comeca com tudo desmarcado.
local mostrar = cfg.hudOn ~= false
cfg.hudOn = nil
if not mostrar then cfg.pedra = cfg.pedra or {} cfg.pedra.tela = false end
-- ajustes que nao existem mais
cfg.abrirBag, cfg.virar, cfg.nored, cfg.gold, cfg.zoom = nil, nil, nil, nil, nil
for _, k in ipairs({ "antipush", "party", "comer", "juntar" }) do
  if type(cfg[k]) == "table" then cfg[k] = { on = cfg[k].on == true } end
end
if type(cfg.alvo) == "table" then cfg.alvo.tela = nil end
if type(cfg.bugmap) == "table" and cfg.bugmap.wasd ~= nil then
  if cfg.bugmap.wasd then cfg.bugmap.modo = "W A S D" end
  cfg.bugmap.wasd = nil
end
completar(cfg, PADRAO)
for _, lista in ipairs({ cfg.especiais, cfg.fugas }) do
  for _, e in ipairs(lista) do
    if e.tela == nil then e.tela = mostrar end
  end
end
JZ.cfg = cfg

if JZ.nome == "" then podeSalvar = false end
local ultimo = nil
function JZ.salvar()
  if not podeSalvar then return end
  local txt = serializar(cfg, 0)
  if txt == ultimo then return end
  g_resources.writeFileContents(ARQUIVO, txt)
  ultimo = txt
end
JZ.salvar()
macro(2000, function() JZ.salvar() end)

-- VOCACAO: fica gravada, entao a custom ja carrega sabendo qual e.
JZ.aoMudarVoc = {}
onTextMessage(function(mode, text)
  local voc = text:match("[Yy]ou see yourself%. [Yy]ou are (.-)%.")
  if not voc then return end
  voc = voc:gsub("%s+and%s.*$", "")
  if voc == "" or voc == cfg.voc then return end
  cfg.voc = voc
  for _, f in ipairs(JZ.aoMudarVoc) do f() end
end)

local ultimoLook = -10000
macro(500, function()
  if cfg.voc ~= "" or now - ultimoLook < 3000 then return end
  if not player or player:isWalking() then return end
  ultimoLook = now
  g_game.look(player)
end)
