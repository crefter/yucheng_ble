package com.crefter.yuchengplugin.yucheng_ble

import java.util.UUID
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal class HistoryConnection(val transport: Any, val address: String, val generation: Long) {
    fun matches(other: HistoryConnection?): Boolean =
        other != null && transport === other.transport && generation == other.generation &&
            address.equals(other.address, ignoreCase = true)
}

internal class HistoryReadSafety {
    internal class Cleanup(
        val id: String,
        val connection: HistoryConnection,
        val commands: List<Int>,
        val version: Long,
    )

    private var revision = 0L
    private var readers = 0
    private var available: Cleanup? = null
    private var deleting: Cleanup? = null

    suspend fun <T> read(
        issueReceipt: Boolean,
        block: suspend () -> Pair<T, List<Int>>,
    ): Pair<T, String?> {
        val version: Long
        val connection: HistoryConnection?
        synchronized(this) {
            revision++
            available = null
            check(deleting == null) { "History clear is in progress" }
            version = revision
            connection = if (issueReceipt && readers == 0) YuchengCore.historyConnection() else null
            readers++
        }
        try {
            val (data, commands) = withContext(Dispatchers.IO) { block() }
            synchronized(this) {
                if (connection == null || commands.isEmpty() || version != revision ||
                    readers != 1 || !connection.matches(YuchengCore.historyConnection())) {
                    return data to null
                }
                val cleanup = Cleanup(UUID.randomUUID().toString(), connection, commands, version)
                available = cleanup
                return data to cleanup.id
            }
        } finally {
            synchronized(this) { readers-- }
        }
    }

    @Synchronized fun consume(id: String?): Cleanup? {
        val cleanup = available ?: return null
        if (cleanup.id != id) return null
        available = null
        if (!cleanup.connection.matches(YuchengCore.historyConnection())) return null
        deleting = cleanup
        return cleanup
    }

    @Synchronized fun dispatch(cleanup: Cleanup, send: () -> Unit): Boolean {
        if (deleting !== cleanup || cleanup.version != revision) return false
        return YuchengCore.dispatchHistoryCommand(cleanup.connection, send)
    }

    @Synchronized fun finishDelete() { deleting = null }

    companion object {
        val sleep = HistoryReadSafety()
        val health = HistoryReadSafety()
    }
}
