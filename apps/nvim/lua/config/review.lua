local M = {}

-- Review comments: highlighting + quickfix list with one entry per chain of REVIEW comments.
-- A tag ("REVIEW:", "REVIEW claude:", ...) must follow a comment leader (`//`, `#`, `--`, ...).
-- A chain is a run of consecutive lines starting with the same exact comment leader as its
-- first REVIEW line; blank comment lines (`//`) continue the chain, while distinct comment
-- styles (e.g. `///`, `//!`, `---`) terminate it. REVIEW lines inside a chain are replies.

local kinds = {
	{ tag = "REVIEW claude:", key = "CLAUDE", color = 0xFFA759 },
	{ tag = "REVIEW auggie:", key = "AUGGIE", color = 0x1AA049 },
	{ tag = "REVIEW agent:", key = "AGENT", color = 0xC084FC },
	{ tag = "REVIEW:", key = "REVIEW", link = "DiagnosticInfo", color = 0x2563EB },
}

local ns = vim.api.nvim_create_namespace("review-comments")
local max_highlight_lines = 50000

-- Returns the earliest tag on the line if it follows a comment leader:
-- { kind, leader, leader_col, tag_s, tag_e } with 1-based inclusive columns.
local function match_tag(line)
	local s = line:find("REVIEW", 1, true)
	while s do
		for _, kind in ipairs(kinds) do
			if line:sub(s, s + #kind.tag - 1) == kind.tag then
				-- Leader = last whitespace-delimited token before the tag, must be pure punctuation
				-- and not just quotes/brackets/operators (e.g. `x = "REVIEW:`).
				local leader_col, _, leader = line:sub(1, s - 1):find("(%S+)%s*$")
				if leader and not leader:find("%w") and not leader:find("^[\"'`()%[%]{}=,:]+$") then
					return {
						kind = kind,
						leader = leader,
						leader_col = leader_col,
						tag_s = s,
						tag_e = s + #kind.tag - 1,
					}
				end
				return nil
			end
		end
		s = line:find("REVIEW", s + 1, true)
	end
end

-- Returns the 1-based end column of `leader` if the line continues a chain started with it.
local function continues(line, leader)
	local s = line:find("%S")
	if not s or line:sub(s, s + #leader - 1) ~= leader then
		return nil
	end
	local after = line:sub(s + #leader, s + #leader)
	if after == "" or not after:match("%p") then
		return s + #leader - 1
	end
end

-- Walks `lines` and calls `on_line(lnum, entry)` for every line belonging to a chain.
-- entry = { kind, tag_s, tag_e, first } for tag lines (first = starts a new chain),
-- or { kind, leader_e } for continuation lines.
-- `is_comment(lnum, col)` optionally rejects tags whose leader is not in a comment.
local function scan(lines, on_line, is_comment)
	local chain
	for lnum, line in ipairs(lines) do
		local m = match_tag(line)
		local leader_e = chain and continues(line, chain.leader)
		if m and (not is_comment or is_comment(lnum, m.leader_col)) then
			if not leader_e then
				chain = { leader = m.leader }
			end
			chain.kind = m.kind
			on_line(lnum, { kind = m.kind, tag_s = m.tag_s, tag_e = m.tag_e, first = not leader_e })
		elseif leader_e then
			on_line(lnum, { kind = chain.kind, leader_e = leader_e })
		else
			chain = nil
		end
	end
end

local function luminance(c)
	return 0.2126 * bit.rshift(c, 16) + 0.7152 * bit.band(bit.rshift(c, 8), 0xFF) + 0.0722 * bit.band(c, 0xFF)
end

local function setup_highlights()
	local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
	local normal_fg = normal.fg or 0xFFFFFF
	local normal_bg = normal.bg or 0x000000

	for _, kind in ipairs(kinds) do
		local color = kind.link and vim.api.nvim_get_hl(0, { name = kind.link, link = false }).fg or kind.color
		local lum = luminance(color)
		local fg = math.abs(lum - luminance(normal_bg)) >= math.abs(lum - luminance(normal_fg)) and normal_bg
			or normal_fg
		vim.api.nvim_set_hl(0, "ReviewBg" .. kind.key, { fg = fg, bg = color, bold = true })
		vim.api.nvim_set_hl(0, "ReviewFg" .. kind.key, { fg = color })
	end
end

-- Uncaptured text can't be classified, so only reject positions captured as something else.
local function captures_are_comment(names)
	for _, name in ipairs(names) do
		if vim.startswith(name, "comment") then
			return true
		end
	end
	return #names == 0
end

-- Without an active treesitter highlighter we can't tell, so assume a comment.
local function ts_is_comment(buf, row, col)
	if not vim.treesitter.highlighter.active[buf] then
		return true
	end
	local ok, captures = pcall(vim.treesitter.get_captures_at_pos, buf, row, col)
	if not ok then
		return true
	end
	return captures_are_comment(vim.tbl_map(function(c)
		return c.capture
	end, captures))
end

-- Like ts_is_comment, but for text that may not be loaded in a buffer. Only checks filetypes
-- that get a treesitter highlighter, so results match what M.highlight shows.
local function text_is_comment(lines, ft)
	if not vim.tbl_contains(require("config.treesitter").languages, ft) then
		return nil
	end
	local lang = vim.treesitter.language.get_lang(ft)
	local query = lang and vim.treesitter.query.get(lang, "highlights")
	if not query then
		return nil
	end
	local text = table.concat(lines, "\n")
	local ok, parser = pcall(vim.treesitter.get_string_parser, text, lang)
	if not ok then
		return nil
	end
	local root = parser:parse()[1]:root()
	return function(lnum, col)
		local row, c, names = lnum - 1, col - 1, {}
		for id, node in query:iter_captures(root, text, row, row + 1) do
			if vim.treesitter.is_in_node_range(node, row, c) then
				table.insert(names, query.captures[id])
			end
		end
		return captures_are_comment(names)
	end
end

local function is_valid_buf(buf)
	if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then
		return false
	end
	local bt = vim.bo[buf].buftype
	if bt == "terminal" or bt == "prompt" or bt == "help" then
		return false
	end
	return vim.api.nvim_buf_line_count(buf) <= max_highlight_lines
end

function M.highlight(buf)
	if not is_valid_buf(buf) then
		return
	end
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

	if vim.treesitter.highlighter.active[buf] then
		local ok, parser = pcall(vim.treesitter.get_parser, buf)
		if ok and parser then
			parser:parse()
		end
	end

	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local function mark(row, s, e, group)
		if s < e then
			vim.api.nvim_buf_set_extmark(buf, ns, row, s, { end_col = e, hl_group = group, priority = 550 })
		end
	end

	scan(lines, function(lnum, e)
		local line, row, key = lines[lnum], lnum - 1, e.kind.key
		if e.tag_s then
			-- Include one leading space so the tag background has some padding.
			local bg_s = e.tag_s - 1
			if bg_s > 0 and line:sub(bg_s, bg_s) == " " then
				bg_s = bg_s - 1
			end
			mark(row, bg_s, e.tag_e, "ReviewBg" .. key)
			mark(row, e.tag_e, #line, "ReviewFg" .. key)
		else
			mark(row, e.leader_e, #line, "ReviewFg" .. key)
		end
	end, function(lnum, col)
		return ts_is_comment(buf, lnum - 1, col - 1)
	end)
end

local pending = {}

-- Coalesces bursts of edits into one highlight pass per buffer.
local function schedule_highlight(buf)
	if pending[buf] then
		return
	end
	pending[buf] = true
	vim.defer_fn(function()
		pending[buf] = nil
		M.highlight(buf)
	end, 50)
end

function M.setup()
	setup_highlights()

	local group = vim.api.nvim_create_augroup("ReviewComments", { clear = true })
	vim.api.nvim_create_autocmd("ColorScheme", {
		group = group,
		callback = function()
			vim.schedule(setup_highlights)
		end,
	})
	-- FileType covers (re)loads and treesitter starting; BufWinEnter covers buffers without one.
	vim.api.nvim_create_autocmd({ "BufWinEnter", "FileType" }, {
		group = group,
		callback = function(ev)
			M.highlight(ev.buf)
		end,
	})
	vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
		group = group,
		callback = function(ev)
			schedule_highlight(ev.buf)
		end,
	})

	for _, win in ipairs(vim.api.nvim_list_wins()) do
		M.highlight(vim.api.nvim_win_get_buf(win))
	end
end

M.quickfix = function()
	local files = {}
	local cmd = { "rg", "--no-messages", "-l", "-F" }
	for _, kind in ipairs(kinds) do
		vim.list_extend(cmd, { "-e", kind.tag })
	end
	local res = vim.system(cmd, { text = true, cwd = vim.fn.getcwd() }):wait()
	for f in (res.stdout or ""):gmatch("[^\n]+") do
		files[vim.fn.fnamemodify(f, ":p")] = true
	end
	-- Unsaved buffers may differ from disk, so include loaded file buffers too.
	for _, b in ipairs(vim.api.nvim_list_bufs()) do
		local name = vim.api.nvim_buf_get_name(b)
		if
			vim.api.nvim_buf_is_loaded(b)
			and vim.bo[b].buftype == ""
			and name ~= ""
			and not name:match("^%w[%w+.-]*://") -- skip virtual buffers, e.g. codediff://
		then
			files[name] = true
		end
	end

	local names = vim.tbl_keys(files)
	table.sort(names)
	local items = {}
	for _, name in ipairs(names) do
		local bufnr = vim.fn.bufnr(name)
		local lines, is_comment
		if bufnr ~= -1 and vim.api.nvim_buf_is_loaded(bufnr) then
			lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
			is_comment = text_is_comment(lines, vim.bo[bufnr].filetype)
		else
			local ok, read = pcall(vim.fn.readfile, name)
			lines = ok and read or {}
			is_comment = text_is_comment(lines, vim.filetype.match({ filename = name, contents = lines }))
		end
		scan(lines, function(lnum, e)
			if e.first then
				table.insert(items, { filename = name, lnum = lnum, col = e.tag_s, text = vim.trim(lines[lnum]) })
			end
		end, is_comment)
	end

	if #items == 0 then
		vim.notify("No REVIEW comments found", vim.log.levels.INFO)
		return
	end
	vim.fn.setqflist({}, " ", { title = "REVIEW comments", items = items })
	vim.cmd("copen")
end

return M
