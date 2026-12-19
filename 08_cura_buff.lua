-- CURA, SENZU, HASTE E BUFF
local cfg = JZ.cfg
local norm = JZ.norm

-- A magia de cura vem da vocacao. Para mudar a de alguma, edite esta lista.
local CURA_PADRAO = "Big Regeneration"
local CURAS = {
  ["majin buu"] = "Majin Regeneration", ["android 21"] = "Majin Regeneration", ["uub"] = "Majin Regeneration",
  ["brolly"] = "Sayajin Regeneration", ["raditz"] = "Sayajin Regeneration", ["turles"] = "Sayajin Regeneration",
  ["bardock"] = "Sayajin Regeneration", ["cumber"] = "Sayajin Regeneration",
  ["cell"] = "Namekian Regeneration", ["namekjin"] = "Namekian Regeneration",
  ["picolo"] = "Namekian Regeneration",
}
local EMERGENCIA = { ["shenron"] = { magia = "Omega Regeneration", hp = 45, cd = 2000 } }

local BUFF_PADRAO = "Ultimate Power Up"
local BUFFS = {
  ["jiren"] = "Justice Aura", ["kagome"] = "Kinzoku no Kawa", ["kefla"] = "Ultimate Fusion Energy",
  ["toppo"] = "Hakaishin Aura", ["topo"] = "Hakaishin Aura", ["tapion"] = "Konackjin Power",
  ["kame"] = "Kame Power", ["android 21"] = "Body Manipulation", ["black goku"] = "Kaislash",
  ["goku black"] = "Kaislash", ["shenron"] = "Omega Power", ["cumber"] = "Evil Aura", ["gohan"] = "Mystic Mode",
}
local SEM_BUFF = { ["vegeto"] = true, ["broly super"] = true, ["king vegeta"] = true }

local function voc() return norm(cfg.voc) end
local function magiaCura()
  return CURAS[voc()] or CURA_PADRAO
end
local function magiaBuff()
  if norm(cfg.buffMagia) ~= "" then return cfg.buffMagia end
  if cfg.voc == "" or SEM_BUFF[voc()] then return nil end
  return BUFFS[voc()] or BUFF_PADRAO
end

JZ.magiaBuff = magiaBuff

setDefaultTab("Main")
JZ.painel("Buff", cfg, "buffOn", function()
  JZ.editar("Buff", {
    { id = "buffMagia", tipo = "texto", titulo = "Magia (vazio = da vocacao)" },
    { id = "buffDur", tipo = "barra", titulo = "Duracao", min = 5, max = 600, suf = "s" },
    { id = "buffTela", tipo = "check", titulo = "Mostrar tempo na tela" },
  }, cfg, function(novo)
    cfg.buffTela = novo.buffTela
    if novo.buffMagia ~= cfg.buffMagia or novo.buffDur ~= cfg.buffDur then
      cfg.buffMagia, cfg.buffDur, cfg.buffAte = novo.buffMagia, novo.buffDur, 0
    end
  end)
end)

-- ABA HP
setDefaultTab("HP")

local CHECK = [[
Panel
  height: 18
  margin-top: 5
  CheckBox
    id: check
    anchors.fill: parent
]]
local BARRA = [[
Panel
  height: 20
  margin-top: 2
  HorizontalScrollBar
    id: scroll
    anchors.fill: parent
    step: 1
  Label
    id: text
    anchors.fill: parent
    text-align: center
    color: white
    phantom: true
]]

local function check(chave, titulo)
  local w = setupUI(CHECK)
  w.check:setText(titulo)
  w.check:setChecked(cfg[chave])
  w.check.onCheckChange = function(_, v) cfg[chave] = v end
end
local function barra(chave, titulo, min, max, passo)
  local w = setupUI(BARRA)
  w.scroll:setMinimum(min)
  w.scroll:setMaximum(max)
  w.scroll:setStep(passo or 1)
  w.scroll:setValue(cfg[chave])
  w.text:setText(titulo .. cfg[chave])
  w.scroll.onValueChange = function(s, v)
    local r = math.floor(v / (passo or 1) + 0.5) * (passo or 1)
    if r ~= v then s:setValue(r) return end
    cfg[chave] = v
    w.text:setText(titulo .. v)
  end
