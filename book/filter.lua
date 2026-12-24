-- filter.lua - Pandoc filter used to build the book.
--
--  * ```{.c include="01-processes/spawn.c"}``` inserts a file from labs/,
--    so the code printed in the book is the code that is compiled and tested.
--    With snippet="name", only the lines between  [snippet:name]  and
--    [/snippet]  comment markers are inserted.
--  * Inline code such as `open()`, `SIGINT`, `EINTR`, `O_CLOEXEC`, `struct stat`
--    or `/proc/self/maps` is added to the index automatically.
--  * [text]{.idx} prints text and indexes it; []{.idx key="main!sub"} only indexes.
--  * ::: note / tip / warning / portability / history / exercises -> colored boxes.
--  * [text](#some-id) gets a page number appended.
local examples = os.getenv("BOOK_LABS") or "../labs"

local function esc(s)
  local map = { ["\\"]="\\textbackslash{}", ["{"]="\\{", ["}"]="\\}", ["$"]="\\$",
    ["&"]="\\&", ["#"]="\\#", ["%"]="\\%", ["_"]="\\_", ["^"]="\\textasciicircum{}",
    ["~"]="\\textasciitilde{}" }
  return (s:gsub("[\\{}$&#%%_^~]", map))
end

-- Escape makeindex specials after LaTeX escaping.
local function idxesc(s) return (s:gsub('(["!@|])', '"%1')) end

local function index_code(sort, shown)
  return "\\index{" .. idxesc(esc(sort)) .. "@\\texttt{" .. idxesc(esc(shown)) .. "}}"
end

local constant = { "^SIG[A-Z0-9]+$", "^E[A-Z0-9]+$", "^O_[A-Z]+$", "^[A-Z]+_[A-Z0-9_]+$" }
local not_errno = { ELF = true, EOF = true, EXIT = true, END = true, EXAMPLES = true }

local function index_for(t)
  local fn = t:match("^([%a_][%w_]*)%(%)$")
  if fn then return index_code(fn, fn .. "()") end
  if t:match("^struct [%w_]+$") then return index_code(t:sub(8), t) end
  if t:match("^/proc/[%w_/<>%.%-]+$") or t:match("^/sys/[%w_/<>%.%-]+$") then
    return index_code(t, t)
  end
  if t:match("^<[%w_/]+%.h>$") then return index_code(t:sub(2, -2), t) end
  for _, p in ipairs(constant) do
    if t:match(p) and not not_errno[t] then return index_code(t, t) end
  end
  return ""
end

local function code(el)
  local out = esc(el.text)
  -- Let long identifiers and paths break at natural points.
  out = out:gsub("\\_", "\\_\\allowbreak{}"):gsub("([/,|=])", "%1\\allowbreak{}")
  return pandoc.RawInline("latex", "\\texttt{" .. out .. "}" .. index_for(el.text))
end

local function span(el)
  if not el.classes:includes("idx") then return nil end
  local key = el.attributes.key or pandoc.utils.stringify(el.content)
  local parts = {}
  for p in (key .. "!"):gmatch("([^!]*)!") do parts[#parts + 1] = idxesc(esc(p)) end
  local out = pandoc.List(el.content)
  out:insert(pandoc.RawInline("latex", "\\index{" .. table.concat(parts, "!") .. "}"))
  return out
end

local function link(el)
  if el.target:sub(1, 1) ~= "#" then return nil end
  return { el, pandoc.RawInline("latex", "~(p.~\\pageref{" .. el.target:sub(2) .. "})") }
end

-- ```{.seq caption="TCP handshake"}``` draws a UML sequence diagram:
--     participants: Client, Kernel, Server
--     Client -> Server: SYN              solid arrow (call, message)
--     Server --> Client: SYN+ACK         dashed arrow (reply, wake-up)
--     Server: blocked in accept()        note on one lifeline
--     == data transfer ==                separator
local function trim(x) return (x:gsub("^%s+", ""):gsub("%s+$", "")) end
--- wrap TEXT into lines of at most WIDTH characters; returns the list of lines.
local function wrap(text, width)
  local lines, cur = {}, ""
  for w in text:gmatch("%S+") do
    if cur ~= "" and utf8.len(cur) + 1 + utf8.len(w) > width then lines[#lines+1] = cur; cur = w
    else cur = cur == "" and w or cur .. " " .. w end
  end
  lines[#lines+1] = cur
  return lines
end

local function seq(el)
  local names, pos, body, y = {}, {}, {}, 0.55
  local text, n = el.text, 0
  local list = text:match("participants:%s*([^\n]*)")
  if not list then error("filter.lua: seq block without participants") end
  for p in (list .. ","):gmatch("([^,]*),") do
    n = n + 1; names[n] = trim(p); pos[names[n]] = n
  end
  local gap = math.min(5.2, 14.4 / math.max(n, 2))
  local function x(i) return string.format("%.2f", (i - 1) * gap) end
  local function at(name, line)
    return pos[trim(name)] or error("filter.lua: unknown participant in: " .. line)
  end
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    line = trim(line)
    local a, arrow, b, msg = line:match("^(.-)%s*(%-%-?>)%s*([^:]-)%s*:%s*(.*)$")
    local sep = line:match("^==%s*(.-)%s*==$")
    if line == "" or line:match("^participants:") then -- nothing to draw
    elseif sep then
      y = y + 0.75
      body[#body+1] = ("\\draw[black!35] (%.2f,-%.2f) -- (%s,-%.2f) node[midway,fill=white,font=\\sffamily\\scriptsize\\bfseries] {%s};")
        :format(-gap*0.45, y, string.format("%.2f", (n-1)*gap + gap*0.45), y, esc(sep))
    elseif a then
      local i, j = at(a, line), at(b, line)
      -- a long message takes several lines above its arrow
      local ls = wrap(msg, math.floor(math.max(math.abs(i - j), 1) * gap * 6.2))
      for k, l in ipairs(ls) do ls[k] = esc(l) end
      msg = table.concat(ls, "\\\\")
      y = y + 0.72 + 0.29 * (#ls - 1)
      local st = arrow == "->" and "" or ",dashed"
      if i == j then
        body[#body+1] = ("\\draw[-{Latex}%s] (%s,-%.2f) -- ++(0.5,0) -- ++(0,-0.3) node[midway,right,seqmsg] {%s} -- ++(-0.5,0);"):format(st, x(i), y, msg)
        y = y + 0.3
      else
        body[#body+1] = ("\\draw[-{Latex}%s] (%s,-%.2f) -- (%s,-%.2f) node[midway,above,seqmsg,fill=white,inner sep=1pt,yshift=1pt] {%s};"):format(st, x(i), y, x(j), y, msg)
      end
    else
      local who, note = line:match("^([^:]+):%s*(.*)$")
      if not who then error("filter.lua: cannot parse seq line: " .. line) end
      -- the height of the box depends on the number of lines
      local h = 0.2 + 0.29 * #wrap(note, math.floor(gap * 0.82 * 5.6))
      y = y + 0.2
      body[#body+1] = ("\\node[seqnote,anchor=north] at (%s,-%.2f) {%s};"):format(x(at(who, line)), y, esc(note))
      y = y + h
    end
  end
  y = y + 0.4
  local o = { "\\begin{figure}\\centering\\begin{tikzpicture}[seqmsg/.style={font=\\ttfamily\\scriptsize,align=center},"
    .. "seqnote/.style={draw=orange!60!black,fill=orange!8,font=\\sffamily\\scriptsize,inner sep=2.5pt,align=center,text width=" .. string.format("%.2f", gap*0.82) .. "cm},"
    .. "seqhead/.style={draw=blue!50!black,fill=blue!6,font=\\sffamily\\small\\bfseries,minimum height=6mm,inner xsep=5pt}]" }
  for i, nm in ipairs(names) do
    o[#o+1] = ("\\draw[black!45,densely dashed] (%s,0) -- (%s,-%.2f);\\node[seqhead] at (%s,0) {%s};"):format(x(i), x(i), y, x(i), esc(nm))
  end
  for _, l in ipairs(body) do o[#o+1] = l end
  o[#o+1] = "\\end{tikzpicture}"
  if el.attributes.caption then o[#o+1] = "\\caption{" .. esc(el.attributes.caption) .. "}" end
  if el.identifier ~= "" then o[#o+1] = "\\label{" .. el.identifier .. "}" end
  o[#o+1] = "\\end{figure}"
  return pandoc.RawBlock("latex", table.concat(o, "\n"))
end

local function codeblock(el)
  if el.classes:includes("seq") then return seq(el) end
  local file = el.attributes.include
  if not file then return nil end
  local f = io.open(examples .. "/" .. file, "r")
  if not f then error("filter.lua: cannot open included file " .. file) end
  local text = f:read("a"); f:close()
  local snip = el.attributes.snippet
  if snip then
    local a = text:find("[snippet:" .. snip .. "]", 1, true)
    if not a then error("filter.lua: no snippet " .. snip .. " in " .. file) end
    local s = text:find("\n", a, true) + 1
    local e = text:find("[/snippet]", s, true)
    text = text:sub(s, e - 1):gsub("[^\n]*$", "")
  end
  -- Never print the markers themselves.
  local lines = {}
  for l in (text:gsub("%s+$", "") .. "\n"):gmatch("([^\n]*)\n") do
    if not l:find("[snippet:", 1, true) and not l:find("[/snippet]", 1, true) then
      lines[#lines + 1] = l:gsub("\t", "    ")
    end
  end
  el.text = table.concat(lines, "\n")
  el.attributes = {}
  return { pandoc.RawBlock("latex", "\\listingtitle{labs/" .. esc(file) .. "}"), el }
end

-- Give each table column a width that suits its content. Pipe tables would
-- otherwise get widths proportional to the dashes of the separator line.
local function celllen(blocks)
  local n = 0
  pandoc.walk_block(pandoc.Div(blocks), {
    Str = function(e) n = n + utf8.len(e.text) end,
    Space = function() n = n + 1 end, SoftBreak = function() n = n + 1 end,
    Code = function(e) n = n + utf8.len(e.text) * 1.15 end })
  return n
end
local LINE = 88 -- characters that fit on a line of a table
local function fit(t)
  local want, k = {}, #t.aligns
  for i = 1, k do want[i] = 4 end
  local all = { t.headers }
  for _, r in ipairs(t.rows) do all[#all + 1] = r end
  for _, r in ipairs(all) do
    for i, c in ipairs(r) do want[i] = math.max(want[i], celllen(c) + 2) end
  end
  local sum = 0
  for i = 1, k do sum = sum + want[i] end
  local w = {}
  if sum <= LINE then
    for i = 1, k do w[i] = 0 end -- natural width
  else
    -- Narrow columns get what they need; the others share the rest.
    local left, open = LINE, {}
    for i = 1, k do open[i] = true end
    local n, again = k, true
    while again do
      again = false
      for i = 1, k do
        if open[i] and want[i] <= left / n then
          w[i] = want[i]; open[i] = false
          left = left - want[i]; n = n - 1; again = true
        end
      end
    end
    local rest = 0
    for i = 1, k do if open[i] then rest = rest + math.sqrt(want[i]) end end
    for i = 1, k do if open[i] then w[i] = left * math.sqrt(want[i]) / rest end end
    for i = 1, k do w[i] = w[i] / LINE * 0.97 end
  end
  t.widths = w
  -- ": Caption {#tbl-x}": older versions of Pandoc leave the identifier in the text.
  local c = t.caption
  local id = #c > 0 and c[#c].t == "Str" and c[#c].text:match("^{#([%w-]+)}$")
  if id then
    c[#c] = pandoc.RawInline("latex", "\\label{" .. id .. "}")
    if #c > 1 and (c[#c - 1].t == "Space" or c[#c - 1].t == "SoftBreak") then table.remove(c, #c - 1) end
    t.caption = c
  end
  return t
end
local function tbl(el)
  if pandoc.utils.to_simple_table then
    return pandoc.utils.from_simple_table(fit(pandoc.utils.to_simple_table(el)))
  end
  return fit(el)
end

local boxes = { note = "Note", tip = "Tip", warning = "Warning",
  portability = "Portability", history = "Correction to the original slides",
  exercises = "Exercises" }
local function div(el)
  for cls, title in pairs(boxes) do
    if el.classes:includes(cls) then
      local out = pandoc.List({ pandoc.RawBlock("latex",
        "\\begin{lsp" .. cls .. "}{" .. (el.attributes.title and esc(el.attributes.title) or title) .. "}") })
      out:extend(el.content)
      out:insert(pandoc.RawBlock("latex", "\\end{lsp" .. cls .. "}"))
      return out
    end
  end
end

local inlines = { Code = code, Span = span, Link = link, CodeBlock = codeblock, Div = div }

-- Headings are left alone: raw LaTeX would break the table of contents.
function Pandoc(doc)
  local out = pandoc.List()
  -- Tables first, while inline code is still inline code.
  local blocks = pandoc.walk_block(pandoc.Div(doc.blocks), { Table = tbl }).content
  for _, b in ipairs(blocks) do
    if b.t == "Header" then
      out:insert(b)
    else
      out:extend(pandoc.walk_block(pandoc.Div({ b }), inlines).content)
    end
  end
  return pandoc.Pandoc(out, doc.meta)
end
