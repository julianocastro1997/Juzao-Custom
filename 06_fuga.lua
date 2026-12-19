-- FUGA: uma por vez, na ordem da lista.
-- A proxima so sai se a atual ja acabou e o HP continuar baixo. Na tecla, sai na hora.
setDefaultTab("Main")
local cfg = JZ.cfg

JZ.painel("Fuga", cfg, "fugaOn", function()
  JZ.abrirLista({
    titulo = "Fuga",
    lista = cfg.fugas,
    campos = {
      { id = "nome", tipo = "texto", titulo = "Nome da magia" },
      { id = "msg", tipo = "texto", titulo = "Mensagem em laranja" },
      { id = "hud", tipo = "texto", titulo = "Nome na tela" },
      { id = "tela", tipo = "check", titulo = "Mostrar tempo na tela" },
      { id = "cd", tipo = "barra", titulo = "Cooldown", min = 0, max = 600, suf = "s" },
      { id = "dur", tipo = "barra", titulo = "Tempo ativo (imune)", min = 0, max = 60, suf = "s" },
      { id = "hp", tipo = "barra", titulo = "Usar sozinho com HP em", min = 0, max = 100, suf = "%", zero = "Nao usar sozinho" },
      { id = "tecla", tipo = "tecla", titulo = "Tecla" },
    },
    nova = function(nome) return { nome = nome, msg = nome, hud = nome, cd = 30, dur = 2, hp = 45, tecla = "Nenhuma", tela = true } end,
    resumo = function(e)
      local uso = {}
      if e.hp > 0 then uso[1] = "HP " .. e.hp .. "%" end
      if e.tecla ~= "Nenhuma" then uso[#uso + 1] = e.tecla end
      return e.cd .. "s | " .. (#uso > 0 and table.concat(uso, "+") or "so tempo")
    end,
  })
end)

local function escudoSegurando()
  local ok, r = pcall(hasManaShield)
  return ok and r and manapercent() >= 40
end

JZ.escudoSegurando = escudoSegurando

-- Ainda sobra alguma fuga automatica? (a pedra espera todas)
function JZ.sobraFuga()
  if not cfg.fugaOn then return false end
  for _, e in ipairs(cfg.fugas) do
    if e.on and e.hp > 0 then
      local estado = JZ.estado(e.nome)
      if estado == "pronta" or estado == "espera" then return true end
    end
  end
  return false
end

JZ.fonte(10, "fuga na tecla", function()
  if not cfg.fugaOn then return end
  for _, e in ipairs(cfg.fugas) do
    if e.on and JZ.apertou(e.tecla) then
      local estado = JZ.estado(e.nome)
      if estado ~= "recarga" then
        JZ.pausaCombo = now + 500
        if estado ~= "espera" then
          JZ.tentei(e.nome, false)
          return e.nome
        end
      end
    end
  end
end)

JZ.fonte(11, "fuga automatica", function(hp)
  if not cfg.fugaOn or now < JZ.fugaAte or now < (JZ.pedraTentando or 0) then return end
  if isInPz() or escudoSegurando() then return end
  for _, e in ipairs(cfg.fugas) do
    if e.on and e.hp > 0 and hp <= e.hp then
      local estado = JZ.estado(e.nome)
      if estado == "espera" then return end   -- aguarda a resposta desta antes de pensar na proxima
      if estado == "pronta" then
        JZ.tentei(e.nome, true)
        JZ.pausaCombo = now + 500
        return e.nome
      end
    end
  end
end)
