import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/native_bridge.dart';
import 'data/localization.dart';

class DebloaterScreen extends StatefulWidget {
  final String language;
  const DebloaterScreen({super.key, required this.language});
  @override State<DebloaterScreen> createState() => _DebloaterScreenState();
}

class _DebloaterScreenState extends State<DebloaterScreen> {
  List<Map<String, dynamic>> apps = [];
  final Set<String> selected = {};
  List<String> removed = [];
  String query = '';
  String filter = 'All';
  bool loading = true;
  bool working = false;
  bool showRestore = false;
  String? error;
  String tx(String value) => tr(value, widget.language);

  static const safePackages = <String>{
    'com.miui.analytics', 'com.miui.msa.global', 'com.miui.bugreport',
    'com.xiaomi.mipicks', 'com.miui.player', 'com.miui.videoplayer',
    'com.miui.systemAdSolution', 'com.miui.systemAdSolution.plugin',
  };
  static const mediumPackages = <String>{
    'com.miui.hybrid', 'com.miui.hybrid.accessory', 'com.miui.micloudsync',
    'com.miui.cloudservice', 'com.miui.backup', 'com.xiaomi.account',
    'com.xiaomi.finddevice', 'com.miui.yellowpage', 'com.miui.daemon',
    'com.miui.powerkeeper', 'com.miui.securityadd', 'com.miui.cleanmaster',
  };
  static const blockedPackages = <String>{
    'com.google.android.gms', 'com.google.android.gsf', 'com.android.vending',
    'com.google.android.webview', 'com.android.webview',
    'com.android.providers.downloads', 'com.android.providers.downloads.ui',
    'com.android.bluetooth', 'com.android.nfc', 'com.android.inputmethod.latin',
    'com.google.android.inputmethod.latin', 'com.android.providers.media',
    'com.android.documentsui', 'com.android.externalstorage',
  };
  static const bootloopPackages = <String>{
    'android', 'com.android.systemui', 'com.android.settings',
    'com.miui.home', 'com.android.launcher3', 'com.android.phone',
    'com.android.server.telecom', 'com.android.providers.settings',
    'com.android.providers.telephony', 'com.android.permissioncontroller',
    'com.google.android.permissioncontroller', 'com.android.packageinstaller',
    'com.google.android.packageinstaller', 'com.miui.securitycenter',
    'com.android.shell', 'com.android.system', 'com.android.framework',
  };

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([NativeBridge.installedApps(), _loadRemoved()]);
      if (!mounted) return;
      setState(() {
        apps = (results[0] as List<Map<String, dynamic>>);
        removed = results[1] as List<String>;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = e.toString(); });
    }
  }

  Future<List<String>> _loadRemoved() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('onicore_removed_packages') ?? <String>[];
  }

  String riskOf(Map<String, dynamic> app) {
    final p = app['packageName'] as String? ?? '';
    if (bootloopPackages.contains(p)) return 'Bootloop';
    if (blockedPackages.contains(p)) return 'Blocked';
    if (safePackages.contains(p)) return 'Safe';
    if (mediumPackages.contains(p)) return 'Medium';
    // User-installed apps can normally be uninstalled independently.
    // Unknown system packages are never guessed to be safe.
    if (app['system'] != true) return 'Safe';
    return 'Unknown';
  }

  String riskLabel(String risk) => switch (risk) {
    'Safe' => tx('Safe to remove'),
    'Medium' => tx('Medium risk'),
    'Blocked' => tx('Do not remove'),
    'Bootloop' => tx('Bootloop risk'),
    'Unknown' => tx('Not checked'),
    _ => risk,
  };

  Color riskColor(String risk, ColorScheme c) => switch (risk) {
    'Safe' => Colors.green,
    'Medium' => Colors.orange,
    'Blocked' => Colors.red.shade700,
    'Bootloop' => const Color(0xFFB00020),
    'Unknown' => Colors.blueGrey,
    _ => c.primary,
  };

  List<Map<String, dynamic>> get filtered {
    final source = showRestore ? <Map<String, dynamic>>[] : apps;
    return source.where((a) {
      final name = '${a['label']} ${a['packageName']}'.toLowerCase();
      if (query.isNotEmpty && !name.contains(query.toLowerCase())) return false;
      if (filter != 'All' && riskOf(a) != filter) return false;
      return true;
    }).toList();
  }

  Future<void> _removeSelected() async {
    final chosen = apps.where((a) => selected.contains(a['packageName'])).toList();
    if (chosen.isEmpty || working) return;
    final blocked = chosen.where((a) => ['Blocked', 'Bootloop'].contains(riskOf(a))).toList();
    if (blocked.isNotEmpty) {
      _message(tx('OniCore blocked this operation because the selection contains protected system packages.'));
      return;
    }
    final medium = chosen.where((a) => riskOf(a) == 'Medium').toList();
    final unknown = chosen.where((a) => riskOf(a) == 'Unknown').toList();
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tx('Confirm removal')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tx('Selected apps will be uninstalled for Android user 0. System APK files are not physically erased and can often be restored.')),
        if (medium.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(tx('Warning: medium-risk system packages may affect device features.'), style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w700)),
        ],
        if (unknown.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(tx('Warning: these system packages are not in the verified database. Their impact is unknown; do not remove them unless you have checked the exact package for your firmware.'), style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w700)),
        ],
        const SizedBox(height: 12),
        ...chosen.map((a) => Padding(padding: const EdgeInsets.only(bottom: 5), child: Text('${a['label']}\n${a['packageName']} · ${riskLabel(riskOf(a))}', style: const TextStyle(fontSize: 12)))),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tx('Cancel'))), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tx('Uninstall')))],
    ));
    if (confirmed != true) return;
    setState(() => working = true);
    final successful = <String>[];
    final failed = <String>[];
    for (final app in chosen) {
      final pkg = app['packageName'] as String;
      final ok = await NativeBridge.removePackage(pkg);
      (ok ? successful : failed).add(pkg);
    }
    final prefs = await SharedPreferences.getInstance();
    final restorableSystemPackages = chosen.where((a) => successful.contains(a['packageName']) && a['system'] == true).map((a) => a['packageName'] as String);
    final updated = {...(prefs.getStringList('onicore_removed_packages') ?? <String>[]), ...restorableSystemPackages}.toList();
    await prefs.setStringList('onicore_removed_packages', updated);
    if (!mounted) return;
    setState(() { selected.clear(); removed = updated; working = false; });
    await _load();
    if (mounted) _message('${tx('Removed')}: ${successful.length} · ${tx('Failed')}: ${failed.length}');
  }

  Future<void> _restore(String pkg) async {
    setState(() => working = true);
    final ok = await NativeBridge.restorePackage(pkg);
    final prefs = await SharedPreferences.getInstance();
    if (ok) {
      removed.remove(pkg);
      await prefs.setStringList('onicore_removed_packages', removed);
    }
    if (!mounted) return;
    setState(() => working = false);
    await _load();
    if (mounted) _message(ok ? '${tx('Restored')}: $pkg' : '${tx('Restore failed')}: $pkg');
  }

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

  @override Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(tx('Debloater'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))), IconButton(onPressed: loading || working ? null : _load, icon: const Icon(Icons.refresh))]),
        Text(tx('Manage preinstalled and user apps with Shizuku or Root.'), style: TextStyle(color: Theme.of(context).hintColor)),
        const SizedBox(height: 4),
        Text(tx('Risk labels are based on a limited package database. Unknown system packages are not assumed safe; check your exact firmware before removal.'), style: TextStyle(color: Theme.of(context).hintColor, fontSize: 11)),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: cs.primaryContainer.withOpacity(.45), borderRadius: BorderRadius.circular(16)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.info_outline, color: cs.primary), const SizedBox(width: 10), Expanded(child: Text(tx('Removal uses pm uninstall -k --user 0. System APKs are not erased from the system partition. Only preinstalled system apps can usually be restored with cmd package install-existing; user apps must be reinstalled from their original source.'), style: const TextStyle(fontSize: 11, height: 1.35)))])),
        const SizedBox(height: 12),
        SegmentedButton<bool>(segments: [ButtonSegment(value: false, label: Text(tx('Installed'))), ButtonSegment(value: true, label: Text(tx('Restore')))], selected: {showRestore}, onSelectionChanged: (v) => setState(() { showRestore = v.first; selected.clear(); })),
        const SizedBox(height: 10),
        TextField(onChanged: (v) => setState(() => query = v), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tx('Search apps or package names'), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
        if (!showRestore) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            ('All', tx('All')), ('Safe', tx('Safe')), ('Medium', tx('Medium')), ('Unknown', tx('Not checked')), ('Blocked', tx('Do not remove')), ('Bootloop', tx('Bootloop'))
          ].map((e) => Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(e.$2), selected: filter == e.$1, onSelected: (_) => setState(() => filter = e.$1)))).toList())),
        ],
        if (showRestore) Padding(padding: const EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerLeft, child: Text('${tx('Saved for restore')}: ${removed.length}', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)))),
      ])),
      Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('${tx('Could not load installed apps')}: $error', textAlign: TextAlign.center))) : showRestore ? _restoreList() : _appList()),
      if (!showRestore && selected.isNotEmpty) SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: working ? null : _removeSelected, icon: working ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.delete_outline), label: Text('${tx('Uninstall selected')} (${selected.length})'))))),
    ]));
  }

  Widget _appList() {
    final list = filtered;
    if (list.isEmpty) return Center(child: Text(tx('No apps found')));
    return ListView.builder(padding: const EdgeInsets.fromLTRB(12, 4, 12, 16), itemCount: list.length, itemBuilder: (context, index) {
      final app = list[index];
      final pkg = app['packageName'] as String;
      final risk = riskOf(app);
      final forbidden = risk == 'Blocked' || risk == 'Bootloop';
      final icon = app['icon'];
      final bytes = icon is Uint8List ? icon : null;
      final isSelected = selected.contains(pkg);
      final color = riskColor(risk, Theme.of(context).colorScheme);
      return Card(margin: const EdgeInsets.only(bottom: 7), child: CheckboxListTile(
        value: isSelected, onChanged: forbidden || working ? null : (v) => setState(() { v == true ? selected.add(pkg) : selected.remove(pkg); }),
        secondary: bytes == null ? const CircleAvatar(child: Icon(Icons.android)) : ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(bytes, width: 42, height: 42, fit: BoxFit.contain)),
        title: Text('${app['label']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(pkg, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)), const SizedBox(height: 4), Wrap(spacing: 5, children: [Chip(label: Text(riskLabel(risk), style: const TextStyle(fontSize: 9)), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, backgroundColor: color.withOpacity(.13), side: BorderSide(color: color.withOpacity(.4))), if (app['system'] == true) Chip(label: Text(tx('System app'), style: const TextStyle(fontSize: 9)), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero)])]),
        controlAffinity: ListTileControlAffinity.trailing, isThreeLine: true,
      ));
    });
  }

  Widget _restoreList() {
    final list = removed.where((p) => p.toLowerCase().contains(query.toLowerCase())).toList();
    if (list.isEmpty) return Center(child: Text(tx('No saved packages to restore')));
    return ListView.builder(padding: const EdgeInsets.all(12), itemCount: list.length, itemBuilder: (context, i) => Card(child: ListTile(leading: const Icon(Icons.restore), title: Text(list[i]), subtitle: Text(tx('Restore preinstalled package for user 0')), trailing: TextButton(onPressed: working ? null : () => _restore(list[i]), child: Text(tx('Restore'))))));
  }
}
