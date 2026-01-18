local byte, char, select = string.byte, string.char, select
local unpack, concat = table.unpack or unpack, table.concat
local sub, floor, max = string.sub, math.floor, math.max

local assert2 = function(a, text, stack)
    if not a then
        error(text or "Error", (stack or 0) + 2)
    end
    return a
end

local len_tab = {}
for i = 0, 255 do
    if i < 0x80 then
        len_tab[i] = 1
    elseif i < 0xC0 then
        len_tab[i] = nil
    elseif i < 0xE0 then
        len_tab[i] = 2
    elseif i < 0xF0 then
        len_tab[i] = 3
    else
        len_tab[i] = 4
    end
end



local utf8 = {}

local strindex = function(str, i, j)
    i = i or 1
    j = j or i

    if i < 0 or j < 0 then
        local len = utf8.len(str)
        i = i < 0 and max(len + i, 0) + 1 or i
        j = j < 0 and max(len + j, 0) + 1 or j
    end
    return i, j
end

utf8.charpos = function(s, pos, offset)
    pos = pos or 1
    local n = 1
    local charlen = 1
    local strlen = #s
    
    if pos > strlen then return end
    
    offset = offset or 0
    
    if pos < 1 then
        local i, len = 1, 0
        
        while i <= offset do
            local c = byte(s, i)
            len = len + 1
            i = i + assert2(len_tab[c], "invalid utf8 string")
        end
        
        pos = len + pos
        if pos < 1 then
            if offset > 0 then len = len - 1 end
            pos = max(len+utf8.len(s, offset) + pos, 0) + 1
        end
        
        offset = len > pos and 0 or len
    end
    
    if pos > strlen then return end
    
    for i = 2, pos do
        if n > strlen then return end
        local c = byte(s, n)
        n = n + assert2(len_tab[c], "invalid utf8 string")
    end
    
    local charpos = n+(offset ~= 0 and offset - 1 or 0)
    return charpos <= strlen and charpos
end

local m_codepoint = function(s, i, j)
    local codes, nc = {}, 0
    local n = utf8.charpos(s, i)
    
    if not n then return end
    
    for pos = i, j do
        local b = byte(s, n)
        if not b then break end
        
        local charlen = assert2(len_tab[b], "invalid utf8 string")
        
        if charlen == 1 then
            nc = nc + 1
            codes[nc] = byte(s, n)
            n = n + 1
        elseif charlen == 2 then
            nc = nc + 1
            codes[nc] = (byte(s, n  ) - 192)*2^6
                      + (byte(s, n+1) - 128)
            n = n + 2
        elseif charlen == 3 then
            nc = nc + 1
            codes[nc] = (byte(s, n  ) - 224)*2^12
                      + (byte(s, n+1) - 128)*2^6
                      + (byte(s, n+2) - 128)
            n = n + 3
        else
            nc = nc + 1
            codes[nc] = (byte(s, n  ) - 240)*2^18
                      + (byte(s, n+1) - 128)*2^12
                      + (byte(s, n+2) - 128)*2^6
                      + (byte(s, n+3) - 128)
            n = n + 4
        end
    end
    
    return unpack(codes)
end

utf8.codepoint = function(s, i, j)
    i, j = strindex(s, i, j)
    
    if i ~= j then return m_codepoint(s, i, j) end
    
    local n = utf8.charpos(s, i)
    
    if not n then return end
    
    local b = byte(s, n)
    if not b then return end
    
    local charlen = assert2(len_tab[b], "invalid utf8 string")
    
    if charlen == 1 then
        return  byte(s, n)
    elseif charlen == 2 then
        return (byte(s, n  ) - 192)*2^6
             + (byte(s, n+1) - 128)
    elseif charlen == 3 then
        return (byte(s, n  ) - 224)*2^12
             + (byte(s, n+1) - 128)*2^6
             + (byte(s, n+2) - 128)
    else
        return (byte(s, n  ) - 240)*2^18
             + (byte(s, n+1) - 128)*2^12
             + (byte(s, n+2) - 128)*2^6
             + (byte(s, n+3) - 128)
    end
end

utf8.len = function(s, offset)
    local i, n, len = (offset or 1), #s, 0
    if i < 1 then i = 1 end
    
    while i <= n do
        local c = byte(s, i)
        len = len + 1
        i = i + assert2(len_tab[c], "invalid utf8 string")
    end

    return len
end

local m_byte = function(s, i, j)
    local bytes, nb = {}, 0
    
    local n = utf8.charpos(s, i)
    
    if not n then return end
    
    for pos = i, j do
        local b = byte(s, n)
        if not b then break end
        
        local charlen = assert2(len_tab[b], "invalid utf8 string")
        for _ = 1, charlen do
            b = byte(s, n)
            if not b then break end
            
            nb = nb + 1
            bytes[nb] = b
            
            n = n + 1
        end
    end
    
    return unpack(bytes)
end

