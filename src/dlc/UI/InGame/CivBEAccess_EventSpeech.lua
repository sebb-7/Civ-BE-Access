-- CivBEAccess_EventSpeech.lua
-- Sole bridge from EventStream normalized records to Speech.announce.
if CivBEAccess_EventSpeech then return end
CivBEAccess_EventSpeech = true

include("CivBEAccess_Speech")
include("CivBEAccess_EventStream")
pcall(function() include("CivBEAccess_SystemConsistency") end)

EventSpeech = {}

function EventSpeech.consume(evt)
    if not evt or not Speech or not Speech.announce then return end
    if Consistency and Consistency.shouldSpeak and not Consistency.shouldSpeak(evt) then
        return
    end
    local opts = {}
    if evt.queued == true then
        opts.queued = true
    else
        opts.interrupt = true
    end
    if evt.speechKind == "notification_line" then
        opts.interrupt = false
        opts.dedupe = false
        opts.localize = true
    end
    Speech.announce(evt.speechKind, evt.payload, opts)
end

function EventSpeech.install()
    if EventStream and EventStream.setConsumer then
        EventStream.setConsumer(EventSpeech.consume)
    end
end

EventSpeech.install()

CivBEAccess_EventSpeech = true
print("CivBEAccess dev: EventSpeech loaded.")
