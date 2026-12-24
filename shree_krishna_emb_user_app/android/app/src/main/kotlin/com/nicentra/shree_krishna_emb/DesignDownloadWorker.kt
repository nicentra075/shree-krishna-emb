package com.nicentra.shree_krishna_emb

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingWorkPolicy
import androidx.work.ForegroundInfo
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequest
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkInfo
import androidx.work.WorkManager
import androidx.work.WorkRequest
import androidx.work.Worker
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.util.concurrent.TimeUnit

/**
 * Downloads a design's files outside the app's screen. Android keeps the job
 * when the app is in the background or closed, and restarts it after a lost
 * connection or a reboot; finished parts are never fetched twice.
 */
class DesignDownloadWorker(context: Context, params: WorkerParameters) :
    Worker(context, params) {

    private class RejectedException(message: String) : Exception(message)

    private val notifications =
        context.getSystemService(NotificationManager::class.java)
    private val dir = File(params.inputData.getString(KEY_DIR)!!)
    private val job: JSONObject? = try {
        JSONObject(File(dir, JOB_FILE).readText())
    } catch (e: Exception) {
        null
    }
    private val files = job?.getJSONArray("files") ?: JSONArray()
    private var lastReport = 0L

    override fun doWork(): Result {
        val job = job ?: return fail(ERROR_SAVE)
        createChannel()
        keepAlive()
        notifications.cancel(RESULT_ID)
        try {
            for (i in 0 until files.length()) {
                report(i, 0.0, force = i == 0)
                fetchWithRetries(files.getJSONObject(i).getString("url"), i)
                if (isStopped) return Result.retry()
            }
        } catch (e: RejectedException) {
            Log.w(TAG, "Download refused", e)
            return fail(ERROR_NETWORK)
        } catch (e: IOException) {
            Log.w(TAG, "Download interrupted, attempt $runAttemptCount", e)
            if (runAttemptCount < MAX_ATTEMPTS) return Result.retry()
            return fail(ERROR_NETWORK)
        }
        val folder = job.getString("folder")
        try {
            for (i in 0 until files.length()) {
                val name = files.getJSONObject(i).getString("name")
                DownloadStorage.save(applicationContext, File(dir, "$i"), folder, name)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Saving failed", e)
            return fail(ERROR_SAVE)
        }
        dir.deleteRecursively()
        val open = Intent(applicationContext, OpenFolderActivity::class.java)
            .putExtra(OpenFolderActivity.EXTRA_FOLDER, folder)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        showResult(job.getString("doneTitle"), job.getString("doneText"), open)
        return Result.success()
    }

    /**
     * Rides out short connection drops here, because handing the job back to
     * Android gives up the foreground service that keeps us alive.
     */
    private fun fetchWithRetries(url: String, index: Int) {
        var tries = 0
        while (true) {
            try {
                return fetch(url, index)
            } catch (e: IOException) {
                if (isStopped || ++tries > QUICK_RETRIES) throw e
                Log.w(TAG, "Connection lost, trying again", e)
                Thread.sleep(tries * 2_000L)
            }
        }
    }

    /** Fetches one file, continuing a partial copy from an earlier attempt. */
    private fun fetch(url: String, index: Int) {
        val target = File(dir, "$index")
        if (target.exists()) return
        val part = File(dir, "$index.part")
        val offset = part.length()
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 30_000
            connection.readTimeout = 60_000
            // Compressed replies would hide the real size and break resuming.
            connection.setRequestProperty("Accept-Encoding", "identity")
            if (offset > 0) connection.setRequestProperty("Range", "bytes=$offset-")
            val code = connection.responseCode
            if (code == 416) {
                part.delete()
                throw IOException("Restarting file $index")
            }
            if (code in 400..499 && code != 408 && code != 429) {
                throw RejectedException("HTTP $code")
            }
            if (code != 200 && code != 206) throw IOException("HTTP $code")
            val resumed = code == 206
            var done = if (resumed) offset else 0L
            val length = connection.contentLengthLong
            val total = if (length >= 0) done + length else -1L
            connection.inputStream.use { input ->
                FileOutputStream(part, resumed).use { output ->
                    val buffer = ByteArray(32 * 1024)
                    while (!isStopped) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        output.write(buffer, 0, read)
                        done += read
                        if (total > 0) report(index, done.toDouble() / total)
                    }
                }
            }
            if (isStopped) return
            if (total in 0..<Long.MAX_VALUE && done != total) throw IOException("Incomplete file $index")
            if (!part.renameTo(target)) throw IOException("Rename failed")
        } finally {
            connection.disconnect()
        }
    }

    /** Android drops notification updates that come too quickly. */
    private fun report(index: Int, fraction: Double, force: Boolean = false) {
        val now = SystemClock.elapsedRealtime()
        if (!force && now - lastReport < 500) return
        lastReport = now
        val percent = ((index + fraction) * 100 / files.length()).toInt()
        setProgressAsync(workDataOf(KEY_CURRENT to index + 1, KEY_PERCENT to percent))
        notifications.notify(PROGRESS_ID, progressNotification(index + 1, percent))
    }

    private fun fail(error: String): Result {
        dir.deleteRecursively()
        if (job != null) {
            val open = applicationContext.packageManager
                .getLaunchIntentForPackage(applicationContext.packageName)
            showResult(job.getString("designName"), job.getString("failedText"), open)
        }
        return Result.failure(workDataOf(KEY_ERROR to error))
    }

    override fun getForegroundInfo(): ForegroundInfo {
        createChannel()
        val notification = progressNotification(1, 0)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ForegroundInfo(
                PROGRESS_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            ForegroundInfo(PROGRESS_ID, notification)
        }
    }

    /**
     * Swiping an app away kills its process, downloads included, unless it runs
     * a foreground service. Android refuses one for a retry that starts while
     * the app is closed; that retry then just runs as a normal job.
     */
    private fun keepAlive() {
        try {
            setForegroundAsync(getForegroundInfo()).get()
        } catch (e: Exception) {
            Log.w(TAG, "Running without a foreground service", e)
        }
    }

    private fun createChannel() {
        notifications.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                job?.optString("channelName") ?: CHANNEL_ID,
                NotificationManager.IMPORTANCE_DEFAULT,
            ),
        )
    }

    private fun progressNotification(current: Int, percent: Int): Notification =
        Notification.Builder(applicationContext, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(applicationContext.getColor(R.color.brand_primary))
            .setContentTitle(job?.optString("progressTitle"))
            .setContentText("$current / ${files.length()} · $percent%")
            .setProgress(100, percent, false)
            .setOnlyAlertOnce(true)
            .apply {
                // Android 12+ otherwise hides it for the first ten seconds.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
                }
            }
            .build()

    private fun showResult(title: String, text: String, tap: Intent?) {
        notifications.cancel(PROGRESS_ID)
        val pending = tap?.let {
            PendingIntent.getActivity(
                applicationContext,
                0,
                it,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
        notifications.notify(
            RESULT_ID,
            Notification.Builder(applicationContext, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification)
                .setColor(applicationContext.getColor(R.color.brand_primary))
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setAutoCancel(true)
                .setContentIntent(pending)
                .build(),
        )
    }

    companion object {
        private const val TAG = "DesignDownload"
        private const val WORK_NAME = "design_download"
        private const val CHANNEL_ID = "design_downloads"
        private const val JOB_FILE = "job.json"
        private const val KEY_DIR = "dir"
        private const val KEY_CURRENT = "current"
        private const val KEY_PERCENT = "percent"
        private const val KEY_ERROR = "error"
        private const val ERROR_NETWORK = "network"
        private const val ERROR_SAVE = "save"
        private const val MAX_ATTEMPTS = 8
        private const val QUICK_RETRIES = 5
        private const val PROGRESS_ID = 71001
        private const val RESULT_ID = 71002

        /** Queues [job]. False if a download is already going. Not for the UI thread. */
        fun start(context: Context, job: String): Boolean {
            val manager = WorkManager.getInstance(context)
            if (latest(manager)?.state?.isFinished == false) return false
            val root = File(context.noBackupFilesDir, WORK_NAME)
            root.deleteRecursively() // leftovers of a cancelled download
            val dir = File(root, UUID.randomUUID().toString()).apply { mkdirs() }
            File(dir, JOB_FILE).writeText(job)
            val json = JSONObject(job)
            val request = OneTimeWorkRequest.Builder(DesignDownloadWorker::class.java)
                .setInputData(workDataOf(KEY_DIR to dir.path))
                .setConstraints(
                    Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build(),
                )
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .setBackoffCriteria(
                    BackoffPolicy.LINEAR,
                    WorkRequest.MIN_BACKOFF_MILLIS,
                    TimeUnit.MILLISECONDS,
                )
                .addTag("id:${json.getString("designId")}")
                .addTag("folder:${json.getString("folder")}")
                .addTag("total:${json.getJSONArray("files").length()}")
                .build()
            manager.enqueueUniqueWork(WORK_NAME, ExistingWorkPolicy.KEEP, request).result.get()
            return true
        }

        /** The current or last download, or null. Not for the UI thread. */
        fun status(context: Context): Map<String, Any>? {
            val info = latest(WorkManager.getInstance(context)) ?: return null
            fun tag(prefix: String) =
                info.tags.firstOrNull { it.startsWith(prefix) }?.removePrefix(prefix) ?: ""
            val state = when (info.state) {
                WorkInfo.State.SUCCEEDED -> "done"
                WorkInfo.State.FAILED -> info.outputData.getString(KEY_ERROR) ?: ERROR_NETWORK
                WorkInfo.State.CANCELLED -> return null
                else -> "running"
            }
            return mapOf(
                "state" to state,
                "designId" to tag("id:"),
                "folder" to tag("folder:"),
                "total" to (tag("total:").toIntOrNull() ?: 1),
                "current" to info.progress.getInt(KEY_CURRENT, 1),
                "percent" to info.progress.getInt(KEY_PERCENT, 0),
            )
        }

        private fun latest(manager: WorkManager): WorkInfo? =
            manager.getWorkInfosForUniqueWork(WORK_NAME).get().lastOrNull()
    }
}
