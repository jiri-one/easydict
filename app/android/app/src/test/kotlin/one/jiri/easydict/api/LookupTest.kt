package one.jiri.easydict.api

import java.io.File
import java.sql.Connection
import java.sql.DriverManager
import java.sql.ResultSet
import org.json.JSONArray
import org.json.JSONObject
import org.junit.AfterClass
import org.junit.Assert.assertEquals
import org.junit.BeforeClass
import org.junit.Test

/**
 * The cases of test/lookup_test.dart. LOOKUP_DATABASE and LOOKUP_CASES check
 * answers of easydict-api to other words, for example with the whole dictionary.
 */
class LookupTest {
    @Test
    fun answersLikeDart() {
        val cases = JSONArray(File(System.getenv("LOOKUP_CASES") ?: "$FIXTURES/lookup/cases.json").readText())
        val differences = (0 until cases.length()).mapNotNull { index ->
            val case = cases.getJSONObject(index)
            val params = case.getJSONObject("params")
            val expected = plain(case.opt("result") ?: case.get("error"))
            val answer = try {
                plain(api.call(1, case.getString("method"), params))
            } catch (error: ApiException) {
                error.code
            }
            if (answer == expected) null else "$params\n  expected $expected\n  answered $answer"
        }
        assertEquals("", differences.take(20).joinToString("\n"))
    }

    private fun plain(value: Any?): Any? = when (value) {
        is JSONObject -> value.keys().asSequence().associateWith { plain(value.get(it)) }
        is JSONArray -> List(value.length()) { plain(value.get(it)) }
        else -> value
    }

    companion object {
        private const val FIXTURES = "../../test/fixtures"

        private lateinit var connection: Connection
        private lateinit var api: Api

        @BeforeClass
        @JvmStatic
        fun openDatabase() {
            val database = System.getenv("LOOKUP_DATABASE") ?: buildDatabase()
            connection = DriverManager.getConnection("jdbc:sqlite:$database")
            api = Api("test", Translator(File("missing"))) { Dictionary(JdbcReader(connection)) }
        }

        @AfterClass
        @JvmStatic
        fun closeDatabase() = connection.close()

        private fun buildDatabase(): String {
            val database = File.createTempFile("lookup", ".sqlite").apply { deleteOnExit() }
            val build = ProcessBuilder(
                "python3", "../../../data/tools/build_db.py", database.path,
                "--en-cs", "$FIXTURES/lookup/en-cs.txt",
                "--english-forms", "$FIXTURES/lookup/en-forms.tsv",
                "--wiktionary", "$FIXTURES/lookup/cs-forms.tsv",
                "--hunspell-dir", "$FIXTURES/hunspell",
            ).redirectErrorStream(true).start()
            val output = build.inputStream.bufferedReader().readText()
            assertEquals(output, 0, build.waitFor())
            return database.path
        }
    }

    private class JdbcReader(private val connection: Connection) : SqlReader {
        override fun <T> select(sql: String, vararg arguments: String, read: (SqlReader.Row) -> T): List<T> =
            connection.prepareStatement(sql).use { statement ->
                arguments.forEachIndexed { index, value -> statement.setString(index + 1, value) }
                statement.executeQuery().use { rows ->
                    val row = JdbcRow(rows)
                    buildList { while (rows.next()) add(read(row)) }
                }
            }
    }

    private class JdbcRow(private val rows: ResultSet) : SqlReader.Row {
        override fun text(column: Int): String? = rows.getString(column + 1)
        override fun int(column: Int): Int = rows.getInt(column + 1)
    }
}
