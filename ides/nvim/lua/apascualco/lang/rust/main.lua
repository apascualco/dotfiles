local cargo = require("apascualco.lang.rust.cargo")
local dotenv = require("apascualco.util.env")
local launch = require("apascualco.util.launch")

local M = {}

local function roots(buf, workspace)
	return launch.roots(vim.fs.root(buf, ".git"), workspace, cargo.root(buf))
end

local function matches(cfg, bin, root)
	if type(cfg.type) == "string" and not cfg.type:find("lldb", 1, true) then
		return false
	end
	if type(cfg.cargo) == "table" and type(cfg.cargo.args) == "table" then
		local flag = "--" .. bin.kind
		for i, arg in ipairs(cfg.cargo.args) do
			if arg == flag .. "=" .. bin.name or (arg == flag and cfg.cargo.args[i + 1] == bin.name) then
				return true
			end
		end
	end
	return type(cfg.program) == "string" and vim.fs.basename(launch.expand(cfg.program, root)) == bin.name
end

local function matcher(bin)
	return function(cfg, root)
		return matches(cfg, bin, root)
	end
end

local function bin_for(bins, buf)
	local file = cargo.realpath(vim.api.nvim_buf_get_name(buf))
	for _, bin in ipairs(bins) do
		if bin.src == file then
			return bin
		end
	end
end

local function pick(prompt, on_choice)
	local buf = vim.api.nvim_get_current_buf()
	local crate = cargo.root(buf)
	local bins, workspace = cargo.binaries(crate)
	if not bins then
		vim.notify("cargo metadata falló:\n" .. tostring(workspace), vim.log.levels.ERROR)
		return
	end
	if #bins == 0 then
		vim.notify("No hay binarios (fn main) en " .. crate, vim.log.levels.WARN)
		return
	end
	local project_roots = roots(buf, workspace)

	local function choose(bin)
		local env = launch.resolve(bin.src, project_roots, matcher(bin))
		local defaults = require("apascualco.lang.rust.project").run_defaults(bin.root)
		on_choice(bin, launch.with_defaults(env, defaults, bin.root))
	end

	local current = bin_for(bins, buf)
	if current then
		choose(current)
		return
	end
	if #bins == 1 then
		choose(bins[1])
		return
	end
	vim.ui.select(bins, {
		prompt = prompt,
		format_item = function(bin)
			local rel = vim.fs.relpath(project_roots[1], bin.src) or bin.src
			return (bin.kind == "example" and "example " or "") .. bin.name .. "  (" .. rel .. ")"
		end,
	}, function(choice)
		if choice then
			choose(choice)
		end
	end)
end

function M.env_file(buf)
	local crate = cargo.root(buf)
	local bins, workspace = cargo.binaries(crate)
	local project_roots = roots(buf, bins and workspace or nil)
	local bin = bins and bin_for(bins, buf)
	return launch.env_file(vim.api.nvim_buf_get_name(buf), project_roots, bin and matcher(bin), crate)
end

function M.run()
	pick("Run (cargo run)", function(bin, env, cwd)
		local runner = require("apascualco.util.runner")
		local command = runner.join({
			dotenv.source(env.file),
			"cargo run",
			table.concat(vim.tbl_map(vim.fn.shellescape, cargo.target_args(bin)), " "),
		})
		runner.run(cwd, command, { label = "cargo run " .. bin.name, env = launch.inline_vars(env) })
	end)
end

function M.debug()
	pick("Debug (codelldb)", function(bin, env, cwd)
		vim.notify("[rust dap] cargo build " .. bin.name .. "…")
		cargo.executables({ args = cargo.target_args(bin), name = bin.name, cwd = bin.root }, function(exes)
			if #exes == 0 then
				vim.notify("[rust dap] no se encontró el ejecutable de " .. bin.name, vim.log.levels.ERROR)
				return
			end
			require("dap").run({
				type = "codelldb",
				name = "Debug " .. bin.name,
				request = "launch",
				program = exes[1],
				cwd = cwd,
				env = launch.debug_vars(env),
				args = {},
				stopOnEntry = false,
				terminal = "integrated",
			})
		end)
	end)
end

return M
