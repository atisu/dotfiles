-- Hammerspoon Window Layouts — refactored and cleaned

-- Instant moves/snaps feel better for tiling
hs.window.animationDuration = 0

-- Common modifiers for window moves
local hyper = {"cmd", "alt"}

-- Container sizes {w, h} cycled by cmd+alt+return and quadrant shortcuts;
-- their heights are also cycled by cmd+alt+up.
local CENTER_SIZES = { {0.8, 0.9}, {0.7, 0.8} }
local CONTAINER_W, CONTAINER_H = CENTER_SIZES[1][1], CENTER_SIZES[1][2]
local WIDTH_RATIOS ={ 1/3, 1/2, 2/3 } -- cycle order; add 1/4, 3/4, etc. as needed

-- Compute a frame inside a centered container, with optional subdivision
local function layoutFrame(screenFrame, containerW, containerH, pos)
  local f = {
    x = screenFrame.x + (screenFrame.w * (1 - containerW)) / 2,
    y = screenFrame.y + (screenFrame.h * (1 - containerH)) / 2,
    w = screenFrame.w * containerW,
    h = screenFrame.h * containerH,
  }

  if pos == "left" then
    f.w = f.w / 2
  elseif pos == "right" then
    f.w = f.w / 2
    f.x = f.x + f.w
  elseif pos == "tl" then
    f.w = f.w / 2; f.h = f.h / 2
  elseif pos == "tr" then
    f.w = f.w / 2; f.h = f.h / 2; f.x = f.x + f.w
  elseif pos == "bl" then
    f.w = f.w / 2; f.h = f.h / 2; f.y = f.y + f.h
  elseif pos == "br" then
    f.w = f.w / 2; f.h = f.h / 2; f.y = f.y + f.h; f.x = f.x + f.w
  end

  return f
end

local function place(pos, containerW, containerH)
  local win = hs.window.focusedWindow()
  if not win then return end
  local max = win:screen():frame()
  containerW = containerW or CONTAINER_W
  containerH = containerH or CONTAINER_H
  local f = layoutFrame(max, containerW, containerH, pos)
  win:setFrame(f, 0)
end

local function centerWithoutResize(containerW, containerH)
  local win = hs.window.focusedWindow()
  if not win then return end

  local max = win:screen():frame()
  containerW = containerW or CONTAINER_W
  containerH = containerH or CONTAINER_H

  local rect = layoutFrame(max, containerW, containerH, "center")
  local cur = win:frame()

  win:setFrame({
    x = rect.x + (rect.w - cur.w) / 2,
    y = rect.y + (rect.h - cur.h) / 2,
    w = cur.w,
    h = cur.h,
  }, 0)
end

local function approxEq(a, b, eps)
  eps = eps or 0.02
  return math.abs(a - b) <= eps
end

local function frameMatches(a, b, eps)
  return approxEq(a.x, b.x, eps) and approxEq(a.y, b.y, eps)
    and approxEq(a.w, b.w, eps) and approxEq(a.h, b.h, eps)
end

local windowContainers = {}

local function containerForWindow(win)
  local screenFrame = win:screen():frame()
  local frame = win:frame()
  local id = win:id()
  local state = id and windowContainers[id]
  if state and frameMatches(frame, state.frame, 4)
    and frameMatches(screenFrame, state.screenFrame, 1) then
    return state.width, state.height, true
  end

  if id then windowContainers[id] = nil end

  -- Detect width and height independently, since cycleHeight/left/right
  -- produce frames that don't correspond to any single CENTER_SIZES pair.
  local width, height
  local bestHeightScore = math.huge
  -- Apps (e.g. terminals) may round their height down to whole rows.
  local heightEps = screenFrame.h * 0.04
  for _, size in ipairs(CENTER_SIZES) do
    local rect = layoutFrame(screenFrame, size[1], size[2], "center")
    if not width and (approxEq(frame.x, rect.x, 4)
      or approxEq(frame.x + frame.w, rect.x + rect.w, 4)) then
      width = size[1]
    end
    local half = rect.h / 2
    for _, slot in ipairs({ {rect.y, rect.h}, {rect.y, half}, {rect.y + half, half} }) do
      local dy, dh = math.abs(frame.y - slot[1]), math.abs(frame.h - slot[2])
      if dy <= 4 and dh <= heightEps and dy + dh < bestHeightScore then
        bestHeightScore = dy + dh
        height = size[2]
      end
    end
  end
  return width or CONTAINER_W, height or CONTAINER_H, height ~= nil
