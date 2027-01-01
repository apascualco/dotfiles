local cargo = require("apascualco.lang.rust.cargo")
local dotenv = require("apascualco.util.env")

local M = {}

local function roots(buf, workspace)
	local home = vim.uv.os_homedir()
	local list = {}
	for _, root in ipairs({ vim.fs.root(buf, ".git"), workspace, cargo.root(buf) }) do
		if root and root ~= home and not vim.tbl_contains(list, root) then
			table.insert(list, root)
		end
	end
	return list
end

local function expand(value, root)
	return (value:gsub("%${workspaceFolder}", function()
		return root
	end))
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
	return type(cfg.program) == "string" and vim.fs.basename(expand(cfg.program, root)) == bin.name
end

local function launch_env(bin, project_roots)
	for _, root in ipairs(project_roots) do
		for _, rel in ipairs({ "/.vscode/launch.json", "/alberto/launch.json" }) do
			local path = root .. rel
			if vim.fn.filereadable(path) == 1 then
				local ok, json =
					pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"), { skip_comments = true })
				if ok and type(json) == "table" and type(json.configurations) == "table" then
					for _, cfg in ipairs(json.configurations) do
						if type(cfg.env) == "table" and matches(cfg, bin, root) then
							local env = {}
							for k, v in pairs(cfg.env) do
								env[k] = expand(tostring(v), root)
							end
							if next(env) then
								return env
							end
						end
					end
				end
			end
		end
	end
end

local function resolve_env(bin, project_roots)
	local env = launch_env(bin, project_roots)
	if env then
		return { vars = env }
	end
	local file = dotenv.find(bin.src, project_roots[1])
	if file then
		return { vars = dotenv.vars(file) or {}, file = file }
	end
	return { vars = {} }
end

local function with_project_defaults(bin, env)
	local defaults = require("apascualco.lang.rust.project").run_defaults(bin.root)
	if not defaults then
		return env, bin.root
	end
	env.defaults = defaults.vars
	local warning = defaults.validate and defaults.validate(vim.tbl_extend("force", defaults.vars or {}, env.vars))
	if warning then
		vim.notify(warning, vim.log.levels.WARN)
	end
	return env, defaults.root or bin.root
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
		local env, cwd = with_project_defaults(bin, resolve_env(bin, project_roots))
		on_choice(bin, env, cwd)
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
	local found = dotenv.find(vim.api.nvim_buf_get_name(buf), project_roots[1])
	local bin = bins and bin_for(bins, buf)
	local warning = bin
			and launch_env(bin, project_roots)
			and "launch.json ya define variables para este binario: tendrán prioridad sobre .env.local"
		or nil
	return found or (crate .. "/.env.local"), warning
end

function M.run()
	pick("Run (cargo run)", function(bin, env, cwd)
		local runner = require("apascualco.util.runner")
		local inline = vim.tbl_extend("force", env.defaults or {}, env.file and {} or env.vars)
		local command = runner.join({
			dotenv.source(env.file),
			"cargo run",
			table.concat(vim.tbl_map(vim.fn.shellescape, cargo.target_args(bin)), " "),
		})
		runner.run(cwd, command, { label = "cargo run " .. bin.name, env = inline })
	end)
end

function M.debug()
	pick("Debug (codelldb)", function(bin, env, cwd)
		local vars = vim.tbl_extend("force", env.defaults or {}, env.vars)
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
				env = next(vars) and vars or vim.empty_dict(),
				args = {},
				stopOnEntry = false,
				terminal = "integrated",
			})
		end)
	end)
end

return M
