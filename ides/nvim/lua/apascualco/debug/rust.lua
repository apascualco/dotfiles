local dap = require("dap")
local dapUtils = require("dap.utils")
local cargo = require("apascualco.lang.rust.cargo")

local codelldb_bin = vim.fn.stdpath("data") .. "/mason/bin/codelldb"

dap.adapters.codelldb = {
	type = "server",
	port = "${port}",
	executable = {
		command = codelldb_bin,
		args = { "--port", "${port}" },
	},
}

local function choose(exes, prompt, on_choice)
	if #exes == 0 then
		vim.notify("[rust dap] no se encontró ningún ejecutable", vim.log.levels.ERROR)
		on_choice(nil)
	elseif #exes == 1 then
		on_choice(exes[1])
	else
		vim.ui.select(exes, {
			prompt = prompt,
			format_item = function(p)
				return vim.fn.fnamemodify(p, ":t")
			end,
		}, on_choice)
	end
end

local function rust_program(build_args, want_test)
	return function()
		return coroutine.create(function(dap_co)
			vim.notify("[rust dap] cargo build…", vim.log.levels.INFO)
			cargo.executables({ args = build_args, test = want_test, cwd = cargo.root() }, function(exes)
				choose(exes, "Binario a depurar:", function(choice)
					coroutine.resume(dap_co, choice or dap.ABORT)
				end)
			end)
		end)
	end
end

local function remote_target()
	return coroutine.create(function(dap_co)
		local function done(path)
			coroutine.resume(dap_co, (path and path ~= "") and { 'target create "' .. path .. '"' } or dap.ABORT)
		end
		local root = cargo.root()
		local debug_dir = cargo.target_dir(root) .. "/debug/"
		local candidates = {}
		for _, bin in ipairs(cargo.binaries(root) or {}) do
			local path = debug_dir .. (bin.kind == "example" and "examples/" or "") .. bin.name
			if vim.fn.filereadable(path) == 1 then
				table.insert(candidates, path)
			end
		end
		if #candidates > 0 then
			choose(candidates, "Binario local con símbolos:", done)
			return
		end
		vim.ui.input({ prompt = "Binario local con símbolos: ", default = debug_dir, completion = "file" }, done)
	end)
end

dap.configurations.rust = {
	{
		name = "Rust: debug binario (cargo build)",
		type = "codelldb",
		request = "launch",
		program = rust_program({}, false),
		cwd = "${workspaceFolder}",
		stopOnEntry = false,
		args = {},
	},
	{
		name = "Rust: debug tests (cargo build --tests)",
		type = "codelldb",
		request = "launch",
		program = rust_program({ "--tests" }, true),
		cwd = "${workspaceFolder}",
		stopOnEntry = false,
		args = {},
	},
	{
		name = "Rust: attach a proceso…",
		type = "codelldb",
		request = "attach",
		pid = dapUtils.pick_process,
		args = {},
	},
	{
		name = "Attach: lldb-server en Docker (:2345)",
		type = "codelldb",
		request = "launch",
		targetCreateCommands = remote_target,
		processCreateCommands = { "gdb-remote 127.0.0.1:2345" },
		sourceMap = function()
			return { ["/app"] = cargo.workspace_root(cargo.root()) }
		end,
	},
}
