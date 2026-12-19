-- ESPECIAIS: na tecla (segurando, tenta ate sair) ou automatico
setDefaultTab("Main")
local cfg = JZ.cfg

JZ.painel("Especiais", cfg, "espOn", function()
  JZ.abrirLista({
    titulo = "Especiais",
    lista = cfg.especiais,
    campos = {
      { id = "nome", tipo = "texto", titulo = "Nome da magia" },
      { id = "msg", tipo = "texto", titulo = "Mensagem em laranja" },
      { id = "hud", tipo = "texto", titulo = "Nome na tela" },
      { id = "tela", tipo = "check", titulo = "Mostrar tempo na tela" },
      { id = "cd", tipo = "barra", titulo = "Cooldown", min = 0, max = 600, suf = "s" },
      { id = "dur", tipo = "barra", titulo = "Tempo ativo / trapado", min = 0, max = 180, suf = "s" },
      { id = "tecla", tipo = "tecla", titulo = "Tecla" },
      { id = "auto", tipo = "check", titulo = "Usar sozinho" },
      { id = "alvoHp", tipo = "barra", titulo = "Sozinho so com HP do alvo ate", min = 1, max = 100, suf = "%" },
      { id = "soPlayer", tipo = "check", titulo = "Sozinho so em jogador" },
      { id = "semAlvo", tipo = "check", titulo = "Sozinho mesmo sem alvo (buff)" },
      { id = "reta", tipo = "check", titulo = "So em linha reta (canudo)" },
    },
    nova = function(nome)
      return { nome = nome, msg = nome, hud = nome, cd = 10, dur = 0, tecla = "Nenhuma", auto = false,
               alvoHp = 100, soPlayer = true, semAlvo = false, reta = false, tela = true }
    end,
    resumo = function(e)
      local uso = {}
      if e.tecla ~= "Nenhuma" then uso[1] = e.tecla end
      if e.auto then uso[#uso + 1] = "AUTO" end
      return e.cd .. "s | " .. (#uso > 0 and table.concat(uso, "+") or "so tempo")
    end,
  })
end)

-- Canudo: alvo perto e alinhado. Vira para o lado do alvo e so libera depois de virado.
local function alinhado(alvo)
  if not alvo then return false end
  local a, b = player:getPosition(), alvo:getPosition()
  if a.z ~= b.z then return false end
  local dx, dy = b.x - a.x, b.y - a.y
  local longe, lado = math.max(math.abs(dx), math.abs(dy)), math.min(math.abs(dx), math.abs(dy))
  if longe == 0 or longe > 4 or lado > 1 then return false end
  local quero
  if math.abs(dx) >= math.abs(dy) then quero = dx > 0 and 1 or 3 else quero = dy > 0 and 2 or 0 end
  local olhando = player:getDirection()
  if olhando > 3 then olhando = olhando < 6 and 1 or 3 end
  if olhando ~= quero then turn(quero) return false end
  return true
end

JZ.fonte(50, "especial na tecla", function()
  if not cfg.espOn then return end
  for _, e in ipairs(cfg.especiais) do
    if e.on and JZ.apertou(e.tecla) then
      local estado = JZ.estado(e.nome)
      if estado ~= "recarga" then
        JZ.pausaCombo = now + 500
        if estado ~= "espera" and (not e.reta or alinhado(JZ.alvo())) then
          JZ.tentei(e.nome, false)
          return e.nome
        end
      end
    end
  end
end)

JZ.fonte(60, "especial automatico", function()
  if not cfg.espOn or isInPz() then return end
  local alvo = now >= JZ.stackAte and JZ.alvo() or nil   -- nao gasta no alvo do stack
  for _, e in ipairs(cfg.especiais) do
    if e.on and e.auto then
      local serve = e.semAlvo
      if not serve and alvo then
        serve = (not e.soPlayer or alvo:isPlayer()) and alvo:getHealthPercent() <= e.alvoHp
      end
      if serve and JZ.estado(e.nome) == "pronta" and (not e.reta or alinhado(alvo)) then
        JZ.tentei(e.nome, true)
        JZ.pausaCombo = now + 300
        return e.nome
      end
    end
  end
end)
