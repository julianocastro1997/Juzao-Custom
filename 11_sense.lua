-- SENSE: uma tecla para o ultimo alvo, outra para o ultimo nome que voce digitou. Seta em volta do personagem.
setDefaultTab("Main")
local s = JZ.cfg.sense

JZ.painel("Sense", s, "on", function()
  JZ.editar("Sense", {
    { id = "magia", tipo = "texto", titulo = "Magia" },
    { id = "teclaAlvo", tipo = "tecla", titulo = "Tecla: ultimo alvo atacado" },
    { id = "teclaUltimo", tipo = "tecla", titulo = "Tecla: ultimo nome digitado" },
    { id = "tempo", tipo = "barra", titulo = "Mostrar a seta por", min = 1, max = 60, suf = "s" },
  }, s, function(novo)
    if novo.magia == "" then return false end
    for k, v in pairs(novo) do s[k] = v end
  end)
end)

local ultimoNome, pedido, doBotAte = nil, nil, 0

macro(50, function()
  if not s.on then return end
  local nome
  if JZ.toque("senseAlvo", s.teclaAlvo) then nome = JZ.ultimoAlvo end
  if JZ.toque("senseUltimo", s.teclaUltimo) then nome = ultimoNome end
  if nome then pedido = nome end
end)

JZ.fonte(52, "sense", function()
  if not pedido then return end
  local nome = pedido
  pedido = nil
  doBotAte = now + 1500
  return s.magia .. ' "' .. nome .. '"'
end)

onTalk(function(name, level, mode, text)
  if name ~= JZ.nome or now < doBotAte then return end
  local nome = text:match('^%s*[Ss][Ee][Nn][Ss][Ee]:?%s*"?(.-)"?%s*$')
  if nome and nome ~= "" then ultimoNome = nome end
end)

-- RESPOSTA DO SERVIDOR
local FRASES = { "is very far to the", "is far to the", "is to the", "is standing", "is above", "is below", "is on a" }
local LADOS = { "north-east", "north-west", "south-east", "south-west", "north", "south", "east", "west" }
local resultado

onTextMessage(function(mode, text)
  if not s.on then return end
  local baixo = text:lower()
  local inicio
  for _, frase in ipairs(FRASES) do
    local i = baixo:find(frase, 1, true)
    if i and (not inicio or i < inicio) then inicio = i end
  end
  if not inicio then return end
  local nome = text:sub(1, inicio - 1):trim()
  if nome == "" then return end
  if now >= doBotAte then ultimoNome = nome end

  local resto = baixo:sub(inicio)
  local r = { quando = now }
  for _, lado in ipairs(LADOS) do
    if resto:find(lado, 1, true) then r.lado = lado break end
  end
  resultado = r
end)

-- SETA: uma imagem pronta para cada direcao, na pasta "seta"
local TAMANHO = 80
local PASTA = configDir:gsub("/$", "") .. "/seta/"
local D = 0.707
local VETOR = {
  ["north"] = { 0, -1 }, ["south"] = { 0, 1 }, ["east"] = { 1, 0 }, ["west"] = { -1, 0 },
  ["north-east"] = { D, -D }, ["north-west"] = { -D, -D }, ["south-east"] = { D, D }, ["south-west"] = { -D, D },
}

local seta = setupUI([[
UIWidget
  size: 80 80
  phantom: true
  focusable: false
  image-smooth: true
]], g_ui.getRootWidget())
seta.botWidget = true
seta:hide()

local mostrada
macro(100, function()
  local r = resultado
  if not s.on or not r or not r.lado or now - r.quando > s.tempo * 1000 then
    seta:hide()
    return
  end
  if mostrada ~= r.lado then
    mostrada = r.lado
    seta:setImageSource(PASTA .. r.lado .. ".png")
  end
  local mapa = modules.game_interface.getMapPanel()
  local cx, cy = mapa:getX() + mapa:getWidth() / 2, mapa:getY() + mapa:getHeight() / 2
  local raio = math.min(mapa:getWidth(), mapa:getHeight()) * 0.12
  local v = VETOR[r.lado]
  seta:setPosition({ x = math.floor(cx + v[1] * raio - TAMANHO / 2), y = math.floor(cy + v[2] * raio - TAMANHO / 2) })
  seta:show()
end)
