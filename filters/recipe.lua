-- recipe.lua — Turns plain recipe Markdown into the two-column recipe card
--
-- Used on its own with recipe.typst (not part of report.lua). The Markdown
-- stays readable anywhere; this filter only rearranges it:
--
--   # Ingredients          goes in the left column, as does any other level-1
--                          section marked {.sidebar}
--   - **4 cups** flour     leading bold text in a sidebar list item is the
--                          quantity, and gets its own column
--   # Anything else        flows in the right column, in source order
--   ::: {.write-in lines=6}   blank ruled lines, to fill in by hand

local function typst(s) return pandoc.RawBlock("typst", s) end

-- Wrap blocks as a Typst content argument: `name[ ... ]`
local function wrapped(open, blocks, close)
  local out = pandoc.Blocks{typst(open)}
  out:extend(blocks)
  out:insert(typst(close))
  return out
end

-- One ingredient: split a leading Strong off as the quantity.
local function ingredient(item)
  local first = item[1]
  local quantity = pandoc.Inlines{}
  if first and (first.t == "Plain" or first.t == "Para")
      and first.content[1] and first.content[1].t == "Strong" then
    quantity = first.content[1].content
    local rest = pandoc.Inlines{}
    for i = 2, #first.content do rest:insert(first.content[i]) end
    if rest[1] and rest[1].t == "Space" then rest:remove(1) end
    item[1] = pandoc.Plain(rest)
  end
  local out = pandoc.Blocks{typst("ingredient([], [")}
  if #quantity > 0 then
    out = wrapped("ingredient([", pandoc.Blocks{pandoc.Plain(quantity)}, "], [")
  end
  out:extend(item)
  out:insert(typst("]),"))
  return out
end

local function ingredient_list(list)
  local out = pandoc.Blocks{typst("#ingredients((")}
  for _, item in ipairs(list.content) do out:extend(ingredient(item)) end
  out:insert(typst("))"))
  return out
end

local function is_sidebar(header)
  return header.identifier == "ingredients" or header.classes:includes("sidebar")
end

function Div(div)
  if div.classes:includes("write-in") then
    local lines = math.tointeger(tonumber(div.attributes.lines or 6))
    if not lines or lines < 1 then
      error("recipe.lua: write-in lines must be a positive whole number")
    end
    return typst("#write-in(" .. lines .. ")")
  end
end

function Pandoc(doc)
  local side, main = pandoc.Blocks{}, pandoc.Blocks{}
  local in_side = false
  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level == 1 then in_side = is_sidebar(block) end
    if in_side and block.t == "BulletList" then
      side:extend(ingredient_list(block))
    else
      (in_side and side or main):insert(block)
    end
  end
  if #side > 0 then
    local out = wrapped("#recipe-columns([", side, "], [")
    out:extend(main)
    out:insert(typst("])"))
    doc.blocks = out
  end
  return doc
end
