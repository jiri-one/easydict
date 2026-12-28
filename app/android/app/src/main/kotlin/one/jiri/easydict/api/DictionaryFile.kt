package one.jiri.easydict.api

import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import java.io.File
import java.io.IOException

private const val ASSETS = "flutter_assets/assets/dictionary"

/** The copy of the database that lib/data/open_dictionary_io.dart makes and opens too. */
@Synchronized
fun dictionaryFile(context: Context): File {
    val checksum = context.assets.open("$ASSETS/easydict.sha256").bufferedReader().use { it.readText() }
    val target = context.getDatabasePath("easydict-${checksum.take(16)}.sqlite")
    if (target.exists()) return target
    val directory = target.parentFile!!
    directory.mkdirs()
    // The application writes to another file, maybe at the same time.
    val partial = File(directory, "${target.name}.api.partial")
    try {
        context.assets.open("$ASSETS/easydict.sqlite").use { source ->
            partial.outputStream().use {
                source.copyTo(it, bufferSize = 1 shl 16)
                it.fd.sync()
            }
        }
        if (!partial.renameTo(target)) throw IOException("Cannot store the dictionary in $directory")
    } finally {
        partial.delete()
    }
    directory.listFiles { file -> file.isFile && file.name.startsWith("easydict-") && !file.name.startsWith(target.name) }
        ?.forEach(File::delete)
    return target
}

class AndroidSqlReader(file: File) : SqlReader {
    private val db = SQLiteDatabase.openDatabase(
        file.path, null, SQLiteDatabase.OPEN_READONLY or SQLiteDatabase.NO_LOCALIZED_COLLATORS,
    )

    override fun <T> select(sql: String, vararg arguments: String, read: (SqlReader.Row) -> T): List<T> =
        db.rawQuery(sql, arguments).use { cursor ->
            val row = CursorRow(cursor)
            buildList { while (cursor.moveToNext()) add(read(row)) }
        }

    private class CursorRow(private val cursor: Cursor) : SqlReader.Row {
        override fun text(column: Int): String? = cursor.getString(column)
        override fun int(column: Int): Int = cursor.getInt(column)
    }
}
