-- tests/ring_buffer.lua
-- Bounded ring buffer: drops oldest entries on overflow.
-- Used by input_tracker, speech_tracker, log_tracker, failure_snapshot.
-- No game dependencies — pure Lua, loadable in any context.

RingBuffer = RingBuffer or {}

-- RingBuffer.new(maxSize) → buffer
--   maxSize: maximum number of entries before oldest are dropped (must be >= 1)
function RingBuffer.new(maxSize)
    assert(type(maxSize) == "number" and maxSize >= 1,
        "RingBuffer.new: maxSize must be a positive integer, got " .. tostring(maxSize))
    local self = {
        _max  = maxSize,
        _data = {},  -- 1-based, oldest = [_head], newest = [_tail]
        _head = 1,
        _tail = 0,   -- tail == 0 means empty
        _size = 0,
    }
    setmetatable(self, { __index = RingBuffer })
    return self
end

-- push(entry) — append one entry; drops oldest if at capacity
function RingBuffer:push(entry)
    if self._size < self._max then
        self._tail = self._tail + 1
        self._data[self._tail] = entry
        self._size = self._size + 1
    else
        -- Overwrite oldest slot (head), advance head
        self._data[self._head] = entry
        self._head = (self._head % self._max) + 1
    end
end

-- snapshot() → ordered table from oldest to newest (safe copy)
function RingBuffer:snapshot()
    if self._size == 0 then return {} end
    local out = {}
    local idx = self._head
    for i = 1, self._size do
        out[i] = self._data[idx]
        idx = (idx % self._max) + 1
    end
    return out
end

-- size() → current number of entries
function RingBuffer:size()
    return self._size
end

-- clear() → remove all entries
function RingBuffer:clear()
    self._data = {}
    self._head = 1
    self._tail = 0
    self._size = 0
end

-- last(n) → the most recent n entries (or all if fewer), newest last
function RingBuffer:last(n)
    local snap = self:snapshot()
    local start = math.max(1, #snap - n + 1)
    local out = {}
    for i = start, #snap do
        out[#out + 1] = snap[i]
    end
    return out
end

print("ring_buffer loaded.")
