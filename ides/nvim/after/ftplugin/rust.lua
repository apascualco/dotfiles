local lang = require("apascualco.lang")
local cargo = require("apascualco.lang.rust.cargo")
local main = require("apascualco.lang.rust.main")
local generate = require("apascualco.lang.rust.generate")
local buf = vim.api.nvim_get_current_buf()

local function run(args, prompt)
	return function()
		cargo.run(args, prompt)
	end
end

local function tool(bin, args, install)
	return function()
		if vim.fn.executable(bin) == 0 then
			vim.notify("Falta " .. bin .. ": " .. install, vim.log.levels.WARN)
			return
		end
		cargo.run(args)
	end
end

local serde = { generate.serde_derive, "Derive Serialize + Deserialize (serde)" }

lang.setup(buf, {
	run = { main.run, "Run binary (cargo run)" },
	debug = { main.debug, "Debug binary (codelldb)" },
	build = { run("build"), "cargo build" },
	build_release = { run("build --release"), "cargo build --release" },
	organize_imports = { generate.organize_imports, "Remove unused imports + rustfmt" },
	add_import = lang.add_import,
	format = { run("fmt"), "cargo fmt" },
	lint = { run("clippy --all-targets"), "cargo clippy" },
	docs = { "<cmd>RustLsp openDocs<CR>", "Open docs.rs" },
	tests = {
		all = {
			function()
				local root = cargo.root()
				lang.neotest_run(root, { root })
			end,
			"Test crate",
		},
		coverage = {
			function()
				require("apascualco.lang.rust.coverage").run()
			end,
			"Coverage (cargo llvm-cov)",
		},
	},
	generate = {
		j = serde,
		y = serde,
		A = serde,
		R = { generate.serde_remove, "Remove serde derives / attributes" },
		i = generate.action(
			{ "^Implement missing members", "^Generate trait impl", "^Generate `.-` impl for type" },
			"Implement trait"
		),
		f = generate.action({ "^Fill struct fields" }, "Fill struct fields"),
		s = generate.action({ "^Fill match arms" }, "Fill match arms"),
		m = { generate.automock, "Mock trait (mockall automock)" },
		e = { "<cmd>RustLsp expandMacro<CR>", "Expand macro" },
		x = { "<cmd>RustLsp explainError<CR>", "Explain error" },
		E = { "<cmd>RustLsp renderDiagnostic<CR>", "Render diagnostic" },
		J = { "<cmd>RustLsp joinLines<CR>", "Join lines" },
		u = { "<cmd>RustLsp moveItem up<CR>", "Move item up" },
		d = { "<cmd>RustLsp moveItem down<CR>", "Move item down" },
		p = { "<cmd>RustLsp parentModule<CR>", "Parent module" },
		o = { "<cmd>RustLsp openCargo<CR>", "Open Cargo.toml" },
		h = { "<cmd>RustLsp hover actions<CR>", "Hover actions" },
		S = { "<cmd>RustLsp ssr<CR>", "Structural search replace" },
		r = { "<cmd>RustLsp runnables<CR>", "Runnables (rust-analyzer)" },
		D = { "<cmd>RustLsp debuggables<CR>", "Debuggables (rust-analyzer)" },
	},
	packages = {
		install = { run("fetch"), "cargo fetch" },
		add = { run("add", "cargo add: "), "cargo add" },
		remove = { run("remove", "cargo remove: "), "cargo remove" },
		update = { run("update"), "cargo update" },
		tidy = {
			tool("cargo-machete", "machete --fix", "cargo install --locked cargo-machete"),
			"cargo machete --fix",
		},
		clean = { run("clean"), "cargo clean" },
		list = { run("tree"), "cargo tree" },
		vendor = { run("vendor"), "cargo vendor" },
		init = { run("init"), "cargo init" },
		generate = { run("check --all-targets"), "cargo check --all-targets (build.rs)" },
		docs = { run("doc --open"), "cargo doc --open" },
		args = { run("", "cargo args: "), "cargo <args>" },
	},
})
