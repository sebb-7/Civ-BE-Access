-- CivBEAccess_SpeechDiag.lua
-- Tags Speech.say with screen/module metadata when setup-flow diagnostics are enabled.
if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.install then return end
CivBEAccess_SpeechDiag = {}

include("CivBEAccess_Shared")

local function _diagOn()
    if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
        return true
    end
    return CivBEAccess_Shared.get("setup_flow_diag") == true
end

local _installed = false
local _screenTag = "unknown"
local _moduleTag = "unknown"
local _category = nil
local _ownershipChanged = false

function CivBEAccess_SpeechDiag.setContext(screen, moduleName, category)
    _screenTag = screen or _screenTag
    _moduleTag = moduleName or _moduleTag
    _category = category
end

function CivBEAccess_SpeechDiag.markOwnershipChanged()
    _ownershipChanged = true
end

function CivBEAccess_SpeechDiag.install()
    if _installed or not Speech or not Speech.say then return end
    _installed = true

    local _origSay = Speech.say
    Speech.say = function(text, interrupt)
        if _diagOn() and SetupFlowDiag and SetupFlowDiag.recordSpeech then
            pcall(SetupFlowDiag.recordSpeech, _screenTag, text, interrupt == true, {
                module = _moduleTag,
                category = _category,
                ownershipChanged = _ownershipChanged,
            })
            _ownershipChanged = false
        end
        return _origSay(text, interrupt)
    end

    local _origInterrupt = Speech.speakInterrupt
    if _origInterrupt then
        Speech.speakInterrupt = function(text, screenId)
            if _diagOn() and SetupFlowDiag and SetupFlowDiag.recordSpeech then
                pcall(SetupFlowDiag.recordSpeech, _screenTag, text, true, {
                    module = _moduleTag,
                    category = _category,
                    ownershipChanged = _ownershipChanged,
                })
                _ownershipChanged = false
            end
            return _origInterrupt(text, screenId)
        end
    end

    local _origQueued = Speech.speakQueued
    if _origQueued then
        Speech.speakQueued = function(text, screenId)
            if _diagOn() and SetupFlowDiag and SetupFlowDiag.recordSpeech then
                pcall(SetupFlowDiag.recordSpeech, _screenTag, text, false, {
                    module = _moduleTag,
                    category = _category,
                    ownershipChanged = _ownershipChanged,
                })
                _ownershipChanged = false
            end
            return _origQueued(text, screenId)
        end
    end
end