end
local function texto(chave, numero)
  UI.TextEdit(tostring(cfg[chave]), function(_, t)
    if numero then
      if tonumber(t) then cfg[chave] = tonumber(t) end
    else
      cfg[chave] = t
    end
  end)
end

local rotulo = UI.Label("")
local function atualizarRotulo()
  rotulo:setText((cfg.voc ~= "" and cfg.voc or "Vocacao...") .. ": " .. magiaCura())
end
table.insert(JZ.aoMudarVoc, atualizarRotulo)
atualizarRotulo()

check("curaOn", "Regeneracao")
barra("curaHp", "HP %: ", 1, 100)
UI.Separator()
check("hpOn", "Senzu de vida (id)")
texto("hpId", true)
barra("hpPct", "HP %: ", 1, 100)
barra("hpDelay", "Espera extra: ", 0, 3000, 50)
UI.Separator()
check("manaOn", "Senzu de mana (id)")
texto("manaId", true)
barra("manaPct", "Mana %: ", 1, 100)
barra("manaDelay", "Espera extra: ", 0, 3000, 50)
UI.Separator()
check("hasteOn", "Haste")
texto("hasteMagia")

-- CURA
local ultimaCura, ultimaForte = -10000, -10000
JZ.fonte(30, "cura", function(hp)
  if not cfg.curaOn then return end
  local forte = EMERGENCIA[voc()]
  if forte and hp <= forte.hp and now - ultimaForte >= forte.cd then
    ultimaForte, ultimaCura = now, now
    return forte.magia
  end
  if hp <= cfg.curaHp and now - ultimaCura >= 500 then
    ultimaCura = now
    return magiaCura()
  end
end)

-- SENZU
local SENZU_EXAUSTO = 1250
local ultimoUso = {}
local function usarSenzu(id, extra)
  if not id or id <= 0 or now - (ultimoUso[id] or -10000) < SENZU_EXAUSTO + extra then return false end
  ultimoUso[id] = now
  g_game.useInventoryItemWith(id, player, 0)
  return true
end
macro(50, function()
  if now < JZ.pedraTentando then return end
  if cfg.hpOn and hppercent() <= cfg.hpPct and usarSenzu(cfg.hpId, cfg.hpDelay) then return end
  if cfg.manaOn and manapercent() <= cfg.manaPct then usarSenzu(cfg.manaId, cfg.manaDelay) end
end)

-- HASTE: paralisado passa na frente dos especiais automaticos
local hasteIcone, ultimoHaste = false, -100000
local function tentarHaste(urgente)
  if not cfg.hasteOn or norm(cfg.hasteMagia) == "" then return end
  local okP, paralisado = pcall(isParalyzed)
  paralisado = okP and paralisado
  if urgente and not paralisado then return end
  local okH, tem = pcall(hasHaste)
  if okH and tem then hasteIcone = true return end
  if not hasteIcone and not paralisado and now - ultimoHaste < 58000 then return end
  if now - ultimoHaste < 1000 then return end
  ultimoHaste = now
  return cfg.hasteMagia
end
JZ.fonte(55, "haste paralisado", function() return tentarHaste(true) end)
JZ.fonte(90, "haste", function() return tentarHaste(false) end)

-- BUFF
local ultimoBuff = -10000
onTalk(function(name, level, mode, text)
  if mode ~= 44 or name ~= JZ.nome then return end
  local b = magiaBuff()
  if b and norm(text) == norm(b) then cfg.buffAte = os.time() + cfg.buffDur end
end)
JZ.fonte(80, "buff", function()
  if not cfg.buffOn or isInPz() or now - ultimoBuff < 2000 then return end
  if os.time() < cfg.buffAte - 2 then return end
  local b = magiaBuff()
  if not b or JZ.falta(b) > 0 then return end
  ultimoBuff = now
  return b
end)
