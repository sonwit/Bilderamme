package no.fugleramme.boox

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.util.Log
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

/** Ser etter ny fugl hver tredje time når det er nett. */
class HentJobb : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        thread {
            val prøvIgjen = try {
                Fugl.oppdater(this)
                Kort.oppdater(this, nyTrekning = false)
                false
            } catch (e: Exception) {
                Log.w(Fugl.TAG, "Henting feilet", e)
                true
            }
            jobFinished(params, prøvIgjen)
        }
        return true
    }

    override fun onStopJob(params: JobParameters) = true

    companion object {
        private const val ID = 1

        fun planlegg(ctx: Context) {
            val js = ctx.getSystemService(JobScheduler::class.java)
            if (js.getPendingJob(ID) != null) return
            js.schedule(
                JobInfo.Builder(ID, ComponentName(ctx, HentJobb::class.java))
                    .setPeriodic(TimeUnit.HOURS.toMillis(3))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPersisted(true)
                    .build(),
            )
        }
    }
}
