local dotenv = require("apascualco.util.env")

local M = {}

function M.roots(...)
	local home = vim.uv.os_homedir()
	local list = {}
	for i = 1, select("#", ...) do
		local root = select(i, ...)
		if root and root ~= home and not vim.tbl_contains(list, root) then
			table.insert(list, root)
		end
	end
	return #list > 0 and list or { vim.fn.getcwd() }
end

function M.expand(value, root)
	return (value:gsub("%${workspaceFolder}", function()
		return root
	end))
end

local function configurations(path)
	if vim.fn.filereadable(path) == 0 then
		return {}
	end
	local ok, json = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"), { skip_comments = true })
	if ok and type(json) == "table" and type(json.configurations) == "table" then
		return json.configurations
	end
	return {}
end

function M.launch_env(project_roots, matches)
	for _, root in ipairs(project_roots) do
		for _, rel in ipairs({ "/.vscode/launch.json", "/alberto/launch.json" }) do
			for _, cfg in ipairs(configurations(root .. rel)) do
				if type(cfg.env) == "table" and matches(cfg, root) then
					local env = {}
					for k, v in pairs(cfg.env) do
						env[k] = M.expand(tostring(v), root)
					end
					if next(env) then
						return env
					end
				end
			end
		end
	end
end

function M.resolve(file, project_roots, matches)
	local env = M.launch_env(project_roots, matches)
	if env then
		return { vars = env }
	end
	local path = dotenv.find(file, project_roots[1])
	return { vars = dotenv.vars(path) or {}, file = path }
end

function M.with_defaults(env, defaults, cwd)
	if not defaults then
		return env, cwd
	end
	env.defaults = defaults.vars
	local warning = defaults.validate and defaults.validate(vim.tbl_extend("force", defaults.vars or {}, env.vars))
	if warning then
		vim.notify(warning, vim.log.levels.WARN)
	end
	return env, defaults.root or cwd
end

function M.inline_vars(env)
	return vim.tbl_extend("force", env.defaults or {}, env.file and {} or env.vars)
end

function M.debug_vars(env)
	local vars = vim.tbl_extend("force", env.defaults or {}, env.vars)
	return next(vars) and vars or vim.empty_dict()
end

function M.env_file(file, project_roots, matches, default_dir)
	local found = dotenv.find(file, project_roots[1])
	local warning = matches
			and M.launch_env(project_roots, matches)
			and "launch.json ya define variables para este programa: tendrán prioridad sobre .env.local"
		or nil
	return found or (default_dir .. "/.env.local"), warning
end

return M
