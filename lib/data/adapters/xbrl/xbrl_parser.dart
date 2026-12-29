import 'package:xml/xml.dart';

import '../../../core/errors/app_failure.dart';
import 'xbrl_models.dart';

/// Proper DOM-based XBRL XML parser built on `package:xml` (no regex parsing).
class XbrlParser {
  const XbrlParser();

  XbrlDocument parseXml(String xmlText) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(xmlText);
    } catch (e) {
      throw FormatChangeFailure('Malformed XBRL XML document.', cause: e);
    }

    final root = doc.rootElement;
    final namespaces = <String, String>{};
    for (final attr in root.attributes) {
      if (attr.name.prefix == 'xmlns') {
        namespaces[attr.name.local] = attr.value;
      } else if (attr.name.local == 'xmlns') {
        namespaces[''] = attr.value;
      }
    }

    final contexts = <String, XbrlContext>{};
    final units = <String, XbrlUnit>{};
    final facts = <XbrlFact>[];
    final seenFactKeys = <String>{};
    var duplicateFactCount = 0;
    var malformedFactCount = 0;

    for (final child in root.childElements) {
      final local = child.name.local;

      if (local == 'context') {
        final ctx = _parseContext(child);
        if (ctx != null) contexts[ctx.id] = ctx;
        continue;
      }

      if (local == 'unit') {
        final unit = _parseUnit(child);
        if (unit != null) units[unit.id] = unit;
        continue;
      }

      // Skip XBRL linkbase metadata elements.
      if (local == 'schemaRef' ||
          local == 'linkbaseRef' ||
          local == 'roleRef' ||
          local == 'arcroleRef') {
        continue;
      }

      final contextRef = child.getAttribute('contextRef');
      if (contextRef == null || contextRef.trim().isEmpty) {
        continue;
      }

      final unitRef = child.getAttribute('unitRef');
      final decimals = child.getAttribute('decimals');
      final nilAttr =
          child.getAttribute(
            'nil',
            namespace: 'http://www.w3.org/2001/XMLSchema-instance',
          ) ??
          child.getAttribute('xsi:nil');
      final isNil = nilAttr?.toLowerCase() == 'true';
      final rawValue = child.innerText.trim();

      final dedupKey = '${child.name.qualified}|$contextRef|${unitRef ?? ''}';
      if (!seenFactKeys.add(dedupKey)) {
        duplicateFactCount++;
        continue;
      }

      double? numericValue;
      if (!isNil && unitRef != null && rawValue.isNotEmpty) {
        final parsed = double.tryParse(rawValue.replaceAll(',', ''));
        if (parsed == null || !parsed.isFinite) {
          malformedFactCount++;
          continue;
        }
        numericValue = parsed;
      }

      facts.add(
        XbrlFact(
          qName: child.name.qualified,
          localName: local,
          contextRef: contextRef,
          unitRef: unitRef,
          rawValue: rawValue,
          numericValue: numericValue,
          decimals: decimals,
          isNil: isNil,
        ),
      );
    }

    return XbrlDocument(
      namespaces: namespaces,
      contexts: contexts,
      units: units,
      facts: facts,
      duplicateFactCount: duplicateFactCount,
      malformedFactCount: malformedFactCount,
    );
  }

  XbrlContext? _parseContext(XmlElement el) {
    final id = el.getAttribute('id');
    if (id == null || id.isEmpty) return null;

    var entityId = '';
    String? instant;
    String? start;
    String? end;
    var hasDimension = false;

    for (final child in el.childElements) {
      if (child.name.local == 'entity') {
        for (final ec in child.childElements) {
          if (ec.name.local == 'identifier') {
            entityId = ec.innerText.trim();
          } else if (ec.name.local == 'segment') {
            hasDimension = true;
          }
        }
      } else if (child.name.local == 'period') {
        for (final pc in child.childElements) {
          if (pc.name.local == 'instant') {
            instant = pc.innerText.trim();
          } else if (pc.name.local == 'startDate') {
            start = pc.innerText.trim();
          } else if (pc.name.local == 'endDate') {
            end = pc.innerText.trim();
          }
        }
      } else if (child.name.local == 'scenario') {
        hasDimension = true;
      }
    }

    return XbrlContext(
      id: id,
      entityIdentifier: entityId,
      instantDate: instant,
      startDate: start,
      endDate: end,
      hasDimension: hasDimension,
    );
  }

  XbrlUnit? _parseUnit(XmlElement el) {
    final id = el.getAttribute('id');
    if (id == null || id.isEmpty) return null;

    final measure = el.innerText.replaceAll(RegExp(r'\s+'), ' ').trim();
    final lower = measure.toLowerCase();
    final isPerShare = lower.contains('inr') && lower.contains('shares');
    final isMonetary = lower.contains('iso4217:inr') && !isPerShare;
    final isShares = lower.contains('shares') && !isPerShare;
    final isPure = lower.contains('pure');

    return XbrlUnit(
      id: id,
      measure: measure,
      isMonetary: isMonetary,
      isPerShare: isPerShare,
      isShares: isShares,
      isPure: isPure,
    );
  }
}
