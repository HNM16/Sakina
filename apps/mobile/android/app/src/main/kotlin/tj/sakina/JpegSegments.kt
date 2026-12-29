package tj.sakina

import java.io.ByteArrayOutputStream

/**
 * Keeps of a JPEG only what draws it: every application segment but the JFIF
 * header (APP0), and every comment, is left out. Plain Kotlin, no Android.
 */
object JpegSegments {
    private const val START_OF_SCAN = 0xDA
    private const val APP1 = 0xE1
    private const val APP15 = 0xEF
    private const val COMMENT = 0xFE

    fun strip(jpeg: ByteArray): ByteArray {
        fun at(i: Int) = jpeg[i].toInt() and 0xFF
        require(jpeg.size > 4 && at(0) == 0xFF && at(1) == 0xD8) { "not a JPEG" }
        val out = ByteArrayOutputStream(jpeg.size)
        out.write(jpeg, 0, 2)
        var i = 2
        while (i + 4 <= jpeg.size && at(i) == 0xFF) {
            val marker = at(i + 1)
            // From the start of the scan on it is picture data to the end.
            if (marker == START_OF_SCAN) break
            val end = i + 2 + ((at(i + 2) shl 8) or at(i + 3))
            require(end <= jpeg.size) { "cut off" }
            if (marker !in APP1..APP15 && marker != COMMENT) out.write(jpeg, i, end - i)
            i = end
        }
        out.write(jpeg, i, jpeg.size - i)
        return out.toByteArray()
    }
}
