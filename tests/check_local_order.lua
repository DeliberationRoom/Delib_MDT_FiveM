-- Scan a Lua chunk for locals referenced before their declaration.

local KEYWORDS = {
    ['and']=true, ['break']=true, ['do']=true, ['else']=true, ['elseif']=true,
    ['end']=true, ['false']=true, ['for']=true, ['function']=true, ['goto']=true,
    ['if']=true, ['in']=true, ['local']=true, ['nil']=true, ['not']=true,
    ['or']=true, ['repeat']=true, ['return']=true, ['then']=true, ['true']=true,
    ['until']=true, ['while']=true,
}

local function tokenize(src)
    local tokens, i, n, line = {}, 1, #src, 1
    local function add(kind, value)
        tokens[#tokens+1] = { kind=kind, value=value, line=line }
    end
    while i <= n do
        local c = src:sub(i, i)
        if c == '\n' then
            line = line + 1
            i = i + 1
        elseif c:match('%s') then
            i = i + 1
        elseif src:sub(i, i+1) == '--' then
            i = i + 2
            local eq = src:match('^%[(=*)%[', i)
            if eq then
                local close = ']' .. eq .. ']'
                i = i + 2 + #eq
                local s, e = src:find(close, i, true)
                if not s then break end
                for _ in src:sub(i, s-1):gmatch('\n') do line = line + 1 end
                i = e + 1
            else
                while i <= n and src:sub(i, i) ~= '\n' do i = i + 1 end
            end
        elseif c == '"' or c == "'" then
            local quote = c
            i = i + 1
            while i <= n do
                local ch = src:sub(i, i)
                if ch == '\\' then
                    i = i + 2
                elseif ch == quote then
                    i = i + 1
                    break
                else
                    if ch == '\n' then line = line + 1 end
                    i = i + 1
                end
            end
            add('string', '')
        elseif c == '[' and src:match('^%[=*%[', i) then
            local eq = src:match('^%[(=*)%[', i)
            i = i + 2 + #eq
            local close = ']' .. eq .. ']'
            local s, e = src:find(close, i, true)
            if not s then break end
            for _ in src:sub(i, s-1):gmatch('\n') do line = line + 1 end
            i = e + 1
            add('string', '')
        elseif c:match('[%a_]') then
            local name = src:match('^[%a_][%w_]*', i)
            i = i + #name
            add(KEYWORDS[name] and 'kw' or 'name', name)
        elseif c:match('%d') then
            local num = src:match('^0[xX][%x]+', i) or src:match('^%d+%.?%d*', i) or src:match('^%d+', i)
            i = i + #num
            add('number', num)
        else
            local two = src:sub(i, i+1)
            if two == '==' or two == '~=' or two == '<=' or two == '>=' or two == '..' or two == '::' then
                add('op', two); i = i + 2
            else
                add('op', c); i = i + 1
            end
        end
    end
    return tokens
end

local function analyze(path)
    local src = assert(io.open(path, 'r')):read('*a')
    local tokens = tokenize(src)
    local scopes = { { parent=nil, locals={} } }
    local stack = { 1 }
    local i = 1
    local findings = {}
    local declLines = {}

    local function tok() return tokens[i] end
    local function push()
        scopes[#scopes+1] = { parent=stack[#stack], locals={} }
        stack[#stack+1] = #scopes
    end
    local function pop()
        if #stack > 1 then stack[#stack] = nil end
    end
    local function declare(name, line)
        local scope = scopes[stack[#stack]]
        if scope.locals[name] == nil then
            scope.locals[name] = i
        end
        declLines[name] = declLines[name] or {}
        declLines[name][#declLines[name]+1] = line
    end
    local function visible(name)
        local sid = stack[#stack]
        while sid do
            if scopes[sid].locals[name] then return true end
            sid = scopes[sid].parent
        end
        return false
    end
    local function laterEnclosing(name)
        -- A later local in the current scope or an enclosing scope is invisible
        -- to a closure created now. Nested later locals in child scopes are not.
        return not visible(name) and declLines[name] ~= nil
    end

    local parseStatList

    local function parseFunction()
        i = i + 1 -- function
        if tok() and tok().kind == 'name' then
            i = i + 1
            while tok() and tok().kind == 'op' and (tok().value == '.' or tok().value == ':') do
                i = i + 1
                if tok() and tok().kind == 'name' then i = i + 1 end
            end
        end
        push()
        if tok() and tok().value == '(' then
            i = i + 1
            while tok() and tok().value ~= ')' do
                if tok().kind == 'name' then declare(tok().value, tok().line) end
                i = i + 1
            end
            if tok() and tok().value == ')' then i = i + 1 end
        end
        parseStatList(true)
        if tok() and tok().value == 'end' then i = i + 1 end
        pop()
    end

    local function skipUntil(words)
        local depth = 0
        while tok() do
            local t = tok()
            if depth == 0 and words[t.value] then return end
            if t.kind == 'kw' and t.value == 'function' then
                parseFunction()
            elseif t.kind == 'op' and (t.value == '(' or t.value == '{' or t.value == '[') then
                depth = depth + 1
                i = i + 1
            elseif t.kind == 'op' and (t.value == ')' or t.value == '}' or t.value == ']') then
                if depth == 0 then return end
                depth = depth - 1
                i = i + 1
            else
                i = i + 1
            end
        end
    end

    -- First pass records declaration lines only, with a real scope walk, so the
    -- second pass can tell "later local" from "never a local".
    -- We do both in one walk: declaration lines are filled as we go, and a use
    -- is suspicious only if the name is not visible yet. After the walk we drop
    -- uses whose name is never declared local later. Because later decls are
    -- unknown during the walk, record candidate uses and filter at the end.
    local candidates = {}

    local function noteUse(name, line, index)
        local prev = tokens[index-1]
        local nextTok = tokens[index+1]
        if prev and prev.kind == 'op' and (prev.value == '.' or prev.value == ':') then
            return
        end
        -- Table constructor keys are not variable uses: { name = value }
        if nextTok and nextTok.value == '=' and prev and prev.kind == 'op' and (prev.value == '{' or prev.value == ',' or prev.value == ';') then
            return
        end
        if not visible(name) then
            candidates[#candidates+1] = { name=name, line=line }
        end
    end

    parseStatList = function(untilEnd)
        while tok() do
            local t = tok()
            if untilEnd and t.kind == 'kw' and (t.value=='end' or t.value=='else' or t.value=='elseif' or t.value=='until') then
                return
            end
            if t.kind == 'kw' and t.value == 'local' then
                i = i + 1
                if tok() and tok().value == 'function' then
                    i = i + 1
                    if tok() and tok().kind == 'name' then
                        declare(tok().value, tok().line)
                    end
                    i = i - 1
                    parseFunction()
                else
                    local names = {}
                    while tok() and tok().kind == 'name' do
                        names[#names+1] = tok()
                        i = i + 1
                        if tok() and tok().value == ',' then i = i + 1 else break end
                    end
                    if tok() and tok().value == '=' then
                        i = i + 1
                    end
                    -- Parse initializer with the main loop until the next statement.
                    -- Declare after recording the names, matching "visible after local"
                    -- closely enough for this audit: a use inside the initializer of
                    -- the same local is rare here and would be a real bug too.
                    for n = 1, #names do
                        declare(names[n].value, names[n].line)
                    end
                end
            elseif t.kind == 'kw' and t.value == 'function' then
                parseFunction()
            elseif t.kind == 'kw' and t.value == 'if' then
                i = i + 1
                skipUntil({ ['then']=true })
                if tok() and tok().value == 'then' then i = i + 1 end
                push(); parseStatList(true); pop()
                while tok() and tok().value == 'elseif' do
                    i = i + 1
                    skipUntil({ ['then']=true })
                    if tok() and tok().value == 'then' then i = i + 1 end
                    push(); parseStatList(true); pop()
                end
                if tok() and tok().value == 'else' then
                    i = i + 1
                    push(); parseStatList(true); pop()
                end
                if tok() and tok().value == 'end' then i = i + 1 end
            elseif t.kind == 'kw' and (t.value == 'while' or t.value == 'for') then
                local isFor = t.value == 'for'
                i = i + 1
                local names = {}
                if isFor then
                    while tok() and tok().kind == 'name' do
                        names[#names+1] = tok()
                        i = i + 1
                        if tok() and tok().value == ',' then i = i + 1 else break end
                    end
                end
                skipUntil({ ['do']=true })
                if tok() and tok().value == 'do' then i = i + 1 end
                push()
                for n = 1, #names do declare(names[n].value, names[n].line) end
                parseStatList(true)
                pop()
                if tok() and tok().value == 'end' then i = i + 1 end
            elseif t.kind == 'kw' and t.value == 'do' then
                i = i + 1
                push(); parseStatList(true); pop()
                if tok() and tok().value == 'end' then i = i + 1 end
            elseif t.kind == 'kw' and t.value == 'repeat' then
                i = i + 1
                push(); parseStatList(true)
                if tok() and tok().value == 'until' then
                    i = i + 1
                    skipUntil({ ['end']=true, ['else']=true, ['elseif']=true })
                end
                pop()
            elseif t.kind == 'name' then
                noteUse(t.value, t.line, i)
                i = i + 1
            else
                i = i + 1
            end
        end
    end

    parseStatList(false)

    local seen = {}
    for _, use in ipairs(candidates) do
        local lines = declLines[use.name]
        if lines then
            local later = nil
            for _, line in ipairs(lines) do
                if line > use.line then later = later or line end
            end
            -- If every declaration of this name is after the use, the use could
            -- not have bound to a local. If some declaration is earlier, the use
            -- may have bound to that earlier local; only flag when no declaration
            -- exists at or before the use line.
            local earlier = false
            for _, line in ipairs(lines) do
                if line <= use.line then earlier = true end
            end
            if later and not earlier then
                local key = use.line .. ':' .. use.name
                if not seen[key] then
                    seen[key] = true
                    findings[#findings+1] = { name=use.name, useLine=use.line, declLine=later }
                end
            end
        end
    end
    return findings
end

return { scan = analyze }