end

local function rememberContainer(win, width, height)
  local id = win:id()
  if not id then return end
  windowContainers[id] = {
    width = width,
    height = height,
    frame = win:frame(),
    screenFrame = win:screen():frame(),
  }
end

local function cycleLayout(pos)
  local win = hs.window.focusedWindow()
  if not win then return end

  local screenFrame = win:screen():frame()
  local cur = win:frame()
  local width = containerForWindow(win)
  local nextIndex = 1

  for i, size in ipairs(CENTER_SIZES) do
    if approxEq(width, size[1]) then nextIndex = i end
  end
  for i, size in ipairs(CENTER_SIZES) do
    if frameMatches(cur, layoutFrame(screenFrame, size[1], size[2], pos), 4) then
      nextIndex = (i % #CENTER_SIZES) + 1
      break
    end
  end

  local size = CENTER_SIZES[nextIndex]
  win:setFrame(layoutFrame(screenFrame, size[1], size[2], pos), 0)
  rememberContainer(win, size[1], size[2])
end

local function cycleHeight()
  local win = hs.window.focusedWindow()
  if not win then return end

  local screenFrame = win:screen():frame()
  local cur = win:frame()
  local _, height, recognized = containerForWindow(win)
  local index
  if recognized then
    for i, size in ipairs(CENTER_SIZES) do
      if approxEq(height, size[2]) then
        index = i
        break
      end
    end
  end
  local nextIndex = index and (index % #CENTER_SIZES) + 1 or 1
  local size = CENTER_SIZES[nextIndex]
  local rect = layoutFrame(screenFrame, size[1], size[2], "center")
  win:setFrame({x = cur.x, y = rect.y, w = cur.w, h = rect.h}, 0)
  rememberContainer(win, size[1], size[2])
end

-- The height picks the size class, so left/right use the matching container width.
local function sizeClassForWindow(win)
  local _, height = containerForWindow(win)
  for _, size in ipairs(CENTER_SIZES) do
    if approxEq(height, size[2]) then return size[1], size[2] end
  end
  return CONTAINER_W, CONTAINER_H
end

local function closestWidthIndex(ratio)
  local bestIndex = 1
  local bestDelta = math.huge

  for i, widthRatio in ipairs(WIDTH_RATIOS) do
    local delta = math.abs(ratio - widthRatio)
    if delta < bestDelta then
      bestDelta = delta
      bestIndex = i
    end
  end

  return bestIndex
end

local widthDirections = {}

local function nextWidthRatio(sequenceKey, ratio)
  local currentIndex = closestWidthIndex(ratio)
  local direction = widthDirections[sequenceKey] or 1

  if currentIndex == #WIDTH_RATIOS then
    direction = -1
  elseif currentIndex == 1 then
    direction = 1
  end

  local nextIndex = currentIndex + direction
  widthDirections[sequenceKey] = direction
  return WIDTH_RATIOS[nextIndex]
end

local function frameForSideInRect(rect, side, widthRatio)
  local w = rect.w * widthRatio
  local x = (side == "left") and rect.x or (rect.x + rect.w - w)
  return { x = x, y = rect.y, w = w, h = rect.h }
end

local function sideForFrameInRect(frame, rect)
  if approxEq(frame.x, rect.x, 2) then
    return "left"
  end

  if approxEq(frame.x + frame.w, rect.x + rect.w, 2) then
    return "right"
  end
end

local function moveOrCycleWidthInRect(targetSide, rect, sequenceKey)
  local win = hs.window.focusedWindow()
  if not win then return end

  local cur = win:frame()
  local curRatio = cur.w / rect.w
  if sequenceKey == "container" then curRatio = math.min(curRatio, 1) end
  local curSide = sideForFrameInRect(cur, rect)
  local targetRatio = curRatio

  if curSide == targetSide then
    targetRatio = nextWidthRatio(sequenceKey, curRatio)
  end

  win:setFrame(frameForSideInRect(rect, targetSide, targetRatio), 0)
end

local function moveInContainer(side)
  local win = hs.window.focusedWindow(); if not win then return end
  local width, height = sizeClassForWindow(win)
  moveOrCycleWidthInRect(side, layoutFrame(win:screen():frame(), width, height, "center"), "container")
  rememberContainer(win, width, height)
end

-- Full-screen quadrant. If the window can't shrink to the quadrant and hangs off
-- the screen, pressing again shifts it fully on screen, aligned to the edges.
local function placeFullQuadrant(pos)
  local win = hs.window.focusedWindow()
  if not win then return end

  local sf = win:screen():frame()
  local target = layoutFrame(sf, 1.0, 1.0, pos)
  local cur = win:frame()
  local overhangs = cur.x < sf.x - 1 or cur.y < sf.y - 1
    or cur.x + cur.w > sf.x + sf.w + 1 or cur.y + cur.h > sf.y + sf.h + 1

  if overhangs and approxEq(cur.x, target.x, 4) and approxEq(cur.y, target.y, 4) then
    local function clamp(v, lo, hi) return math.max(lo, math.min(v, hi)) end
    win:setTopLeft({
      x = clamp(target.x, sf.x, sf.x + sf.w - cur.w),
      y = clamp(target.y, sf.y, sf.y + sf.h - cur.h),
    })
  else
    win:setFrame(target, 0)
  end
end

-- Keybindings (same behaviors, less repetition)
hs.hotkey.bind(hyper, "return", function() cycleLayout("center") end) -- centered; repeat to cycle CENTER_SIZES
hs.hotkey.bind(hyper, "c",      function() centerWithoutResize() end) -- centered in container, keep size
hs.hotkey.bind(hyper, "up",     cycleHeight) -- cycle centered heights, keeping width and horizontal position
-- cmd+alt + left/right: same side cycles configured widths; opposite side keeps width
hs.hotkey.bind(hyper, "left",   function() moveInContainer("left") end)
hs.hotkey.bind(hyper, "right",  function() moveInContainer("right") end)
hs.hotkey.bind(hyper, "a",      function() cycleLayout("tl") end) -- top-left quadrant
hs.hotkey.bind(hyper, "s",      function() cycleLayout("tr") end) -- top-right quadrant
hs.hotkey.bind(hyper, "z",      function() cycleLayout("bl") end) -- bottom-left quadrant
hs.hotkey.bind(hyper, "x",      function() cycleLayout("br") end) -- bottom-right quadrant

-- Full-screen grid equivalents on ctrl+option (no container; uses full screen)
local hyperFull = {"ctrl", "alt"}
hs.hotkey.bind(hyperFull, "return", function() place("center", 1.0, 1.0) end) -- full screen center op
hs.hotkey.bind(hyperFull, "c",      function() centerWithoutResize(1.0, 1.0) end) -- centered on screen, keep size
-- ctrl+alt + left/right: same side cycles configured widths; opposite side keeps width
hs.hotkey.bind(hyperFull, "left",   function()
  local win = hs.window.focusedWindow(); if not win then return end
  moveOrCycleWidthInRect("left", win:screen():frame(), "full")
end)
hs.hotkey.bind(hyperFull, "right",  function()
  local win = hs.window.focusedWindow(); if not win then return end
  moveOrCycleWidthInRect("right", win:screen():frame(), "full")
end)
hs.hotkey.bind(hyperFull, "a",      function() placeFullQuadrant("tl") end) -- top-left quadrant
hs.hotkey.bind(hyperFull, "s",      function() placeFullQuadrant("tr") end) -- top-right quadrant
hs.hotkey.bind(hyperFull, "z",      function() placeFullQuadrant("bl") end) -- bottom-left quadrant
hs.hotkey.bind(hyperFull, "x",      function() placeFullQuadrant("br") end) -- bottom-right quadrant

-- Move focused window to previous/next monitor (shift+ctrl+alt + left/right)
local hyperScreen = {"shift", "ctrl", "alt"}
local function moveFocusedToScreen(getScreenFn)
  local win = hs.window.focusedWindow()
  if not win then return end
  local curScreen = win:screen()
  if not curScreen then return end
  local target = getScreenFn(curScreen)
  if target and target ~= curScreen then
    win:moveToScreen(target)
  end
end

hs.hotkey.bind(hyperScreen, "left", function()
  moveFocusedToScreen(function(s) return s:previous() end)
end)
hs.hotkey.bind(hyperScreen, "right", function()
  moveFocusedToScreen(function(s) return s:next() end)
end)

-- Auto-reload on changes to ~/.hammerspoon and show a small confirmation
local function shouldReload(files)
  for _, file in ipairs(files) do
    if file:sub(-4) == ".lua" then return true end
  end
  return false
end

hs.pathwatcher.new(os.getenv("HOME") .. "/.hammerspoon/", function(files)
  if shouldReload(files) then hs.reload() end
end):start()

hs.alert.show("Hammerspoon config loaded")
