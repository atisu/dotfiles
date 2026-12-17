-- Hammerspoon Window Layouts — refactored and cleaned

-- Instant moves/snaps feel better for tiling
hs.window.animationDuration = 0

-- Common modifiers for window moves
local hyper = {"cmd", "alt"}

-- Layout container relative to screen (centered box)
local CONTAINER_W, CONTAINER_H = 0.8, 0.9
-- Container sizes {w, h} cycled by cmd+alt+return and quadrant shortcuts;
-- their heights are also cycled by cmd+alt+up.
local CENTER_SIZES = { {0.8, 0.9}, {0.7, 0.8} }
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

-- Unrecognized frames start at the first size.
local function cycleLayout(pos)
  local win = hs.window.focusedWindow()
  if not win then return end

  local screenFrame = win:screen():frame()
  local cur = win:frame()
  local nextIndex = 1

  for i, size in ipairs(CENTER_SIZES) do
    if frameMatches(cur, layoutFrame(screenFrame, size[1], size[2], pos), 4) then
      nextIndex = (i % #CENTER_SIZES) + 1
      break
    end
  end

  local size = CENTER_SIZES[nextIndex]
  win:setFrame(layoutFrame(screenFrame, size[1], size[2], pos), 0)
end

local function centeredHeightIndex(screenFrame, frame)
  for i, size in ipairs(CENTER_SIZES) do
    local rect = layoutFrame(screenFrame, CONTAINER_W, size[2], "center")
    if approxEq(frame.y, rect.y, 4) and approxEq(frame.h, rect.h, 4) then
      return i
    end
  end
end

local function cycleHeight()
  local win = hs.window.focusedWindow()
  if not win then return end

  local screenFrame = win:screen():frame()
  local cur = win:frame()
  local index = centeredHeightIndex(screenFrame, cur)
  local nextIndex = index and (index % #CENTER_SIZES) + 1 or 1
  local rect = layoutFrame(screenFrame, CONTAINER_W, CENTER_SIZES[nextIndex][2], "center")
  win:setFrame({x = cur.x, y = rect.y, w = cur.w, h = rect.h}, 0)
end

local function containerForWindow(win)
  local screenFrame = win:screen():frame()
  local index = centeredHeightIndex(screenFrame, win:frame())
  local height = index and CENTER_SIZES[index][2] or CONTAINER_H
  return layoutFrame(screenFrame, CONTAINER_W, height, "center")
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
  local curSide = sideForFrameInRect(cur, rect)
  local targetRatio = curRatio

  if curSide == targetSide then
    targetRatio = nextWidthRatio(sequenceKey, curRatio)
  end

  win:setFrame(frameForSideInRect(rect, targetSide, targetRatio), 0)
end

-- Keybindings (same behaviors, less repetition)
hs.hotkey.bind(hyper, "return", function() cycleLayout("center") end) -- centered; repeat to cycle CENTER_SIZES
hs.hotkey.bind(hyper, "c",      function() centerWithoutResize() end) -- centered in container, keep size
hs.hotkey.bind(hyper, "up",     cycleHeight) -- cycle centered heights, keeping width and horizontal position
-- cmd+alt + left/right: same side cycles configured widths; opposite side keeps width
hs.hotkey.bind(hyper, "left",   function()
  local win = hs.window.focusedWindow(); if not win then return end
  moveOrCycleWidthInRect("left", containerForWindow(win), "container")
end)
hs.hotkey.bind(hyper, "right",  function()
  local win = hs.window.focusedWindow(); if not win then return end
  moveOrCycleWidthInRect("right", containerForWindow(win), "container")
end)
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
hs.hotkey.bind(hyperFull, "a",      function() place("tl",     1.0, 1.0) end) -- top-left quadrant
hs.hotkey.bind(hyperFull, "s",      function() place("tr",     1.0, 1.0) end) -- top-right quadrant
hs.hotkey.bind(hyperFull, "z",      function() place("bl",     1.0, 1.0) end) -- bottom-left quadrant
hs.hotkey.bind(hyperFull, "x",      function() place("br",     1.0, 1.0) end) -- bottom-right quadrant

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
