local M = {}

function M.run(cwd, command, opts)
	opts = opts or {}
	local terminal = require("toggleterm.terminal")
	local id = vim.fn.len(terminal.get_all()) + 1
	terminal.Terminal
		:new({
			cmd = "cd " .. vim.fn.shellescape(cwd) .. " && " .. command,
			direction = "horizontal",
			close_on_exit = false,
			count = id,
			env = opts.env and next(opts.env) and opts.env or nil,
			on_exit = function(_, _, code)
				local level = code == 0 and vim.log.levels.INFO or vim.log.levels.WARN
				vim.notify((opts.label or command) .. " [" .. id .. "] exited with code " .. code, level)
				if opts.on_exit then
					vim.schedule(function()
						opts.on_exit(code)
					end)
				end
			end,
		})
		:toggle()
end

function M.with_input(prompt, on_input)
	if not prompt then
		on_input("")
		return
	end
	vim.ui.input({ prompt = prompt }, function(input)
		if input ~= nil then
			on_input(input)
		end
	end)
end

function M.join(parts)
	return table.concat(
		vim.tbl_filter(function(part)
			return part ~= nil and part ~= ""
		end, parts),
		" "
	)
end

return M
