package com.dash1971.maia_chess

fun pgnDocumentTextTests() {
    val source = "[Event \"café\"]\n\n1. e4 *"
    for ((charset, bom) in listOf(
        Charsets.UTF_8 to byteArrayOf(0xef.toByte(), 0xbb.toByte(), 0xbf.toByte()),
        Charsets.UTF_16LE to byteArrayOf(0xff.toByte(), 0xfe.toByte()),
        Charsets.UTF_16BE to byteArrayOf(0xfe.toByte(), 0xff.toByte())
    )) check(PgnDocumentText.decode(bom + source.toByteArray(charset)) == source)
    check(PgnDocumentText.decode(source.toByteArray(Charsets.UTF_8)) == source)
    val ansi = "[White \"José – café\"]\n1. e4 *"
    check(PgnDocumentText.decode(ansi.toByteArray(java.nio.charset.Charset.forName("windows-1252"))) == ansi)
    val latin = "[White \"André\"]\n1. e4 *"
    check(PgnDocumentText.decode(latin.toByteArray(Charsets.ISO_8859_1)) == latin)
    for (invalid in listOf(
        byteArrayOf(0x89.toByte(), 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a),
        byteArrayOf(0xff.toByte(), 0xfe.toByte(), 0x65),
        byteArrayOf(0x65, 0, 0x34)
    )) check(runCatching { PgnDocumentText.decode(invalid) }.isFailure)
    println("PGN document decoding checks passed: UTF-8/UTF-16 BOMs, Windows-1252/Latin-1, prose and binary rejection.")
}
