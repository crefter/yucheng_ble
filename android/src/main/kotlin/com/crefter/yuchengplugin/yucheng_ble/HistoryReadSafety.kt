package com.crefter.yuchengplugin.yucheng_ble

internal class HistoryReadSafety {
    private var active = 0
    private var blocked = false
    private var deleting = false
    private var clearAvailable = false
    private enum class PendingAck { NONE, ONE, AMBIGUOUS }
    private var pending = PendingAck.NONE

    @Synchronized fun begin(readOnlyBackground: Boolean = false): Boolean {
        if (deleting) { blocked = true; return false }
        active++
        if (!readOnlyBackground) {
            clearAvailable = true
            pending = if (pending == PendingAck.NONE) PendingAck.ONE else PendingAck.AMBIGUOUS
        }
        return true
    }
    @Synchronized fun finish(complete: Boolean) {
        active--
        if (!complete && pending != PendingAck.NONE) blocked = true
    }
    @Synchronized fun beginDelete(): Boolean {
        if (active != 0 || blocked || deleting || !clearAvailable) return false
        clearAvailable = false
        deleting = true
        return true
    }
    @Synchronized fun finishDelete(cleared: Boolean) {
        // An untagged reply cannot settle multiple outstanding foreground reads.
        if (cleared && pending == PendingAck.ONE) pending = PendingAck.NONE
        deleting = false
    }

    companion object {
        val sleep = HistoryReadSafety()
        val health = HistoryReadSafety()
    }
}
