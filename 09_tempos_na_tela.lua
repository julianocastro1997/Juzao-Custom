-- TEMPOS NA TELA: segure Ctrl e arraste para mudar de lugar.
-- Sem Ctrl o texto nao recebe clique, entao nao atrapalha andar nem mirar.
-- Cada magia, a pedra e o buff tem a propria caixinha "Mostrar tempo na tela" no Config.
local cfg = JZ.cfg
local norm = JZ.norm

local COR_OK, COR_TEMPO, COR_ATIVO = "#00ff00", "#b44cff", "#ffd800"

local function ctrl()
  local ok, r = pcall(function() return modules.corelib.g_keyboard.isCtrlPressed() end)
  return ok and r or false
end

local textos, assinatura = {}, nil

local function criar(item, i)
  local w = setupUI([[
UIWidget
  size: 200 14
  phantom: true
  draggable: true
  focusable: false
  text-align: left
  font: verdana-11px-rounded
]], g_ui.getRootWidget())
  w.botWidget = true
  local pos = cfg.hudPos[item.k] or { x = 120, y = 120 + (i - 1) * 16 }
  w:setPosition({ x = pos.x, y = pos.y })
  w.onDragEnter = function(self, p)
    if not ctrl() then return false end
    self.ref = { x = p.x - self:getX(), y = p.y - self:getY() }
    return true
  end
  w.onDragMove = function(self, p)
    if self.ref then self:setPosition({ x = p.x - self.ref.x, y = p.y - self.ref.y }) end
    return true
  end
  w.onDragLeave = function(self)
    self.ref = nil
    cfg.hudPos[item.k] = { x = self:getX(), y = self:getY() }
    return true
  end
  textos[item.k] = { w = w }
end

macro(100, function()
  local itens, visto = {}, {}
  local function por(nome, hud)
    local k = norm(nome)
    if not visto[k] then visto[k] = true itens[#itens + 1] = { k = k, hud = hud or nome } end
  end
  if cfg.espOn then for _, e in ipairs(cfg.especiais) do if e.on and e.tela then por(e.nome, e.hud) end end end
  if cfg.fugaOn then for _, e in ipairs(cfg.fugas) do if e.on and e.tela then por(e.nome, e.hud) end end end
  if cfg.pedra.on and cfg.pedra.tela then por("rinnegan", "Pedra") end
  if cfg.buffOn and cfg.buffTela and JZ.magiaBuff() then por("_buff", "Buff") end
  local prontos = {}
  for _, extra in ipairs(JZ.hudExtras or {}) do   -- alvo, follow
    local txt, cor = extra.f()
    if txt then prontos[extra.k] = { txt, cor } por(extra.k, "") end
  end

  local chaves = {}
  for _, item in ipairs(itens) do chaves[#chaves + 1] = item.k end
  local nova = table.concat(chaves, "|")
  if nova ~= assinatura then
    assinatura = nova
    for _, t in pairs(textos) do pcall(function() t.w:destroy() end) end
    textos = {}
    for i, item in ipairs(itens) do criar(item, i) end
  end

  local segurando = ctrl()
  for _, item in ipairs(itens) do
    local t = textos[item.k]
    local ativa, falta = JZ.ativa(item.k) / 1000, JZ.falta(item.k) / 1000
    local txt, cor
    if prontos[item.k] then txt, cor = prontos[item.k][1], prontos[item.k][2]
    elseif item.k == "_buff" then
      local resta = cfg.buffAte - os.time()
      if resta > 0 then txt, cor = "Buff: " .. resta .. "s", COR_ATIVO else txt, cor = "Buff: OFF", COR_TEMPO end
    elseif ativa > 0 then txt, cor = string.format("%s: ATIVO %.1fs", item.hud, ativa), COR_ATIVO
    elseif falta > 0 then txt, cor = string.format("%s: %.1fs", item.hud, falta), COR_TEMPO
    else txt, cor = item.hud .. ": OK", COR_OK end
    if t.txt ~= txt then t.w:setText(txt) t.txt = txt end
    if t.cor ~= cor then t.w:setColor(cor) t.cor = cor end
    if t.livre ~= segurando then t.w:setPhantom(not segurando) t.livre = segurando end
  end
end)
