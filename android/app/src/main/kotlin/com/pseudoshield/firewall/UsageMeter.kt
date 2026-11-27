package com.pseudoshield.firewall

import android.app.usage.NetworkStats
import android.app.usage.NetworkStatsManager
import java.math.BigDecimal
import java.math.RoundingMode
import java.util.Calendar

/**
 * Data-usage meter for the firewall dashboard.
 *
 * Queries [NetworkStatsManager] for bytes transferred since local midnight
 * and converts to megabytes (1 MiB = 1048576 bytes), rounded to 1 decimal.
 * Returns 0.0 when usage access is denied ([SecurityException]).
 */
class UsageMeter {

    /**
     * Interface over the stats bucket query so JVM unit tests can supply
     * fakes without an Android runtime.
     */
    interface BucketSource {
        fun bytesSinceMidnight(packageName: String, uid: Int, now: Long): Long
    }

    /** Production [BucketSource] backed by [NetworkStatsManager]. */
    class NetworkStatsSource(private val stats: NetworkStatsManager) : BucketSource {
        override fun bytesSinceMidnight(packageName: String, uid: Int, now: Long): Long {
            val midnight = midnightOf(now)
            val ns = stats.queryDetails(uid, packageName, midnight, now)
            return ns?.use { bucketStream ->
                val bucket = NetworkStats.Bucket()
                var total = 0L
                while (bucketStream.hasNextBucket()) {
                    bucketStream.getNextBucket(bucket)
                    total += bucket.rxBytes + bucket.txBytes
                }
                total
            } ?: 0L
        }
    }

    /**
     * Today's usage for [packageName] / [uid] in MB, rounded to 1 decimal.
     * Returns 0.0 on [SecurityException] (usage access denied).
     */
    fun todayMbFor(packageName: String, uid: Int, stats: NetworkStatsManager, now: Long): Double =
        todayMbFor(packageName, uid, NetworkStatsSource(stats), now)

    /** Test seam: computes MB from an injected [BucketSource]. */
    internal fun todayMbFor(packageName: String, uid: Int, source: BucketSource, now: Long): Double {
        return try {
            val bytes = source.bytesSinceMidnight(packageName, uid, now)
            BigDecimal.valueOf(bytes)
                .divide(BigDecimal.valueOf(1048576), 1, RoundingMode.HALF_UP)
                .toDouble()
        } catch (e: SecurityException) {
            0.0
        }
    }

}

/** Local midnight (epoch ms) for [now] in the device's local time zone. */
private fun midnightOf(now: Long): Long {
    val cal = Calendar.getInstance().apply { timeInMillis = now }
    cal.set(Calendar.HOUR_OF_DAY, 0)
    cal.set(Calendar.MINUTE, 0)
    cal.set(Calendar.SECOND, 0)
    cal.set(Calendar.MILLISECOND, 0)
    return cal.timeInMillis
}
