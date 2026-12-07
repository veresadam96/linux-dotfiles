local floating_window = require("plugins.mine.floating_window")

require("keymaps").blame_keymaps()

local bound_opts = { scrollbind = true, cursorbind = true, wrap = false, foldenable = false }
local blame_win = nil

local function git(args, cwd, stdin)
	local out = vim.system(vim.list_extend({ "git" }, args), { cwd = cwd, stdin = stdin, text = true }):wait()
	if out.code ~= 0 then
		vim.notify("Blame: " .. vim.trim(out.stderr), vim.log.levels.WARN)
		return nil
	end
	return vim.split((out.stdout:gsub("\n$", "")), "\n")
end

local function parse_blame(lines)
	local entries, entry = {}, nil
	for _, line in ipairs(lines) do
		if not entry then
			entry = { sha = line:match("^%x+") }
		elseif vim.startswith(line, "\t") then
			table.insert(entries, entry)
			entry = nil
		else
			local key, value = line:match("^(%S+) (.*)")
			if key then
				entry[key] = value
			end
		end
	end
	return entries
end

local function is_committed(entry)
	return not entry.sha:match("^0+$")
end

local function format_entry(entry)
	if not is_committed(entry) then
		return "Not committed yet"
	end
	return entry.sha:sub(1, 8) .. " " .. os.date("%Y-%m-%d", tonumber(entry["author-time"])) .. " " .. entry.author
end

local function set_opts(win, opts)
	for name, value in pairs(opts) do
		vim.wo[win][0][name] = value
	end
end

local function scratch_buffer(lines)
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].modifiable = false
	return buf
end

local function show_commit(entry, dir)
	if not entry or not is_committed(entry) then
		return vim.notify("Blame: line is not committed yet")
	end
	local lines = git({ "show", "--stat", "--patch", entry.sha }, dir)
	if not lines then
		return
	end
	local buf = scratch_buffer(lines)
	floating_window.create_floating_window({ buf = buf })
	vim.bo[buf].filetype = "git"
	vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf })
end

vim.api.nvim_create_user_command("Blame", function()
	if blame_win then
		return vim.api.nvim_win_close(blame_win, true)
	end

	local src_win = vim.api.nvim_get_current_win()
	local src_buf = vim.api.nvim_get_current_buf()
	local file = vim.api.nvim_buf_get_name(src_buf)
	if file == "" or vim.bo.buftype ~= "" then
		return vim.notify("Blame: not a file", vim.log.levels.WARN)
	end

	local dir = vim.fs.dirname(file)
	local args, stdin = { "blame", "--line-porcelain" }, nil
	if vim.bo.modified then
		vim.list_extend(args, { "--contents", "-" })
		stdin = vim.api.nvim_buf_get_lines(src_buf, 0, -1, false)
	end
	local output = git(vim.list_extend(args, { "--", vim.fs.basename(file) }), dir, stdin)
	if not output then
		return
	end

	local entries = parse_blame(output)
	local lines = vim.tbl_map(format_entry, entries)
	local width = 0
	for _, line in ipairs(lines) do
		width = math.max(width, vim.fn.strdisplaywidth(line))
	end

	set_opts(src_win, { wrap = false, foldenable = false })
	local view = vim.fn.winsaveview()
	local buf = scratch_buffer(lines)
	local win = vim.api.nvim_open_win(buf, true, { split = "left", win = src_win, width = math.min(width + 1, 45) })
	blame_win = win

	vim.bo[buf].filetype = "blame"
	vim.cmd([[syntax match Identifier /^\x\{8} /]])
	vim.cmd([[syntax match Comment /\d\{4}-\d\d-\d\d/]])
	set_opts(win, { number = false, relativenumber = false, signcolumn = "no", list = false, winfixwidth = true })
	vim.fn.winrestview({ topline = view.topline, lnum = view.lnum, col = 0 })
	set_opts(win, bound_opts)
	set_opts(src_win, bound_opts)

	vim.keymap.set("n", "<cr>", function() show_commit(entries[vim.fn.line(".")], dir) end, { buffer = buf })
	vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf })

	vim.api.nvim_create_autocmd("BufWipeout", {
		buffer = buf,
		once = true,
		callback = function()
			blame_win = nil
			if vim.api.nvim_win_is_valid(src_win) and vim.api.nvim_win_get_buf(src_win) == src_buf then
				for name in pairs(bound_opts) do
					vim.wo[src_win][0][name] = vim.go[name]
				end
			end
		end,
	})
end, {})
