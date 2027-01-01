local dap = require("dap")

vim.api.nvim_set_hl(0, "DapStoppedLine", { default = true, link = "DiffChange" })
for name, sign in pairs({
	Stopped = { "󰁕 ", "DiagnosticSignWarn", "DapStoppedLine" },
	Breakpoint = { vim.fn.nr2char(0xf192) .. " " },
	BreakpointCondition = { vim.fn.nr2char(0xf059) .. " " },
	BreakpointRejected = { vim.fn.nr2char(0xf06a) .. " ", "DiagnosticSignError" },
	LogPoint = { "󰯑 " },
}) do
	vim.fn.sign_define(
		"Dap" .. name,
		{ text = sign[1], texthl = sign[2] or "DiagnosticSignInfo", linehl = sign[3], numhl = sign[3] }
	)
end

dap.set_log_level(vim.env.NEOVIM_DAP_LOG_LEVEL or "WARN")

dap.defaults.fallback.terminal_win_cmd = function()
	local Terminal = require("toggleterm.terminal").Terminal
	local t = Terminal:new({ direction = "horizontal", close_on_exit = false })
	t:open()
	vim.api.nvim_set_current_win(vim.fn.bufwinid(t.bufnr))
	return t.bufnr, vim.fn.bufwinid(t.bufnr)
end

require("dap.ext.vscode").type_to_filetypes = {
	go = { "go" },
	python = { "python" },
	["pwa-node"] = { "javascript", "typescript", "javascriptreact", "typescriptreact" },
	codelldb = { "rust" },
	lldb = { "rust" },
}

require("mason-nvim-dap").setup({
	ensure_installed = { "delve", "js-debug-adapter", "python", "codelldb", "javadbg", "javatest" },
	automatic_installation = true,
	handlers = {
		function(config)
			require("mason-nvim-dap").default_setup(config)
		end,
		codelldb = function() end,
		javadbg = function() end,
		javatest = function() end,
	},
})

require("nvim-dap-virtual-text").setup({
	enabled = true,
	enabled_commands = true,
	highlight_changed_variables = true,
	highlight_new_as_changed = false,
	show_stop_reason = true,
	commented = false,
	only_first_definition = true,
	all_references = false,
	clear_on_continue = false,
	display_callback = function(variable, _, _, _, options)
		if options.virt_text_pos == "inline" then
			return " = " .. variable.value
		end
		return variable.name .. " = " .. variable.value
	end,
	virt_text_pos = "inline",
	all_frames = false,
	virt_lines = false,
	virt_text_win_col = nil,
})

local dapui = require("dapui")
dapui.setup({
	layouts = {
		{
			elements = {
				{ id = "scopes", size = 0.40 },
				{ id = "stacks", size = 0.40 },
				{ id = "watches", size = 0.20 },
			},
			position = "left",
			size = 40,
		},
		{
			elements = { { id = "repl", size = 0.5 }, { id = "terminal", size = 0.5 } },
			position = "bottom",
			size = 15,
		},
	},
})

local shell

local function shell_cwd()
	local session = dap.session()
	local cwd = session and session.config and session.config.cwd
	if type(cwd) == "string" and vim.fn.isdirectory(cwd) == 1 then
		return cwd
	end
	return vim.fn.getcwd()
end

local function shell_buffer()
	if shell and vim.api.nvim_buf_is_valid(shell) then
		return shell
	end
	local buf = vim.api.nvim_create_buf(false, true)
	local cwd = shell_cwd()
	vim.api.nvim_buf_call(buf, function()
		vim.fn.jobstart(vim.o.shell, {
			term = true,
			cwd = cwd,
			on_exit = function()
				if shell == buf then
					shell = nil
				end
			end,
		})
	end)
	vim.api.nvim_create_autocmd("BufEnter", {
		buffer = buf,
		callback = function()
			vim.schedule(function()
				if vim.api.nvim_get_current_buf() == buf and vim.fn.mode() == "n" then
					vim.cmd.startinsert()
				end
			end)
		end,
	})
	shell = buf
	return buf
end

dapui.register_element("terminal", {
	render = function() end,
	buffer = shell_buffer,
	allow_without_session = true,
	float_defaults = function()
		return { width = 120, height = 25, enter = true }
	end,
})
dap.listeners.after.event_initialized["dapui_config"] = function()
	dapui.open()
end
dap.listeners.before.event_terminated["dapui_config"] = function()
	dapui.close()
end
dap.listeners.before.event_exited["dapui_config"] = function()
	dapui.close()
end

require("apascualco.debug.js")
require("apascualco.debug.go")
require("apascualco.debug.rust")

local private = vim.uv.os_homedir() .. "/.local_nvim_dap.lua"
if vim.uv.fs_stat(private) then
	local ok, err = pcall(dofile, private)
	if not ok then
		vim.notify("dap: no se pudo cargar " .. private .. "\n" .. tostring(err), vim.log.levels.ERROR)
	end
end
