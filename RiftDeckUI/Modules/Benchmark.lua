local addon, AW = ...
local L = AW.L
local sampler, samples, duration, startKB, errors, previousHandler, counter

local function MemoryKB()
    if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
    UpdateAddOnMemoryUsage()
    return GetAddOnMemoryUsage(addon)
end

local function AttachCounter()
    if not (geterrorhandler and seterrorhandler) then return end
    local prior = geterrorhandler()
    if not prior then return end
    local function count(message)
        if counter == count and tostring(message):find(addon, 1, true) then errors = errors + 1 end
        return prior(message)
    end
    previousHandler, counter = prior, count
    seterrorhandler(count)
end

local function Finish()
    sampler:SetScript("OnUpdate", nil)
    sampler:Hide()
    local observed = counter and geterrorhandler() == counter
    if observed then seterrorhandler(previousHandler) end
    previousHandler, counter = nil, nil
    local n = #samples
    table.sort(samples)
    local p95 = samples[math.ceil(n * .95)] or 0
    samples = nil
    local kb = MemoryKB()
    local change = kb and startKB and string.format("%+.1f KB", kb - startKB) or "—"
    print(string.format(L("RiftDeck UI · %.1fs · %d frames · frame P95 %.2f ms · memory %s · addon errors %s",
        "裂隙 UI · %.1f 秒 · %d 帧 · 帧耗时 P95 %.2f ms · 内存变化 %s · 插件报错 %s"),
        duration, n, p95, change, observed and tostring(errors) or "—"))
end

local function Sample(_, elapsed)
    duration = duration + elapsed
    samples[#samples + 1] = elapsed * 1000
    if duration >= 60 then Finish() end
end

function AW.Benchmark()
    if samples then Finish(); return end
    if not sampler then
        sampler = CreateFrame("Frame")
        sampler:RegisterEvent("PLAYER_LEAVING_WORLD")
        sampler:SetScript("OnEvent", function() if samples then Finish() end end)
    end
    duration, errors, startKB = 0, 0, MemoryKB()
    samples = {}
    AttachCounter()
    print(L("RiftDeck UI · Sampling 60s. /riftdeck bench to end early.", "裂隙 UI · 采样 60 秒，再次输入 /riftdeck bench 可提前结束。"))
    sampler:SetScript("OnUpdate", Sample)
    sampler:Show()
end
