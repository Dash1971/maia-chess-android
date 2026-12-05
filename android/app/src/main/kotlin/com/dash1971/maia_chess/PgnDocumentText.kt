package com.dash1971.maia_chess

import java.io.IOException
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction
import java.nio.charset.CharacterCodingException
import java.nio.charset.Charset

/** Decode document bytes once; never silently replace malformed binary input. */
internal object PgnDocumentText {
    fun decode(bytes: ByteArray): String {
        val (charset, offset) = when {
            bytes.size >= 2 && bytes[0] == 0xff.toByte() && bytes[1] == 0xfe.toByte() -> Charsets.UTF_16LE to 2
            bytes.size >= 2 && bytes[0] == 0xfe.toByte() && bytes[1] == 0xff.toByte() -> Charsets.UTF_16BE to 2
            bytes.size >= 3 && bytes[0] == 0xef.toByte() && bytes[1] == 0xbb.toByte() && bytes[2] == 0xbf.toByte() -> Charsets.UTF_8 to 3
            else -> Charsets.UTF_8 to 0
        }
        fun decodeWith(encoding: Charset) = encoding.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT)
            .decode(ByteBuffer.wrap(bytes, offset, bytes.size - offset)).toString()
        val text = try { decodeWith(charset) }
            catch (error: CharacterCodingException) {
                if (offset != 0) throw error // A declared BOM never falls back.
                decodeWith(Charset.forName("windows-1252"))
            }
        if (text.any { Character.isISOControl(it) && it !in "\t\r\n" }) throw IOException("PGN contains binary data")
        if (text.toByteArray(Charsets.UTF_8).size > 5 * 1024 * 1024) throw IOException("PGN exceeds 5 MB")
        return text
    }
}
