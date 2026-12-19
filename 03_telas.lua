-- TELAS: botoes do painel, janela de lista e janela de edicao (combo, especiais e fuga usam as mesmas)

local cfg = JZ.cfg

JZ.TECLAS = { "Nenhuma", "Space", "Alt", "Shift", "Ctrl", "Tab", "CapsLock" }
for i = 1, 12 do table.insert(JZ.TECLAS, "F" .. i) end
for i = 0, 9 do table.insert(JZ.TECLAS, tostring(i)) end
for c = string.byte("A"), string.byte("Z") do table.insert(JZ.TECLAS, string.char(c)) end
for _, k in ipairs({ "Insert", "Delete", "Home", "End", "PageUp", "PageDown", "Up", "Down", "Left", "Right", "Backspace", "Enter", "Pause" }) do table.insert(JZ.TECLAS, k) end
for i = 0, 9 do table.insert(JZ.TECLAS, "Numpad" .. i) end
for _, k in ipairs({ "`", "'", "-", "=", "[", "]", "\\", ";", ",", ".", "/", "*", "Plus" }) do table.insert(JZ.TECLAS, k) end

-- cima, baixo, esquerda, direita (Bug Map e Stack)
JZ.DIRECOES = {
  ["W A S D"] = { "W", "S", "A", "D" },
  ["Setinhas"] = { "Up", "Down", "Left", "Right" },
  ["Numpad 8 4 6 2"] = { "Numpad8", "Numpad2", "Numpad4", "Numpad6" },
}

local function abrir(otui)
  local w = setupUI(otui, g_ui.getRootWidget())
  w.botWidget = true
  JZ.janelas = JZ.janelas + 1
  w:show() w:raise() w:focus()
  return w
end
local function fechar(w)
  if w.jaFechou then return end
  w.jaFechou = true
  JZ.janelas = math.max(0, JZ.janelas - 1)
  w:hide()
  schedule(50, function() pcall(function() w:destroy() end) end)
  JZ.salvar()
end

-- BOTAO LIGA/DESLIGA COM "CONFIG" (sem aoConfigurar, o botao ocupa a linha toda)
function JZ.painel(titulo, tabela, chave, aoConfigurar)
  local p = setupUI(not aoConfigurar and [[
Panel
  height: 19
  margin-top: 1
  BotSwitch
    id: title
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    text-align: center
]] or [[
Panel
  height: 19
  margin-top: 1
  BotSwitch
    id: title
    anchors.top: parent.top
    anchors.left: parent.left
    text-align: center
    width: 130
  Button
    id: config
    anchors.top: prev.top
    anchors.left: prev.right
    anchors.right: parent.right
    margin-left: 3
    height: 17
    text: Config
]])
  p.title:setText(titulo)
  p.title:setOn(tabela[chave])
  p.title.onClick = function(w)
    tabela[chave] = not tabela[chave]
    w:setOn(tabela[chave])
    JZ.salvar()
  end
  if aoConfigurar then p.config.onClick = aoConfigurar end
  return p
end

-- MONTA OS CAMPOS DE UMA JANELA
-- tipos: texto, barra (min, max, passo, suf), check, tecla (com "opcoes", mostra outra lista)
local ALTURA = { texto = 42, barra = 40, check = 24, tecla = 42 }

