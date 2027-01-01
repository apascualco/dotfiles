local dotenv = require("apascualco.util.env")
local launch = require("apascualco.util.launch")

local M = {}

local function roots()
	return launch.roots(vim.fs.root(0, ".git"), vim.fs.root(0, { "go.work", "go.mod" }))
end

local function find_mains(root)
	local found = vim.fn.systemlist({
		"find",
		root,
		"-type",
		"d",
		"(",
		"-name",
		"vendor",
		"-o",
		"-name",
		"node_modules",
		"-o",
		"-name",
		".git",
		")",
		"-prune",
		"-o",
		"-type",
		"f",
		"-name",
		"main.go",
		"-print",
	})
	if vim.v.shell_error ~= 0 then
		return {}
	end
	table.sort(found)
	return found
end

local function normalize(path)
	return (vim.fs.normalize(path):gsub("/$", ""))
end

local function matcher(dir)
	return function(cfg, root)
		return type(cfg.program) == "string" and normalize(launch.expand(cfg.program, root)) == dir
	end
end

local function pick(prompt, on_choice)
	local project_roots = roots()
	local top = project_roots[1]
	local mains = find_mains(top)
	if #mains == 0 then
		vim.notify("No main.go found in " .. top, vim.log.levels.WARN)
		return
	end

	local function choose(main)
		local dir = normalize(vim.fs.dirname(main))
		local env = launch.resolve(main, project_roots, matcher(dir))
		local defaults = require("apascualco.lang.go.project").run_defaults(dir)
		on_choice(main, dir, launch.with_defaults(env, defaults, dir))
	end

	if #mains == 1 then
		choose(mains[1])
		return
	end
	vim.ui.select(mains, {
		prompt = prompt,
		format_item = function(path)
			return vim.fs.relpath(top, path) or path
		end,
	}, function(choice)
		if choice then
			choose(choice)
		end
	end)
end

function M.env_file(file)
	local dir = normalize(vim.fs.dirname(file))
	return launch.env_file(file, roots(), matcher(dir), dir)
end

function M.run()
	pick("Run main.go", function(_, dir, env, cwd)
		local runner = require("apascualco.util.runner")
		local target = cwd == dir and "." or ("./" .. (vim.fs.relpath(cwd, dir) or "."))
		local command = runner.join({ dotenv.source(env.file), "go run", vim.fn.shellescape(target) })
		runner.run(cwd, command, { label = "go run " .. target, env = launch.inline_vars(env) })
	end)
end

function M.debug()
	pick("Debug main.go", function(_, dir, env, cwd)
		require("lazy").load({ plugins = { "nvim-dap-go" } })
		require("dap").run({
			type = "go",
			name = "Debug " .. vim.fs.basename(dir),
			request = "launch",
			mode = "debug",
			program = dir,
			cwd = cwd,
			env = launch.debug_vars(env),
			console = "integratedTerminal",
		})
	end)
end

return M