utf8.byte = function(s, i, j)
    i, j = strindex(s, i, j)
    
    if i ~= j then return m_byte(s, i, j) end
    
    local n = utf8.charpos(s, i)
    if not n then return end
    
    local b = byte(s, n)
    if not b then return end
    
    local charlen = assert2(len_tab[b], "invalid utf8 string")
    
    if charlen == 1 then
        return byte(s, n)
    elseif charlen == 2 then
        return byte(s, n),
               byte(s, n+1)
    elseif charlen == 3 then
        return byte(s, n),
               byte(s, n+1),
               byte(s, n+2)
    else
        return byte(s, n),
               byte(s, n+1),
               byte(s, n+2),
               byte(s, n+3)
    end
end

local m_char = function(...)
    local n, chars, nc = select("#", ...), {}, 0
    
    for i = 1, n do
        local code = select(i, ...)
        
        if code < 0x80 then
            nc = nc + 1
            chars[nc] = char(code)
        elseif code < 0x800 then
            nc = nc + 1
            chars[nc] =
                char((code - (code % 2^6 ))/2^6  + 192)
             .. char(code % 2^6 + 128)
        elseif code < 0x10000 then
            nc = nc + 1
            chars[nc] =
                char((code - (code % 2^12))/2^12 + 224)
             .. char((code - (code % 2^6 ))/2^6 % 64 + 128)
             .. char(code % 64 + 128)
        else
            nc = nc + 1
            chars[nc] =
                char((code - (code % 2^18))/2^18 + 240)
             .. char((code - (code % 2^12))/2^12 % 64 + 128)
             .. char((code - (code % 2^6 ))/2^6  % 64 + 128)
             .. char(code % 64 + 128)
        end
    end
    
    return concat(chars)
end

utf8.char = function(...)
    if select("#", ...) > 1 then return m_char(...) end
    
    local code = ...
    
    if code < 0x80 then
        return char(code)
    elseif code < 0x800 then
        return char((code - (code % 2^6 ))/2^6  + 192)
            .. char(code % 2^6 + 128)
    elseif code < 0x10000 then
        return char((code - (code % 2^12))/2^12 + 224)
            .. char((code - (code % 2^6 ))/2^6 % 64 + 128)
            .. char(code % 64 + 128)
    else
        return char((code - (code % 2^18))/2^18 + 240)
            .. char((code - (code % 2^12))/2^12 % 64 + 128)
            .. char((code - (code % 2^6 ))/2^6  % 64 + 128)
            .. char(code % 64 + 128)
    end
end

utf8.next = function(s, pos)
    if not pos then pos = 1 end
    local b = byte(s, pos)
    if not b then return end
    
    return pos+assert2(len_tab[b], "invalid utf8 string")
end

local m_sub = function(s, i, j, offset)
    local startPos = utf8.charpos(s, i, offset)
    if not startPos or startPos > #s then return end
    
    local n = utf8.charpos(s, j, offset)
    if not n or n > #s then return end
    
    local b = byte(s, n)
    charlen = assert2(len_tab[b], "invalid utf8 string")
    
    return sub(s, startPos, n + charlen - 1)
end

utf8.sub = function(s, i, j, offset)
    if i ~= j then return m_sub(s, i, j, offset) end
    
    local n = utf8.charpos(s, i, offset)
    if not n or n > #s then return end
    
    local b = byte(s, n)
    charlen = assert2(len_tab[b], "invalid utf8 string")
    
    return sub(s, n, n + charlen - 1)
end

utf8.reverse = function(s)
    local t = {}
    
    local i = 0
    local pos = 1
    while true do
        local b = byte(s, pos)
        if not b then break end
        local charlen = assert2(len_tab[b], "invalid utf8 string")
        
        i = i + 1
        t[i] = sub(s, pos, pos + charlen - 1)
        pos = pos + charlen
    end
    
    local len = #t
    local n = floor(len/2)
    for i = 1, n do
        t[i], t[len-i+1] = t[len-i+1], t[i]
    end
    
    return concat(t)
end

local utf8_codes = function(t, i)
    local s, n = t[1], t[2]
    
    local b = byte(s, n)
    if not b then return end
    
    local charlen = assert2(len_tab[b], "invalid utf8 string")
    
    t[2] = n + charlen
    
    if charlen == 1 then
        return i+1, byte(s, n)
    elseif charlen == 2 then
        return i+1,
               (byte(s, n  ) - 192)*2^6
             + (byte(s, n+1) - 128)
    elseif charlen == 3 then
        return i+1,
               (byte(s, n  ) - 224)*2^12
             + (byte(s, n+1) - 128)*2^6
             + (byte(s, n+2) - 128)
    else
        return i+1,
               (byte(s, n  ) - 240)*2^18
             + (byte(s, n+1) - 128)*2^12
             + (byte(s, n+2) - 128)*2^6
             + (byte(s, n+3) - 128)
    end
end

utf8.codes = function(str)
    return utf8_codes, {str, 1}, 0, 0
end

local utf8_chars = function(t, i)
    local s, n = t[1], t[2]
    
    local b = byte(s, n)
    if not b then return end
    
    local charlen = assert2(len_tab[b], "invalid utf8 string")
    
    t[2] = n + charlen
    
    return i+1, s:sub(n, t[2]-1)
end

utf8.chars = function(str)
    return utf8_chars, {str, 1}, 0, 0
end



for pos, char in utf8.chars("飞机最稳定的零风险捞偏门项目🧧大量找人合作，日入800+🧧") do
    print(char)
end



-- RETURN
return utf8