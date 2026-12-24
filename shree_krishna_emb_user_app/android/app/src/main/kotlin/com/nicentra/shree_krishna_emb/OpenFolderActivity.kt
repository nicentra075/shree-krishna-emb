package com.nicentra.shree_krishna_emb

import android.app.Activity
import android.os.Bundle

/** Invisible: a tap on "Download complete" goes straight to the Files app. */
class OpenFolderActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent.getStringExtra(EXTRA_FOLDER)?.let { DownloadStorage.openFolder(this, it) }
        finish()
    }

    companion object {
        const val EXTRA_FOLDER = "folder"
    }
}
