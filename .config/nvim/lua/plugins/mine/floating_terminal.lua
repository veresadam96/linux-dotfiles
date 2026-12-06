local floating_window = require("plugins.mine.floating_window")

require("keymaps").floating_terminal_keymaps()

local state = {
	buf = nil,
	win = nil,
}

local function start_terminal()
	local buf = vim.api.nvim_create_buf(false, false)
	state.buf = buf
	state.win = floating_window.create_floating_window({ buf = buf }).win
	vim.bo[buf].bufhidden = "hide"
	vim.fn.jobstart({ vim.o.shell }, {
		term = true,
		on_exit = function()
			if vim.api.nvim_buf_is_valid(buf) then
				vim.api.nvim_buf_delete(buf, { force = true })
			end
		end,
	})
end

vim.api.nvim_create_user_command("FloatingTerminal", function()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_hide(state.win)
		return
	end
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		state.win = floating_window.create_floating_window({ buf = state.buf }).win
	else
		start_terminal()
	end
	vim.cmd.startinsert()
end, {})
