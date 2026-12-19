-- COMBO: roda as magias da lista em ordem, enquanto estiver atacando
setDefaultTab("Main")
local cfg = JZ.cfg

JZ.painel("Combo", cfg, "comboOn", function()
  JZ.abrirLista({
    titulo = "Combo",
    lista = cfg.combo,
    campos = {
      { id = "nome", tipo = "texto", titulo = "Nome da magia" },
      { id = "msg", tipo = "texto", titulo = "Mensagem em laranja" },
      { id = "cd", tipo = "barra", titulo = "Cooldown", min = 0, max = 20000, passo = 50, suf = "ms" },
      { id = "dist", tipo = "barra", titulo = "Distancia maxima do alvo", min = 1, max = 10 },
    },
    nova = function(nome) return { nome = nome, msg = nome, cd = 500, dist = 10 } end,
    resumo = function(e) return string.format("CD: %.2fs", e.cd / 1000) end,
  })
end)

local proxima, ultimo = 1, 0

JZ.fonte(100, "combo", function()
  if not cfg.comboOn or now < JZ.pausaCombo or now - ultimo < 100 or isInPz() then return end
  local alvo = JZ.alvo()
  if not alvo then return end
  local total = #cfg.combo
  if total == 0 then return end
  local dist = getDistanceBetween(player:getPosition(), alvo:getPosition())
  if proxima > total then proxima = 1 end
  for passo = 0, total - 1 do
    local i = (proxima - 1 + passo) % total + 1
    local e = cfg.combo[i]
    if e.on and dist <= (e.dist or 10) and JZ.falta(e.nome) == 0 then
      proxima = i + 1
      ultimo = now
      return e.nome
    end
  end
end)
