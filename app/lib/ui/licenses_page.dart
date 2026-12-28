import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'keyboard.dart';
import 'page_list.dart';

/// [LicensePage] can't be read by keyboard in a wide window.
class LicensesPage extends StatelessWidget {
  const LicensesPage({super.key, required this.copyright});

  final String copyright;

  Future<Map<String, List<LicenseEntry>>> _load() async {
    final packages = SplayTreeMap<String, List<LicenseEntry>>();
    await for (final entry in LicenseRegistry.licenses) {
      for (final package in entry.packages) {
        (packages[package] ??= []).add(entry);
      }
    }
    return packages;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _load(),
    builder: (context, snapshot) => PageList(
      title: AppLocalizations.of(context).licenses,
      children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(copyright)),
        if (snapshot.hasError) Text('${snapshot.error}'),
        for (final MapEntry(key: package, value: licenses)
            in (snapshot.data ?? const {}).entries)
          focusAround(
            ListTile(
              title: Text(package),
              subtitle: Text(
                MaterialLocalizations.of(context)
                    .licensesPackageDetailText(licenses.length),
              ),
              onTap: () => openPage(context, _LicenseText(package, licenses)),
            ),
          ),
      ],
    ),
  );
}

class _LicenseText extends StatelessWidget {
  const _LicenseText(this.package, this.licenses);

  final String package;
  final List<LicenseEntry> licenses;

  @override
  Widget build(BuildContext context) => PageList(
    title: package,
    padding: const EdgeInsets.all(16),
    children: [
      for (final license in licenses) ...[
        const Divider(),
        for (final LicenseParagraph(:text, :indent) in license.paragraphs)
          Padding(
            padding: EdgeInsets.only(left: 16.0 * max(indent, 0), top: 8),
            child: Text(
              text,
              textAlign: indent == LicenseParagraph.centeredIndent
                  ? TextAlign.center
                  : null,
            ),
          ),
      ],
    ],
  );
}
