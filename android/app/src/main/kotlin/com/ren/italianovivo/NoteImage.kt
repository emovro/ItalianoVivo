package com.ren.italianovivo

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** A photo of a note made ready to send: upright, at most 1600 px a side, a small JPEG. */
object NoteImage {
    private const val MAX_SIDE = 1600
    private const val MAX_BYTES = 1_500_000

    fun prepareJpeg(file: File): ByteArray {
        val bitmap = decode(file) ?: error("无法读取照片")
        try {
            var quality = 88
            var bytes = compress(bitmap, quality)
            while (bytes.size > MAX_BYTES && quality > 60) {
                quality -= 10
                bytes = compress(bitmap, quality)
            }
            return bytes
        } finally {
            bitmap.recycle()
        }
    }

    private fun compress(bitmap: Bitmap, quality: Int): ByteArray =
        ByteArrayOutputStream().use { out ->
            check(bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)) { "无法压缩照片" }
            out.toByteArray()
        }

    /** ImageDecoder turns the photo upright itself; the rare one it cannot read is turned here. */
    private fun decode(file: File): Bitmap? = runCatching {
        ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val (width, height) = info.size.width to info.size.height
            val scale = if (width > 0 && height > 0) min(1f, MAX_SIDE.toFloat() / max(width, height)) else 1f
            if (scale < 1f) {
                decoder.setTargetSize(
                    (width * scale).roundToInt().coerceAtLeast(1),
                    (height * scale).roundToInt().coerceAtLeast(1),
                )
            }
            runCatching { decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB)) }
        }
    }.getOrNull() ?: runCatching { decodeTurned(file) }.getOrNull()

    private fun decodeTurned(file: File): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= MAX_SIDE) sample *= 2
        var bitmap = BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample })
            ?: return null
        val matrix = Matrix()
        when (ExifInterface(file.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.setScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> matrix.apply { setRotate(90f); postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> matrix.apply { setRotate(-90f); postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.setRotate(-90f)
        }
        val scale = min(1f, MAX_SIDE.toFloat() / max(bitmap.width, bitmap.height))
        if (scale < 1f) matrix.postScale(scale, scale)
        if (!matrix.isIdentity) {
            val turned = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            if (turned !== bitmap) bitmap.recycle()
            bitmap = turned
        }
        return bitmap
    }
}