local function montar(titulo, campos, botaoEsquerdo, botaoDireito)
  local altura = 90
  local partes = {}
  local acima = "parent.top"
  local function linha(txt) partes[#partes + 1] = txt end
  for _, c in ipairs(campos) do
    altura = altura + ALTURA[c.tipo]
    if c.tipo == "check" then
      linha("  CheckBox\n    id: " .. c.id .. "\n    anchors.top: " .. acima ..
            "\n    anchors.left: parent.left\n    anchors.right: parent.right\n    margin-top: 8\n    height: 16")
    else
      linha("  Label\n    id: l_" .. c.id .. "\n    anchors.top: " .. acima ..
            "\n    anchors.left: parent.left\n    anchors.right: parent.right\n    margin-top: 6")
      local tipo = ({ texto = "TextEdit", barra = "HorizontalScrollBar", tecla = "ComboBox" })[c.tipo]
      linha("  " .. tipo .. "\n    id: " .. c.id .. "\n    anchors.top: l_" .. c.id ..
            ".bottom\n    anchors.left: parent.left\n    anchors.right: parent.right\n    margin-top: 2\n    height: " ..
            (c.tipo == "barra" and 18 or 20))
      if c.tipo == "barra" then
        linha("    minimum: " .. c.min .. "\n    maximum: " .. c.max .. "\n    step: " .. (c.passo or 1))
        linha("  Label\n    id: t_" .. c.id .. "\n    anchors.fill: " .. c.id ..
              "\n    text-align: center\n    color: white\n    phantom: true")
      elseif c.tipo == "tecla" then
        linha("    menu-scroll: true\n    menu-height: 200\n    menu-scroll-step: 25")
      end
    end
    acima = c.id .. ".bottom"
  end
  linha("  Button\n    id: esquerdo\n    anchors.bottom: parent.bottom\n    anchors.left: parent.left\n    width: 125\n    height: 22\n    text: " .. botaoEsquerdo)
  linha("  Button\n    id: direito\n    anchors.bottom: parent.bottom\n    anchors.right: parent.right\n    width: 125\n    height: 22\n    text: " .. botaoDireito)
  return "MainWindow\n  text: " .. titulo .. "\n  size: 290 " .. altura .. "\n\n" .. table.concat(partes, "\n") .. "\n"
end

function JZ.editar(titulo, campos, dados, aoSalvar, aoVoltar)
  local w = abrir(montar(titulo, campos, "Salvar", "Voltar"))
  for _, c in ipairs(campos) do
    local campo = w[c.id]
    local valor = dados[c.id]
    if c.tipo == "check" then
      campo:setText(c.titulo)
      campo:setChecked(valor == true)
    else
      w["l_" .. c.id]:setText(c.titulo)
      if c.tipo == "texto" then
        campo:setText(tostring(valor or ""))
      elseif c.tipo == "tecla" then
        for _, t in ipairs(c.opcoes or JZ.TECLAS) do campo:addOption(t) end
        campo:setCurrentOption(valor or "Nenhuma")
      else
        local texto = w["t_" .. c.id]
        local passo = c.passo or 1
        campo.onValueChange = function(s, v)
          local r = math.floor(v / passo + 0.5) * passo
          if r ~= v then s:setValue(r) return end
          texto:setText((v == 0 and c.zero) or (v .. (c.suf or "")))
        end
        campo:setValue(valor or 0)
        texto:setText((valor == 0 and c.zero) or ((valor or 0) .. (c.suf or "")))
      end
    end
  end
  local function voltar()
    fechar(w)
    if aoVoltar then aoVoltar() end
  end
  w.onEscape = voltar
  w.direito.onClick = voltar
  w.esquerdo.onClick = function()
    local novo = {}
    for _, c in ipairs(campos) do
      local campo = w[c.id]
      if c.tipo == "check" then novo[c.id] = campo:isChecked()
      elseif c.tipo == "texto" then novo[c.id] = campo:getText():trim()
      elseif c.tipo == "tecla" then novo[c.id] = campo:getCurrentOption().text
      else novo[c.id] = campo:getValue() end
    end
    if aoSalvar(novo) == false then return end
    voltar()
  end
end

-- JANELA COM A LISTA DE MAGIAS
local LISTA_OTUI = [[
MainWindow
  size: 320 350

  Label
    id: voc
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    text-align: center
    color: #f0c040

  Button
    id: add
    anchors.top: voc.bottom
    anchors.right: parent.right
    margin-top: 10
    width: 75
    height: 20
    text: Adicionar
  TextEdit
    id: nome
    anchors.top: add.top
    anchors.left: parent.left
    anchors.right: add.left
    margin-right: 4
    height: 20

  Button
    id: fechar
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    height: 20
    text: Fechar

  VerticalScrollBar
    id: scroll
    anchors.top: nome.bottom
    anchors.bottom: fechar.top
    anchors.right: parent.right
    margin-top: 10
    margin-bottom: 8
    step: 14
    pixels-scroll: true
  TextList
    id: lista
    anchors.top: scroll.top
    anchors.bottom: scroll.bottom
    anchors.left: parent.left
    anchors.right: scroll.left
    padding: 2
    vertical-scrollbar: scroll
]]

local LINHA_OTUI = [[
Panel
  height: 18
  margin-top: 1
  CheckBox
    id: on
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: 15
  Button
    id: rem
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: 15
    height: 15
    text: x
  Button
    id: sobe
    anchors.right: rem.left
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 2
    width: 15
    height: 15
    text: ^
  Label
    id: txt
    anchors.left: on.right
    anchors.right: sobe.left
    anchors.verticalCenter: parent.verticalCenter
    margin-left: 4
]]

-- op: titulo, lista, campos, nova(nome), resumo(magia)
function JZ.abrirLista(op)
  local w = abrir(LISTA_OTUI)
  w:setText(op.titulo)
  w.voc:setText(JZ.nome .. (cfg.voc ~= "" and (" - " .. cfg.voc) or ""))

  local function editar(i, dados)
    fechar(w)
    JZ.editar(op.titulo, op.campos, dados, function(novo)
      if novo.nome == "" then return false end
      if novo.msg == "" then novo.msg = novo.nome end
      if novo.hud == "" then novo.hud = novo.nome end
      local e = i and op.lista[i] or { on = true }
      for k, v in pairs(novo) do e[k] = v end
      if not i then table.insert(op.lista, e) end
    end, function() JZ.abrirLista(op) end)
  end

  local function atualizar()
    w.lista:destroyChildren()
    for i, e in ipairs(op.lista) do
      local l = setupUI(LINHA_OTUI, w.lista)
      l.txt:setText(i .. ". " .. e.nome .. " | " .. op.resumo(e))
      l.txt:setTooltip("2 cliques para editar")
      l.txt:setPhantom(false)
      local function abrirEste() editar(i, e) return true end
      l.txt.onDoubleClick = abrirEste
      l.onDoubleClick = abrirEste
      l.on:setChecked(e.on)
      l.on.onCheckChange = function(_, v) e.on = v end
      l.sobe.onClick = function()
        if i > 1 then
          op.lista[i], op.lista[i - 1] = op.lista[i - 1], op.lista[i]
          atualizar()
        end
      end
      l.rem.onClick = function()
        table.remove(op.lista, i)
        atualizar()
      end
    end
  end

  w.onEscape = function() fechar(w) end
  w.fechar.onClick = function() fechar(w) end
  w.add.onClick = function()
    local nome = w.nome:getText():trim()
    if nome ~= "" then editar(nil, op.nova(nome)) end
  end
  atualizar()
end
