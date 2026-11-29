-- Fails when an item definition references artwork that is not in images/.
--
-- Usage: lua5.4 tools/check_item_images.lua <images-dir> <items.lua> [<more item files>...]
--
-- Item definitions live in kora_core (shared/items.lua, shared/upstream/items.lua).
-- Both files are plain data, so they are executed in an empty sandbox and the
-- KoraCoreSeed.items list and QBCoreUpstream.items map are read back. An item
-- without an `image` falls back to <name>.<ext> for the configured extensions,
-- exactly like the NUI resolver.

local imagesDir = assert(arg[1], 'usage: check_item_images.lua <images-dir> <items.lua>...')
local files = { table.unpack(arg, 2) }
assert(#files > 0, 'at least one item definition file is required')

local extensions = { 'webp', 'png', 'gif', 'jpg' }

local function exists(path)
    local f = io.open(path, 'rb')
    if f then f:close() end
    return f ~= nil
end

local env = {}
for _, path in ipairs(files) do
    local chunk, err = loadfile(path, 't', env)
    assert(chunk, err)
    chunk()
end

local definitions = {}
for _, def in pairs((env.KoraCoreSeed or {}).items or {}) do definitions[#definitions + 1] = def end
for _, def in pairs((env.QBCoreUpstream or {}).items or {}) do definitions[#definitions + 1] = def end
assert(#definitions > 0, 'no item definitions found in the given files')

local missing = {}
for _, def in ipairs(definitions) do
    local found = false
    if type(def.image) == 'string' and def.image ~= '' then
        local filename = def.image:match('[^/\\]+$')
        if filename:find('%.%w+$') then
            found = exists(('%s/%s'):format(imagesDir, filename))
        else
            for _, ext in ipairs(extensions) do
                if exists(('%s/%s.%s'):format(imagesDir, filename, ext)) then
                    found = true
                    break
                end
            end
        end
    else
        for _, ext in ipairs(extensions) do
            if exists(('%s/%s.%s'):format(imagesDir, def.name, ext)) then
                found = true
                break
            end
        end
    end
    if not found then
        missing[#missing + 1] = ('%s -> %s'):format(def.name, def.image or '(none)')
    end
end

table.sort(missing)
if #missing > 0 then
    io.stderr:write(('%d of %d item images are missing from %s:\n'):format(#missing, #definitions, imagesDir))
    for _, line in ipairs(missing) do io.stderr:write('  ', line, '\n') end
    os.exit(1)
end
print(('ok: %d item definitions, every image exists in %s'):format(#definitions, imagesDir))
