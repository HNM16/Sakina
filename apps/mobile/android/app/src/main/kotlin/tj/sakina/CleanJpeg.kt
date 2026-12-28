package tj.sakina

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Rect
import android.media.ExifInterface
import android.os.Build
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * A picture as a new JPEG: upright, within a longest side and a size in bytes,
 * and with nothing in it but the picture.
 */
object CleanJpeg {
    private val qualities = intArrayOf(85, 75, 65, 55, 45, 35)

    /**
     * Null when the picture cannot be made to fit [maxBytes]. Throws when the
     * file cannot be read as a picture.
     */
    fun make(file: File, longestSide: Int, maxBytes: Int): ByteArray? {
        var picture = flatten(decode(file, longestSide), longestSide)
        try {
            while (true) {
                for (quality in qualities) {
                    val out = ByteArrayOutputStream()
                    if (!picture.compress(Bitmap.CompressFormat.JPEG, quality, out)) {
                        throw IOException("could not write a JPEG")
                    }
                    val bytes = JpegSegments.strip(out.toByteArray())
                    if (bytes.size <= maxBytes) return bytes
                }
                // The lowest quality is still too big: a smaller picture.
                val width = (picture.width * 0.8).roundToInt()
                val height = (picture.height * 0.8).roundToInt()
                if (width < 32 || height < 32) return null
                val smaller = Bitmap.createScaledBitmap(picture, width, height, true)
                picture.recycle()
                picture = smaller
            }
        } finally {
            picture.recycle()
        }
    }

    /**
     * The same picture made to be sent, written to [to] at one [quality]. Gives
     * its width and height, and throws when the file cannot be read as a
     * picture.
     */
    fun smaller(file: File, longestSide: Int, quality: Int, to: File): Pair<Int, Int> {
        val picture = flatten(decode(file, longestSide), longestSide)
        try {
            val out = ByteArrayOutputStream()
            if (!picture.compress(Bitmap.CompressFormat.JPEG, quality, out)) {
                throw IOException("could not write a JPEG")
            }
            to.writeBytes(JpegSegments.strip(out.toByteArray()))
            return picture.width to picture.height
        } finally {
            picture.recycle()
        }
    }

    /** How wide and how high a picture is as it is seen, or null. */
    fun size(file: File): Pair<Int, Int>? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val lying = orientation(file) >= ExifInterface.ORIENTATION_TRANSPOSE
        return if (lying) bounds.outHeight to bounds.outWidth else bounds.outWidth to bounds.outHeight
    }

    private fun orientation(file: File): Int = runCatching {
        ExifInterface(file.path).getAttributeInt(
            ExifInterface.TAG_ORIENTATION,
            ExifInterface.ORIENTATION_NORMAL,
        )
    }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)

    /** The picture, upright, decoded no larger than it needs to be. */
    private fun decode(file: File, longestSide: Int): Bitmap {
        if (Build.VERSION.SDK_INT >= 28) {
            // ImageDecoder turns the picture by its orientation itself.
            return ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
                val longest = max(info.size.width, info.size.height)
                if (longest > longestSide) {
                    val scale = longestSide.toDouble() / longest
                    decoder.setTargetSize(
                        max(1, (info.size.width * scale).roundToInt()),
                        max(1, (info.size.height * scale).roundToInt()),
                    )
                }
            }
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= longestSide) sample *= 2
        val decoded = BitmapFactory.decodeFile(
            file.path,
            BitmapFactory.Options().apply { inSampleSize = sample },
        ) ?: throw IOException("not a picture")
        return upright(decoded, file)
    }

    /** Android 7 and 8.0: the orientation is applied by hand. */
    private fun upright(bitmap: Bitmap, file: File): Bitmap {
        val turn = Matrix()
        when (orientation(file)) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> turn.setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> turn.setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> turn.setScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                turn.setRotate(90f)
                turn.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_90 -> turn.setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                turn.setRotate(270f)
                turn.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_270 -> turn.setRotate(270f)
            else -> return bitmap
        }
        val turned = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, turn, true)
        if (turned !== bitmap) bitmap.recycle()
        return turned
    }

    /**
     * Onto white, in sRGB, at the final size. A JPEG has no see-through parts,
     * and left alone they would come out black.
     */
    private fun flatten(source: Bitmap, longestSide: Int): Bitmap {
        val scale = minOf(1.0, longestSide.toDouble() / max(source.width, source.height))
        val width = max(1, (source.width * scale).roundToInt())
        val height = max(1, (source.height * scale).roundToInt())
        val flat = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(flat)
        canvas.drawColor(Color.WHITE)
        canvas.drawBitmap(source, null, Rect(0, 0, width, height), Paint(Paint.FILTER_BITMAP_FLAG))
        source.recycle()
        return flat
    }
}
