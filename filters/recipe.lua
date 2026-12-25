-- recipe.lua — Turns plain recipe Markdown into the side-by-side recipe card
--
-- Used on its own with recipe.typst (not part of report.lua). The Markdown
-- stays readable anywhere; this filter only rearranges it:
--
--   # Dough                each level-1 heading starts a part of the recipe:
--                          ingredients on the left, steps on the right
--   - **4 cups** flour     the part's bullet lists before its first numbered
--                          list are its ingredients, and leading bold text is
--                          the quantity; text above them stays with them
--   1. Whisk ...           everything after the ingredients goes on the right
--   # Notes {.plain}       a part whose bullets are ordinary bullets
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

function Div(div)
  if div.classes:includes("write-in") then
    local lines = math.tointeger(tonumber(div.attributes.lines or 6))
    if not lines or lines < 1 then
      error("recipe.lua: write-in lines must be a positive whole number")
    end
    return typst("#write-in(" .. lines .. ")")
  end
end

-- Index of the last block belonging on the left: the last bullet list that comes
-- before any numbered list. 0 when the part has no ingredients.
local function ingredients_end(part)
  if part.header.classes:includes("plain") then return 0 end
  local last = 0
  for i, block in ipairs(part.blocks) do
    if block.t == "OrderedList" then break end
    if block.t == "BulletList" then last = i end
  end
  return last
end

local function render_part(part)
  local last = ingredients_end(part)
  local left, right = pandoc.Blocks{part.header}, pandoc.Blocks{}
  for i, block in ipairs(part.blocks) do
    if i > last then
      right:insert(block)
    elseif block.t == "BulletList" then
      left:extend(ingredient_list(block))
    else
      left:insert(block)
    end
  end
  local open = last > 0 and "#recipe-part([" or "#recipe-part(ingredients: false, ["
  local out = wrapped(open, left, "], [")
  out:extend(right)
  out:insert(typst("])"))
  return out
end

function Pandoc(doc)
  local out, part = pandoc.Blocks{}, nil
  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level == 1 then
      if part then out:extend(render_part(part)) end
      part = { header = block, blocks = pandoc.Blocks{} }
    elseif part then
      part.blocks:insert(block)
    else
      out:insert(block)
    end
  end
  if part then out:extend(render_part(part)) end
  doc.blocks = out
  return doc
end
