/// Minimal RFC-4180 aware CSV line splitter with whitespace trimming.
abstract final class CsvUtils {
  /// Splits CSV content into logical lines, ignoring trailing empty lines.
  static List<String> splitLines(String content) {
    final cleaned = content.startsWith('\uFEFF')
        ? content.substring(1)
        : content;
    return cleaned
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .toList();
  }

  /// Parses a single CSV line handling double-quoted fields and escaped quotes.
  static List<String> parseLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        result.add(buffer.toString().trim());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    result.add(buffer.toString().trim());
    return result;
  }

  /// Builds a normalized uppercase header-name -> column-index lookup map.
  static Map<String, int> headerIndexMap(List<String> headers) {
    final map = <String, int>{};
    for (var i = 0; i < headers.length; i++) {
      map[headers[i].trim().toUpperCase()] = i;
    }
    return map;
  }

  /// Safely reads a trimmed field from [fields] by column index.
  static String fieldAt(List<String> fields, int? index) {
    if (index == null || index < 0 || index >= fields.length) return '';
    return fields[index].trim();
  }
}
