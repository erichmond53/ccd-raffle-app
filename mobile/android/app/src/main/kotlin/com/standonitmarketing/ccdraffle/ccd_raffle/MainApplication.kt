package com.standonitmarketing.ccdraffle.ccd_raffle

import android.app.Application
import com.squareup.sdk.mobilepayments.MobilePaymentsSdk

// PRODUCTION application ID for "CCD Raffle Mobile App" (switched 2026-12-03, Eric approved).
// Must match the server: wp-config CCD_SQUARE_ENV=production. Sandbox ID is in docs/credentials.local.md.
private const val SQUARE_APPLICATION_ID = "sq0idp-QCJY5KtC2kTdkdzkjfXmPQ"

class MainApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        MobilePaymentsSdk.initialize(SQUARE_APPLICATION_ID, this)
    }
}
