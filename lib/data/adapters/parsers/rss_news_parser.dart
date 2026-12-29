import 'dart:convert';

import '../../../core/errors/app_failure.dart';
import '../models/adapter_models.dart';

/// Normalized news article metadata stored without republishing copyrighted bodies.
class NormalizedNewsArticle {
  const NormalizedNewsArticle({
    required this.url,
    required this.title,
    required this.publisher,
    required this.publishedAt,
    required this.source,
    required this.fetchedAt,
    this.summary,
    this.category,
    this.isOfficialAnnouncement = false,
  });

  final String url;
  final String title;
  final String? summary;
  final String publisher;
  final String? category;
  final DateTime publishedAt;
  final String source;
  final DateTime fetchedAt;
  final bool isOfficialAnnouncement;
}

/// Lightweight dependency-free RSS 2.0 XML parser handling CDATA, missing
/// timestamps, and malformed feeds safely.
class RssNewsParser {
  const RssNewsParser();

  static const _months = {
    'JAN': 1,
    'FEB': 2,
    'MAR': 3,
    'APR': 4,
    'MAY': 5,
    'JUN': 6,
    'JUL': 7,
    'AUG': 8,
    'SEP': 9,
    'OCT': 10,
    'NOV': 11,
    'DEC': 12,
  };

  List<NormalizedNewsArticle> parseBytes(
    List<int> bytes, {
    required String publisher,
    required String source,
    required DateTime fetchedAt,
  }) {
    final xml = utf8.decode(bytes, allowMalformed: true);
    return parseXml(
      xml,
      publisher: publisher,
      source: source,
      fetchedAt: fetchedAt,
    );
  }

  List<NormalizedNewsArticle> parseXml(
    String xml, {
    required String publisher,
    required String source,
    required DateTime fetchedAt,
  }) {
    if (!xml.contains('<item') || !xml.contains('</item>')) {
      throw const FormatChangeFailure(
        'RSS feed is malformed or contains no <item> entries.',
      );
    }

    final itemMatches = RegExp(
      r'<item\b[^>]*>([\s\S]*?)</item>',
      caseSensitive: false,
    ).allMatches(xml);

    final articles = <NormalizedNewsArticle>[];
    final seenUrls = <String>{};

    for (final match in itemMatches) {
      final block = match.group(1) ?? '';
      final title = _extractTag(block, 'title');
      final link = _extractTag(block, 'link');
      final description = _extractTag(block, 'description');
      final rawDate = _extractTag(block, 'pubDate');

      if (title.isEmpty || link.isEmpty) continue;
      if (!seenUrls.add(link)) continue;

      final publishedAt = _parseRfc2822OrIso(rawDate) ?? fetchedAt.toUtc();

      articles.add(
        NormalizedNewsArticle(
          url: link,
          title: title,
          summary: description.isEmpty ? null : _stripHtml(description),
          publisher: publisher,
          category: _categorize(title),
          publishedAt: publishedAt,
          source: source,
          fetchedAt: fetchedAt.toUtc(),
        ),
      );
    }

    return articles;
  }

  /// Links article titles/summaries to known uppercase instrument symbols.
  List<int> matchInstrumentIds(
    NormalizedNewsArticle article,
    Map<String, int> symbolToId,
  ) {
    final haystack = '${article.title} ${article.summary ?? ''}'.toUpperCase();
    final matched = <int>{};
    for (final entry in symbolToId.entries) {
      final sym = entry.key.toUpperCase();
      if (sym.length < 2) continue;
      final pattern = RegExp(r'\b' + RegExp.escape(sym) + r'\b');
      if (pattern.hasMatch(haystack)) {
        matched.add(entry.value);
      }
    }
    return matched.toList();
  }

  String _extractTag(String block, String tag) {
    final match = RegExp(
      '<$tag[^>]*>([\\s\\S]*?)</$tag>',
      caseSensitive: false,
    ).firstMatch(block);
    if (match == null) return '';
    var value = match.group(1) ?? '';
    // Strip CDATA wrapper if present.
    final cdata = RegExp(
      r'^\s*<!\[CDATA\[([\s\S]*?)\]\]>\s*$',
    ).firstMatch(value);
    if (cdata != null) value = cdata.group(1) ?? '';
    return _decodeEntities(value).trim();
  }

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _decodeEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'");
  }

  DateTime? _parseRfc2822OrIso(String raw) {
    if (raw.isEmpty) return null;
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso.toUtc();

    // e.g. Tue, 29 Dec 2026 12:15:11 +0530
    final m = RegExp(
      r'^[A-Za-z]{3},\s+(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})',
    ).firstMatch(raw.trim());
    if (m == null) return null;

    final day = int.parse(m.group(1)!);
    final month = _months[m.group(2)!.toUpperCase()];
    final year = int.parse(m.group(3)!);
    final hour = int.parse(m.group(4)!);
    final minute = int.parse(m.group(5)!);
    final second = int.parse(m.group(6)!);
    if (month == null) return null;
    return DateTime.utc(year, month, day, hour, minute, second);
  }

  String _categorize(String title) {
    final t = title.toLowerCase();
    if (t.contains('q1') ||
        t.contains('q2') ||
        t.contains('q3') ||
        t.contains('q4') ||
        t.contains('profit') ||
        t.contains('earnings')) {
      return 'COMPANY_RESULTS';
    }
    if (t.contains('dividend') || t.contains('bonus') || t.contains('split')) {
      return 'CORPORATE_ACTIONS';
    }
    if (t.contains('rbi') ||
        t.contains('inflation') ||
        t.contains('gdp') ||
        t.contains('fed')) {
      return 'MACROECONOMICS';
    }
    if (t.contains('sebi') ||
        t.contains('regulation') ||
        t.contains('policy')) {
      return 'REGULATION_POLICY';
    }
    if (t.contains('order') || t.contains('contract')) {
      return 'ORDERS_CONTRACTS';
    }
    return 'MARKET_DEVELOPMENTS';
  }
}

/// Convenience helper wrapping [RssNewsParser] inside the common adapter status model.
typedef NewsSyncSummary = AdapterSyncResult;
