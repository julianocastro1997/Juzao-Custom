-- ATUALIZADOR: ao ligar o bot, confere no GitHub se ha versao nova.
-- Tem que ser o primeiro arquivo e nao depender de nenhum outro: assim conserta ate uma versao que saiu com erro.
-- Nunca mexe na pasta storage. Com o arquivo "dono.txt" na pasta, nao atualiza (PC de quem faz a custom).
local URL = "https://raw.githubusercontent.com/julianocastro1997/Juzao-Custom/main/"
local PASTA = (configDir:gsub("/$", "")) .. "/"

local function ler(nome)
  if not g_resources.fileExists(PASTA .. nome) then return nil end
  local ok, txt = pcall(function() return g_resources.readFileContents(PASTA .. nome) end)
  return ok and txt or nil
end

-- confere se o arquivo chegou inteiro
local function soma(txt)
  local a, b = 1, 0
  for i = 1, #txt do
    a = (a + txt:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return b * 65536 + a
end

-- so arquivos da custom: .lua na pasta e .png na pasta seta
local function permitido(nome)
  return nome:match("^[%w_%-]+%.lua$") ~= nil or nome:match("^seta/[%w_%-]+%.png$") ~= nil
end

-- primeira linha "JUZAO <versao>", depois "<tamanho> <soma> <arquivo>", e "FIM"
local function lista(txt)
  if type(txt) ~= "string" then return nil end
  local versao = tonumber(txt:match("^JUZAO (%d+)\r?\n"))
  if not versao or not txt:find("\nFIM%s*$") then return nil end
  local arquivos, nomes = {}, {}
  for tam, s, nome in txt:gmatch("\n(%d+) (%d+) ([^\r\n]+)") do
    if not permitido(nome) then return nil end
    arquivos[#arquivos + 1] = { nome = nome, tam = tonumber(tam), soma = tonumber(s) }
    nomes[nome] = true
  end
  if #arquivos == 0 or not nomes["00_atualizar.lua"] then return nil end
  return versao, arquivos, nomes
end

local function confere(txt, a) return type(txt) == "string" and #txt == a.tam and soma(txt) == a.soma end

local minhaVersao, meusArquivos = lista(ler("versao.txt"))

if storage.juzaoAtualizou then
  info("JUZAO: atualizado para a versao " .. tostring(storage.juzaoAtualizou))
  storage.juzaoAtualizou = nil
end

local function gravar(txtVersao, versao, nomes, baixados)
  if not g_resources.directoryExists(PASTA .. "seta") then g_resources.makeDir(PASTA .. "seta") end
  for _, b in ipairs(baixados) do
    g_resources.writeFileContents(PASTA .. b.a.nome, b.txt)
    if not confere(ler(b.a.nome), b.a) then return false end
  end
  -- arquivo que nao existe mais na versao nova fica vazio
  for _, a in ipairs(meusArquivos or {}) do
    if not nomes[a.nome] and a.nome:find("%.lua$") then g_resources.writeFileContents(PASTA .. a.nome, "-- removido\n") end
  end
  -- a versao e gravada por ultimo: se algo parar no meio, tenta tudo de novo na proxima vez
  g_resources.writeFileContents(PASTA .. "versao.txt", txtVersao)
  return lista(ler("versao.txt")) == versao
end

local function atualizar(txtVersao, versao, arquivos, nomes)
  local baixar, baixados = {}, {}
  for _, a in ipairs(arquivos) do
    if not confere(ler(a.nome), a) then baixar[#baixar + 1] = a end
  end
  local function proximo(i)
    local a = baixar[i]
    if not a then
      if not gravar(txtVersao, versao, nomes, baixados) then
        warn("JUZAO: nao consegui gravar a atualizacao.")
        return
      end
      if JZ and JZ.salvar then pcall(JZ.salvar) end
      storage.juzaoAtualizou = versao
      reload()
      return
    end
    HTTP.get(URL .. a.nome .. "?v=" .. versao, function(txt, erro)
      -- chegou errado ou com erro de escrita: larga tudo, nada foi trocado ainda
      if erro or not confere(txt, a) then return end
      if a.nome:find("%.lua$") and not pcall(load, txt) then
        warn("JUZAO: a versao " .. versao .. " veio com erro em " .. a.nome .. ". Continuei na atual.")
        return
      end
      baixados[#baixados + 1] = { a = a, txt = txt }
      proximo(i + 1)
    end)
  end
  proximo(1)
end

if not g_resources.fileExists(PASTA .. "dono.txt") then
  pcall(function()
    HTTP.get(URL .. "versao.txt?t=" .. os.time(), function(txt, erro)
      if erro then return end
      local versao, arquivos, nomes = lista(txt)
      if versao and versao > (minhaVersao or 0) then atualizar(txt, versao, arquivos, nomes) end
    end)
  end)
end
