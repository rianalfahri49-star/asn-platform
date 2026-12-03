package com.suksescpns.nativeapp

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.provider.Settings
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import java.util.concurrent.Executors

class GalleryActivity : Activity() {
    private data class MediaItem(val uri: Uri, val name: String, val mimeType: String)

    private val executor = Executors.newSingleThreadExecutor()
    private val items = mutableListOf<MediaItem>()
    private val pageSize = 100
    private var hasMore = false
    private var loading = false
    private var status = ""
    private var loadGeneration = 0
    private var permissionDialogOpen = false
    private val ink = Color.rgb(31, 54, 47)
    private val background = Color.rgb(243, 247, 243)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        render()
    }

    override fun onResume() {
        super.onResume()
        if (!permissionDialogOpen) refreshMedia()
    }

    override fun onDestroy() {
        loadGeneration++
        executor.shutdownNow()
        super.onDestroy()
    }

    private fun granted(permission: String): Boolean =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun canReadImages(): Boolean = when {
        Build.VERSION.SDK_INT >= 33 -> granted(Manifest.permission.READ_MEDIA_IMAGES)
        else -> granted(Manifest.permission.READ_EXTERNAL_STORAGE)
    }

    private fun canReadVideos(): Boolean = when {
        Build.VERSION.SDK_INT >= 33 -> granted(Manifest.permission.READ_MEDIA_VIDEO)
        else -> granted(Manifest.permission.READ_EXTERNAL_STORAGE)
    }

    private fun hasSelectedAccess(): Boolean =
        Build.VERSION.SDK_INT >= 34 && granted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)

    private fun requestMediaAccess() {
        val permissions = when {
            Build.VERSION.SDK_INT >= 34 -> arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO,
                Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED,
            )
            Build.VERSION.SDK_INT >= 33 -> arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO,
            )
            else -> arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        val showRationale = permissions.any { shouldShowRequestPermissionRationale(it) }
        if (showRationale) {
            AlertDialog.Builder(this)
                .setTitle("Akses galeri")
                .setMessage("Akses foto dan video digunakan hanya untuk menampilkan galeri di perangkat. Media tidak diunggah oleh fitur ini.")
                .setNegativeButton("Batal", null)
                .setPositiveButton("Lanjutkan") { _, _ -> launchPermissionRequest(permissions) }
                .show()
        } else {
            launchPermissionRequest(permissions)
        }
    }

    private fun launchPermissionRequest(permissions: Array<String>) {
        permissionDialogOpen = true
        requestPermissions(permissions, 101)
    }

    @Deprecated("Platform callback")
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 101) return
        permissionDialogOpen = false
        status = if (!canReadImages() && !canReadVideos() && !hasSelectedAccess()) {
            "Akses belum diberikan. Coba lagi atau ubah izin di pengaturan aplikasi."
        } else ""
        refreshMedia()
    }

    private fun refreshMedia() {
        loadGeneration++
        items.clear()
        hasMore = false
        loading = false
        if (canReadImages() || canReadVideos() || hasSelectedAccess()) loadPage() else render()
    }

    private fun loadPage() {
        if (loading) return
        val includeImages = canReadImages() || hasSelectedAccess()
        val includeVideos = canReadVideos() || hasSelectedAccess()
        if (!includeImages && !includeVideos) {
            render()
            return
        }
        val generation = loadGeneration
        val offset = items.size
        loading = true
        status = ""
        render()
        executor.execute {
            val result = runCatching { queryMedia(includeImages, includeVideos, offset) }
            runOnUiThread {
                if (isFinishing || isDestroyed || generation != loadGeneration) return@runOnUiThread
                loading = false
                result.onSuccess { page ->
                    items.addAll(page)
                    hasMore = page.size == pageSize
                }.onFailure {
                    hasMore = false
                    status = "Galeri tidak dapat dimuat. Periksa izin dan coba lagi."
                }
                render()
            }
        }
    }

    private fun queryMedia(images: Boolean, videos: Boolean, offset: Int): List<MediaItem> {
        val mediaTypes = buildList {
            if (images) add(MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString())
            if (videos) add(MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString())
        }
        val collection = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns._ID,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.MEDIA_TYPE,
        )
        val args = Bundle().apply {
            putString(ContentResolver.QUERY_ARG_SQL_SELECTION, "${MediaStore.Files.FileColumns.MEDIA_TYPE} IN (${mediaTypes.joinToString { "?" }})")
            putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, mediaTypes.toTypedArray())
            putStringArray(ContentResolver.QUERY_ARG_SORT_COLUMNS, arrayOf(MediaStore.Files.FileColumns.DATE_ADDED, MediaStore.Files.FileColumns._ID))
            putInt(ContentResolver.QUERY_ARG_SORT_DIRECTION, ContentResolver.QUERY_SORT_DIRECTION_DESCENDING)
            putInt(ContentResolver.QUERY_ARG_LIMIT, pageSize)
            putInt(ContentResolver.QUERY_ARG_OFFSET, offset)
        }
        val results = mutableListOf<MediaItem>()
        contentResolver.query(collection, projection, args, null)?.use { cursor ->
            val idColumn = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns._ID)
            val nameColumn = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
            val mimeColumn = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)
            val typeColumn = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)
            while (cursor.moveToNext()) {
                val video = cursor.getInt(typeColumn) == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
                val base = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                results.add(MediaItem(
                    uri = ContentUris.withAppendedId(base, cursor.getLong(idColumn)),
                    name = cursor.getString(nameColumn) ?: if (video) "Video" else "Foto",
                    mimeType = cursor.getString(mimeColumn) ?: if (video) "video/*" else "image/*",
                ))
            }
        } ?: throw IllegalStateException("Media provider unavailable")
        return results
    }

    private fun render() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(this@GalleryActivity.background)
            setPadding(dp(20), dp(16), dp(20), dp(16))
        }
        setContentView(root)
        root.addView(Button(this).apply { text = "Kembali"; setOnClickListener { finish() } })
        root.addView(TextView(this).apply {
            text = "Galeri perangkat"
            textSize = 26f
            setTextColor(ink)
            setPadding(0, dp(12), 0, dp(8))
        })
        val scroll = ScrollView(this)
        root.addView(scroll, LinearLayout.LayoutParams(-1, 0, 1f))
        val content = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        scroll.addView(content)
        val hasAccess = canReadImages() || canReadVideos() || hasSelectedAccess()
        val description = when {
            hasSelectedAccess() && !(canReadImages() && canReadVideos()) -> "Hanya media yang dipilih atau jenis media yang diizinkan ditampilkan."
            hasAccess && !(canReadImages() && canReadVideos()) -> "Hanya jenis media yang diizinkan ditampilkan."
            hasAccess -> "Foto dan video di perangkat, dari yang terbaru."
            else -> "Berikan akses untuk melihat foto dan video di perangkat. Fitur ini tidak mengunggah media."
        }
        content.addView(label(description))
        if (status.isNotBlank()) content.addView(label(status))
        if (!hasAccess || (Build.VERSION.SDK_INT >= 34 && hasSelectedAccess() && !(canReadImages() && canReadVideos()))) {
            content.addView(Button(this).apply {
                text = if (hasAccess) "Ubah pilihan media" else "Izinkan akses galeri"
                setOnClickListener { requestMediaAccess() }
            })
        }
        if (!hasAccess || !(canReadImages() && canReadVideos())) {
            content.addView(Button(this).apply {
                text = "Buka pengaturan izin"
                setOnClickListener {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                }
            })
        }
        if (loading) content.addView(label("Memuat galeri..."))
        if (hasAccess && !loading && items.isEmpty() && status.isBlank()) content.addView(label("Tidak ada foto atau video yang dapat ditampilkan."))
        items.forEach { item ->
            content.addView(Button(this).apply {
                text = "${if (item.mimeType.startsWith("video/")) "Video" else "Foto"}: ${item.name}"
                gravity = Gravity.START or Gravity.CENTER_VERTICAL
                contentDescription = "Buka $text"
                setOnClickListener { openMedia(item) }
            })
        }
        if (hasMore && !loading) content.addView(Button(this).apply {
            text = "Muat lebih banyak"
            setOnClickListener { loadPage() }
        })
        if (hasAccess && !loading) content.addView(Button(this).apply {
            text = "Muat ulang"
            setOnClickListener { status = ""; refreshMedia() }
        })
    }

    private fun openMedia(item: MediaItem) {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(item.uri, item.mimeType)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            startActivity(intent)
        } catch (_: Exception) {
            status = "Media tidak dapat dibuka. Periksa izin atau aplikasi penampil media."
            render()
        }
    }

    private fun label(value: String): TextView = TextView(this).apply {
        text = value
        textSize = 14f
        setTextColor(ink)
        setPadding(0, dp(8), 0, dp(8))
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()
}
