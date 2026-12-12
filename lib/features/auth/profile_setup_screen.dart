import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../core/theme/app_sizes.dart';
import '../../domain/entities/user.dart';
import '../../l10n/app_localizations.dart';
import 'auth_controller.dart';

/// Avatar colours offered (all readable as a marker on both map styles).
const avatarPalette = <String>[
  '#E53935', '#F26B1D', '#FDD835', '#43A047', '#00897B', '#1E88E5', '#5E35B1', '#D81B60',
];

Color colorFromHex(String hex) => Color(int.parse('FF${hex.substring(1)}', radix: 16));

/// Name, vehicle type, vehicle label and map colour. Used after first login (and reused by Settings later).
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, this.onSaved, this.title});

  /// When null the router decides where to go next (first-time setup).
  final VoidCallback? onSaved;

  /// Defaults to the first-time setup title.
  final String? title;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _label;
  late VehicleType _vehicle;
  late String _color;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _name = TextEditingController(text: user?.name ?? '');
    _label = TextEditingController(text: user?.vehicleLabel ?? '');
    _vehicle = user?.vehicleType ?? VehicleType.bike;
    _color = avatarPalette.contains(user?.avatarColor) ? user!.avatarColor! : avatarPalette[1];
  }

  @override
  void dispose() {
    _name.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).saveProfile(ProfileUpdate(
            name: _name.text,
            vehicleType: _vehicle,
            vehicleLabel: _label.text,
            avatarColor: _color,
          ));
      widget.onSaved?.call();
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error = ErrorText.of(l10n, e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l10n.profileTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(AppSizes.gapL),
                children: [
                  Text(l10n.profileSubtitle, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: AppSizes.gapL),
                  TextFormField(
                    key: const Key('nameField'),
                    controller: _name,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.givenName],
                    inputFormatters: [LengthLimitingTextInputFormatter(50)],
                    style: theme.textTheme.titleLarge,
                    decoration: InputDecoration(labelText: l10n.profileName),
                    validator: (v) => (v == null || v.trim().isEmpty) ? l10n.profileNameRequired : null,
                  ),
                  const SizedBox(height: AppSizes.gapL),
                  Text(l10n.profileVehicleType, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSizes.gapS),
                  SegmentedButton<VehicleType>(
                    segments: [
                      ButtonSegment(
                        value: VehicleType.bike,
                        icon: const Icon(Icons.two_wheeler),
                        label: Text(l10n.profileBike),
                      ),
                      ButtonSegment(
                        value: VehicleType.car,
                        icon: const Icon(Icons.directions_car),
                        label: Text(l10n.profileCar),
                      ),
                    ],
                    selected: {_vehicle},
                    onSelectionChanged: _busy ? null : (s) => setState(() => _vehicle = s.first),
                    style: SegmentedButton.styleFrom(minimumSize: const Size.fromHeight(AppSizes.touchMin)),
                  ),
                  const SizedBox(height: AppSizes.gapL),
                  TextFormField(
                    controller: _label,
                    enabled: !_busy,
                    inputFormatters: [LengthLimitingTextInputFormatter(40)],
                    decoration: InputDecoration(
                      labelText: l10n.profileVehicleLabel,
                      hintText: l10n.profileVehicleLabelHint,
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapL),
                  Text(l10n.profileColor, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSizes.gapS),
                  Wrap(
                    spacing: AppSizes.gapS,
                    runSpacing: AppSizes.gapS,
                    children: [
                      for (final (i, hex) in avatarPalette.indexed)
                        Semantics(
                          button: true,
                          selected: hex == _color,
                          label: l10n.profileColorOption(i + 1),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _busy ? null : () => setState(() => _color = hex),
                            child: Container(
                              width: AppSizes.touchMin,
                              height: AppSizes.touchMin,
                              decoration: BoxDecoration(
                                color: colorFromHex(hex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: hex == _color ? theme.colorScheme.onSurface : Colors.transparent,
                                  width: 4,
                                ),
                              ),
                              child: hex == _color ? const Icon(Icons.check, color: Colors.white) : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSizes.gapM),
                    Text(_error!, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: AppSizes.gapXl),
                  FilledButton(
                    key: const Key('saveProfileButton'),
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                        : Text(l10n.commonSave),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
