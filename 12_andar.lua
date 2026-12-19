-- AUTO ESCADA E BUG MAP
setDefaultTab("Main")
local cfg = JZ.cfg
local e, b = cfg.escada, cfg.bugmap

local function guardar(destino)
  return function(novo) for k, v in pairs(novo) do destino[k] = v end end
end
local function conjunto(lista)
  local c = {}
  for _, v in ipairs(lista) do c[v] = true end
  return c
end

-- AUTO ESCADA: segurando a tecla, vai para a escada, porta ou passagem mais perto
JZ.painel("Auto Escada", e, "on", function()
  JZ.editar("Auto Escada", {
    { id = "tecla", tipo = "tecla", titulo = "Segurar a tecla" },
  }, e, guardar(e))
end)

local BURACO, CORDA = 432, 3003
local ESCADAS = conjunto({
  432, 1949, 469, 1067, 385, 1956, 1952, 1954, 1950, 1080, 595, 566, 1977, 414, 1958, 1948, 7771, 5542, 8657,
  437, 438, 605, 604, 6129, 4826, 4824, 6915, 5258, 1968, 435, 265,
})
local PORTAS = conjunto({
  1666, 1664, 6262, 6905, 1680, 5291, 1678, 1648, 1646, 6264, 1655, 1654, 1656, 8365, 6896, 7727, 5293, 8263,
  5102, 8367, 5111, 7725, 8265,
})
-- lugares do mapa em que se clica no chao
local CLIQUES = conjunto({ "880 730 11", "1224 977 10", "1216 975 8" })
local BECOS = conjunto({
  "1888 531 7", "663 706 4", "627 715 4", "628 716 4", "629 717 4", "644 721 2", "645 720 2", "646 719 2",
  "639 704 2", "640 705 2", "641 706 2", "661 711 2", "662 712 2", "663 713 2", "639 704 5", "640 705 5",
  "641 706 5", "665 704 5", "664 705 5", "663 706 5", "639 704 4", "640 705 4", "641 706 4", "665 704 4",
  "664 705 4", "932 1133 10", "933 1133 10", "934 1133 10", "914 1133 10", "913 1133 10", "912 1133 10",
  "893 1131 10", "894 1132 10", "895 1133 10", "874 1131 10", "875 1132 10", "876 1133 10", "857 1131 10",
  "858 1132 10", "859 1133 10", "1450 1333 8", "1450 1332 8", "1544 533 7", "1543 535 7", "1576 492 7",
  "1576 491 7", "1678 463 7", "1678 462 7", "1659 525 7", "1659 528 7", "1687 530 7", "1688 531 7",
  "1689 531 7", "1701 532 7", "1700 533 7", "1699 533 7", "1742 530 7", "1743 531 7", "1741 532 7",
  "1752 510 7", "1752 509 7", "1757 503 7", "1759 504 7", "1715 456 7", "1716 454 7", "1748 459 7", "1749 459 7",
})

local function maisPerto()
  local eu = player:getPosition()
  local melhor
  for _, tile in pairs(g_map.getTiles(eu.z) or {}) do
    local p = tile:getPosition()
    local dist = getDistanceBetween(eu, p)
    if dist <= 8 and (not melhor or dist < melhor.dist) then
      local lugar = p.x .. " " .. p.y .. " " .. p.z
      if CLIQUES[lugar] or (BECOS[lugar] and dist > 0) then
        local coisa = tile:getTopUseThing()
        if coisa then melhor = { item = coisa, dist = dist, pos = p } end
      else
        for _, item in pairs(tile:getItems()) do
          local id = item:getId()
          if PORTAS[id] or ESCADAS[id] then
            melhor = { item = item, dist = dist, pos = p, id = id, porta = PORTAS[id] }
            break
          end
        end
      end
    end
  end
  return melhor, eu
end

-- direcao do cliente para cada passo (dx dy)
local PASSO = { ["0 -1"] = 0, ["1 0"] = 1, ["0 1"] = 2, ["-1 0"] = 3, ["1 -1"] = 4, ["1 1"] = 5, ["-1 1"] = 6, ["-1 -1"] = 7 }
local esperaEscada, andou = 0, false

macro(50, function()
  if not e.on or now < esperaEscada or not JZ.segurando(e.tecla) then return end
  local alvo, eu = maisPerto()
  if not alvo then return end
  esperaEscada = now + (alvo.porta and 300 or 100)
  if alvo.id == BURACO then g_game.useInventoryItemWith(CORDA, alvo.item, 0) end
  -- do lado da escada: alterna entre pisar nela e clicar nela
  if alvo.id and not alvo.porta and alvo.dist == 1 and not andou then
    andou = true
    walk(PASSO[(alvo.pos.x - eu.x) .. " " .. (alvo.pos.y - eu.y)])
    return
  end
  andou = false
  g_game.use(alvo.item)
end)

-- BUG MAP: segurando a direcao, clica longe no chao para andar mais rapido
JZ.painel("Bug Map", b, "on", function()
  JZ.editar("Bug Map", {
    { id = "modo", tipo = "tecla", titulo = "Andar usando", opcoes = { "W A S D", "Setinhas", "Numpad 8 4 6 2" } },
  }, b, guardar(b))
end)

local function clicar(dx, dy)
  local p = player:getPosition()
  local lugares = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }
  for _, l in ipairs(lugares) do
    local tile = g_map.getTile({ x = p.x + dx + l[1], y = p.y + dy + l[2], z = p.z })
    if tile and tile:isWalkable() then
      local coisa = tile:getTopUseThing()
      if coisa then g_game.use(coisa) return end
    end
  end
end

macro(50, function()
  if not b.on or (cfg.stack.on and JZ.segurando(cfg.stack.tecla)) then return end   -- tecla do stack: a direcao e dele
  local t = JZ.DIRECOES[b.modo] or JZ.DIRECOES["Setinhas"]
  local dy = (JZ.segurando(t[2]) and 1 or 0) - (JZ.segurando(t[1]) and 1 or 0)
  local dx = (JZ.segurando(t[4]) and 1 or 0) - (JZ.segurando(t[3]) and 1 or 0)
  if dx == 0 and dy == 0 then return end
  local longe = (dx ~= 0 and dy ~= 0) and 3 or 5
  clicar(dx * longe, dy * longe)
end)
