package one.jiri.easydict

import one.jiri.easydict.api.Language

private val abbreviation = Regex("""(?<![A-Za-z0-9_])(sb|sth|st)(?![A-Za-z0-9_])\.?""")
private val slash = Regex("""(\S)\s*/\s*(?=(\S))""")
private val spaces = Regex("""[\s/]+$|\s+""")

fun speechText(text: String, language: Language): String {
    var spoken = buildString {
        var depth = 0
        for (char in text) {
            when {
                char == '(' -> {
                    depth++
                    append(' ')
                }
                char == ')' && depth > 0 -> depth--
                depth > 0 || char == '[' || char == ']' -> Unit
                char.isWhitespace() || char == '\uFEFF' -> append(' ')
                else -> append(char)
            }
        }
    }
    if (language == Language.ENGLISH) {
        spoken = abbreviation.replace(spoken) {
            if (it.groupValues[1] == "sb") "somebody" else "something"
        }
    }
    spoken = slash.replace(spoken) {
        val (left, right) = it.destructured
        if (left[0] in '0'..'9' && right[0] in '0'..'9') it.value else "$left "
    }
    return spaces.replace(spoken, " ").trim()
}
