package com.example.rc_design_suite_app

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.File

/**
 * The door an exported project leaves through.
 *
 * An export is written to the app's own cache first and then handed to whatever
 * the engineer picks - Files, Drive, WhatsApp - as a content:// URI, because a
 * file:// URI from one app to another has been refused since Android 7.0. This
 * provider serves that folder and nothing else: read only, not exported, and a
 * path that climbs out of the folder is refused.
 */
class ExportProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor =
        ParcelFileDescriptor.open(fileFor(uri), ParcelFileDescriptor.MODE_READ_ONLY)

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        val file = fileFor(uri)
        val columns = projection
            ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        val cursor = MatrixCursor(columns, 1)
        val row = cursor.newRow()
        for (column in columns) {
            when (column) {
                OpenableColumns.DISPLAY_NAME -> row.add(file.name)
                OpenableColumns.SIZE -> row.add(file.length())
                else -> row.add(null)
            }
        }
        return cursor
    }

    override fun getType(uri: Uri): String = "application/json"

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    private fun fileFor(uri: Uri): File {
        val name = uri.lastPathSegment ?: throw IllegalArgumentException("no file named")
        val dir = File(context!!.cacheDir, "exports").canonicalFile
        val file = File(dir, name).canonicalFile
        if (!file.path.startsWith(dir.path + File.separator)) {
            throw IllegalArgumentException("outside the exports folder")
        }
        if (!file.isFile) throw IllegalArgumentException("no such file")
        return file
    }
}
