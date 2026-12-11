--[=[
	BetterIris loader for executors.

	Rojo builds `lib/` into a ModuleScript tree, but a client script cannot write
	`ModuleScript.Source` (lacking the PluginOrOpenCloud capability), so this rebuilds
	the same tree as plain tables and runs every file with a fake `script` and a
	`require` that resolves those tables instead.

	```lua
	local Iris = loadstring(game:HttpGet("https://raw.githubusercontent.com/Night5449791/BetterIris/main/loader.lua"))()
	Iris.Init()
	```
]=]

local BASE = "https://raw.githubusercontent.com/Night5449791/BetterIris/main/"

-- Dotted path => file. Parents must appear before their children.
local FILES = {
	{ "Iris", "lib/init.lua" },
	{ "Iris.Types", "lib/Types.lua" },
	{ "Iris.WidgetTypes", "lib/WidgetTypes.lua" },
	{ "Iris.PubTypes", "lib/PubTypes.lua" },
	{ "Iris.Internal", "lib/Internal.lua" },
	{ "Iris.API", "lib/API.lua" },
	{ "Iris.config", "lib/config.lua" },
	{ "Iris.demoWindow", "lib/demoWindow.lua" },
	{ "Iris.widgets", "lib/widgets/init.lua" },
	{ "Iris.widgets.Button", "lib/widgets/Button.lua" },
	{ "Iris.widgets.Checkbox", "lib/widgets/Checkbox.lua" },
	{ "Iris.widgets.Combo", "lib/widgets/Combo.lua" },
	{ "Iris.widgets.Format", "lib/widgets/Format.lua" },
	{ "Iris.widgets.Image", "lib/widgets/Image.lua" },
	{ "Iris.widgets.Input", "lib/widgets/Input.lua" },
	{ "Iris.widgets.Menu", "lib/widgets/Menu.lua" },
	{ "Iris.widgets.Plot", "lib/widgets/Plot.lua" },
	{ "Iris.widgets.RadioButton", "lib/widgets/RadioButton.lua" },
	{ "Iris.widgets.Root", "lib/widgets/Root.lua" },
	{ "Iris.widgets.Tab", "lib/widgets/Tab.lua" },
	{ "Iris.widgets.Table", "lib/widgets/Table.lua" },
	{ "Iris.widgets.Text", "lib/widgets/Text.lua" },
	{ "Iris.widgets.Tree", "lib/widgets/Tree.lua" },
	{ "Iris.widgets.Window", "lib/widgets/Window.lua" },
}

local function fetch(path)
	local ok, body = pcall(game.HttpGet, game, BASE .. path, true)
	if not ok then
		error(("BetterIris: HttpGet failed for %s: %s"):format(path, tostring(body)), 0)
	end
	if type(body) ~= "string" or body == "" then
		error(("BetterIris: empty response for %s"):format(path), 0)
	end
	return body
end

-- `export type` is only legal at the top level of a module, and every file here is
-- wrapped in a function, so drop the keyword. Types have no runtime effect.
local function unwrapExports(source)
	return (source:gsub("([\r\n]%s*)export%s+type%s+", "%1type "):gsub("^export%s+type%s+", "type "))
end

local nodes = {}

local function newNode(path)
	local parentPath, name = path:match("^(.*)%.([^.]+)$")
	local parent = parentPath and nodes[parentPath]
	if parentPath and not parent then
		error(("BetterIris: %s listed before its parent"):format(path), 0)
	end

	local node = {
		Name = name or path,
		ClassName = "ModuleScript",
		Parent = parent,
	}
	if parent then
		parent[node.Name] = node
	end
	nodes[path] = node
	return node
end

for _, file in ipairs(FILES) do
	local node = newNode(file[1])
	node.source = unwrapExports(fetch(file[2]))
end

local loaded = {}
local loading = {}

local function requireNode(node)
	local cached = loaded[node]
	if cached ~= nil then
		return cached
	end
	if loading[node] then
		error(("BetterIris: circular require of %s"):format(node.Name), 0)
	end
	if not node.source then
		error(("BetterIris: %s is not a module"):format(node.Name), 0)
	end

	local chunk, compileError = loadstring(
		"return function(script, require)\n" .. node.source .. "\nend",
		"=" .. node.Name
	)
	if not chunk then
		error(("BetterIris: %s failed to compile: %s"):format(node.Name, tostring(compileError)), 0)
	end

	local ok, factory = pcall(chunk)
	if not ok then
		error(("BetterIris: %s failed to load: %s"):format(node.Name, tostring(factory)), 0)
	end

	loading[node] = true
	local called, result = pcall(factory, node, requireNode)
	loading[node] = nil
	if not called then
		error(("BetterIris: %s errored: %s"):format(node.Name, tostring(result)), 0)
	end

	loaded[node] = result
	return result
end

return requireNode(nodes.Iris)
