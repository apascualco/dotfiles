local repo = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, "S").source:sub(2)))))
local config = repo .. "/ides/nvim"
vim.opt.rtp:prepend(config)
vim.opt.rtp:prepend(config .. "/dev/apascualco-play.nvim")

local failures = 0

local function test(name, body)
	local ok, err = xpcall(body, debug.traceback)
	print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "\n" .. err))
	failures = failures + (ok and 0 or 1)
end

local function equal(expected, actual)
	assert(vim.deep_equal(expected, actual), "expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(actual))
end

local function write(path, lines)
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile(lines, path)
	return path
end

local function temp_dir()
	local dir = vim.fn.tempname()
	vim.fn.mkdir(dir, "p")
	return vim.uv.fs_realpath(dir)
end

local launched
package.loaded["toggleterm.terminal"] = {
	get_all = function()
		return {}
	end,
	Terminal = {
		new = function(_, opts)
			launched = opts
			return { toggle = function() end }
		end,
	},
}

test("every Lua file compiles", function()
	local files = vim.fs.find(function(name)
		return name:sub(-4) == ".lua"
	end, { path = config, type = "file", limit = math.huge })
	assert(#files > 0)
	for _, file in ipairs(files) do
		assert(loadfile(file))
	end
end)

test("env values match what the shell loads", function()
	local path = write(temp_dir() .. "/.env.local", {
		"# comment",
		"PLAIN=one # note",
		'QUOTED="two words" # note',
		"SINGLE='x#y'",
		"export EXPORTED=four  ",
		"HASH=a#b",
		'EXPANDED="$PLAIN/sub"',
		"EMPTY=",
	})
	equal({
		PLAIN = "one",
		QUOTED = "two words",
		SINGLE = "x#y",
		EXPORTED = "four",
		HASH = "a#b",
		EXPANDED = "one/sub",
		EMPTY = "",
	}, require("apascualco.util.env").vars(path))
end)

test("env file is found upwards but not above the project", function()
	local env = require("apascualco.util.env")
	local dir = temp_dir()
	local outside = write(dir .. "/.env.local", { "A=1" })
	local file = write(dir .. "/project/src/main.rs", { "" })
	equal(nil, env.find(file, dir .. "/project"))
	equal(outside, env.find(file, dir))
end)

test("runner keeps env values out of the command", function()
	require("apascualco.util.runner").run("/", "true", { env = { NAME = "hidden-value" } })
	equal({ NAME = "hidden-value" }, launched.env)
	assert(not launched.cmd:find("hidden-value", 1, true))
end)

test("go run keeps launch.json values out of the command", function()
	local dir = temp_dir()
	write(dir .. "/go.mod", { "module x" })
	write(dir .. "/.vscode/launch.json", {
		vim.json.encode({ configurations = { { program = "${workspaceFolder}", env = { NAME = "hidden-value" } } } }),
	})
	vim.cmd.edit(write(dir .. "/main.go", { "package main", "func main() {}" }))
	launched = nil
	require("apascualco.lang.go.main").run()
	equal({ NAME = "hidden-value" }, launched.env)
	assert(not launched.cmd:find("hidden-value", 1, true))
end)

test("rust run loads the env file outside a git repository", function()
	if vim.fn.executable("cargo") == 0 then
		print("      skipped: cargo is not installed")
		return
	end
	local dir = temp_dir()
	write(dir .. "/Cargo.toml", { "[package]", 'name = "app"', 'version = "0.1.0"', 'edition = "2021"' })
	local env_file = write(dir .. "/.env.local", { "NAME=hidden-value" })
	vim.cmd.edit(write(dir .. "/src/main.rs", { "fn main() {}" }))
	launched = nil
	require("apascualco.lang.rust.main").run()
	assert(launched.cmd:find(env_file, 1, true))
	assert(not launched.cmd:find("hidden-value", 1, true))
end)

test("rust workspace resolves the shared target directory", function()
	if vim.fn.executable("cargo") == 0 then
		print("      skipped: cargo is not installed")
		return
	end
	local dir = temp_dir()
	local crate = dir .. "/crates/app"
	write(dir .. "/Cargo.toml", { "[workspace]", 'members = ["crates/app"]', 'resolver = "2"' })
	write(crate .. "/Cargo.toml", { "[package]", 'name = "app"', 'version = "0.1.0"', 'edition = "2021"' })
	write(crate .. "/src/main.rs", { "fn main() {}" })
	local cargo = require("apascualco.lang.rust.cargo")
	equal(dir .. "/target", cargo.target_dir(crate))
	equal(dir, cargo.workspace_root(crate))
	equal("app", cargo.binaries(crate)[1].name)
end)

test("env files keep no undo history", function()
	vim.o.undofile = true
	vim.g.mapleader = ","
	require("apascualco.core.autocmds")
	vim.cmd.edit(write(temp_dir() .. "/.env.local", { "A=1" }))
	equal(false, vim.bo.undofile)
	vim.cmd.edit(write(temp_dir() .. "/notes.txt", { "a" }))
	equal(true, vim.bo.undofile)
end)

os.exit(failures == 0 and 0 or 1)
