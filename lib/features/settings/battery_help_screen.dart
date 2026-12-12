import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/logging/app_logger.dart';
import '../../core/theme/app_sizes.dart';
import '../../l10n/app_localizations.dart';
import '../tracking/permissions_service.dart';

/// Why phones stop ConvoyApp in the background and how to prevent it, per brand (OEM battery savers on Vivo, Xiaomi,
/// Oppo/Realme/OnePlus and Samsung are the most common reason sharing stops mid-ride).
class BatteryHelpScreen extends ConsumerStatefulWidget {
  const BatteryHelpScreen({super.key});

  @override
  ConsumerState<BatteryHelpScreen> createState() => _BatteryHelpScreenState();
}

class _BatteryHelpScreenState extends ConsumerState<BatteryHelpScreen> with WidgetsBindingObserver {
  PermState? _unrestricted;

  static const _moreInfo = {
    'vivo': 'https://dontkillmyapp.com/vivo',
    'xiaomi': 'https://dontkillmyapp.com/xiaomi',
    'oppo': 'https://dontkillmyapp.com/oppo',
    'samsung': 'https://dontkillmyapp.com/samsung',
    'other': 'https://dontkillmyapp.com/',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    final s = await ref.read(permissionsServiceProvider).check();
    if (mounted) {
      setState(() => _unrestricted = s.of(AppPermission.batteryUnrestricted));
    }
  }

  Future<void> _allow() async {
    await ref.read(permissionsServiceProvider).request(AppPermission.batteryUnrestricted);
    await _refresh();
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      AppLogger.w('battery', 'could not open browser', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final done = _unrestricted == PermState.granted;
    final brands = [
      ('vivo', l10n.batteryVivo, l10n.batteryVivoSteps),
      ('xiaomi', l10n.batteryXiaomi, l10n.batteryXiaomiSteps),
      ('oppo', l10n.batteryOppo, l10n.batteryOppoSteps),
      ('samsung', l10n.batterySamsung, l10n.batterySamsungSteps),
      ('other', l10n.batteryOther, l10n.batteryOtherSteps),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.batteryTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSizes.gapM),
        children: [
          Text(l10n.batteryIntro, style: theme.textTheme.bodyLarge),
          const SizedBox(height: AppSizes.gapM),
          Card(
            child: ListTile(
              minVerticalPadding: 12,
              title: Text(l10n.batteryStep1Title, style: theme.textTheme.titleMedium),
              subtitle: Text(l10n.batteryStep1Body),
              trailing: done
                  ? Icon(Icons.check_circle, color: Colors.green.shade600, size: 32, semanticLabel: l10n.batteryAllowed)
                  : FilledButton(key: const Key('batteryAllowButton'), onPressed: _allow, child: Text(l10n.batteryAllow)),
            ),
          ),
          const SizedBox(height: AppSizes.gapS),
          Text(l10n.batteryStep2Title, style: theme.textTheme.titleMedium),
          Text(l10n.batteryStep2Body, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSizes.gapS),
          for (final (id, name, steps) in brands)
            Card(
              child: ExpansionTile(
                key: Key('brand-$id'),
                leading: const Icon(Icons.phone_android),
                title: Text(name, style: theme.textTheme.titleMedium),
                childrenPadding: const EdgeInsets.fromLTRB(AppSizes.gapM, 0, AppSizes.gapM, AppSizes.gapM),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in steps.split('\n'))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSizes.gapS),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('•  ', style: TextStyle(fontSize: 18)),
                        Expanded(child: Text(line, style: theme.textTheme.bodyLarge)),
                      ]),
                    ),
                  TextButton.icon(
                    onPressed: () => _open(_moreInfo[id]!),
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l10n.batteryMoreInfo),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSizes.gapS),
          Card(
            child: ListTile(
              minVerticalPadding: 12,
              title: Text(l10n.batteryStep3Title, style: theme.textTheme.titleMedium),
              subtitle: Text(l10n.batteryStep3Body),
            ),
          ),
        ],
      ),
    );
  }
}
