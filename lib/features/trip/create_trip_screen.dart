import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../core/theme/app_sizes.dart';
import '../../domain/entities/trip.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import 'trip_providers.dart';
import 'trip_share.dart';

/// Name + optional destination (map pin). After creation shows the join code with Copy / Share.
class CreateTripScreen extends ConsumerStatefulWidget {
  const CreateTripScreen({super.key});

  @override
  ConsumerState<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends ConsumerState<CreateTripScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  Destination _destination = const Destination();
  bool _busy = false;
  String? _error;
  Trip? _created;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDestination() async {
    final picked = await context.push<Destination>(AppRoutes.pickDestination, extra: _destination);
    if (picked != null && mounted) {
      setState(() => _destination = picked);
    }
  }

  Future<void> _create() async {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final trip = await ref.read(tripActionsProvider).create(_name.text, _destination);
      unawaited(HapticFeedback.mediumImpact());
      if (mounted) {
        setState(() => _created = trip);
      }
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
    final created = _created;
    return Scaffold(
      appBar: AppBar(title: Text(created == null ? l10n.createTitle : l10n.createdTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
            child: created == null ? _buildForm(context, l10n) : _createdView(context, l10n, created),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final d = _destination;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.gapL),
        children: [
          TextFormField(
            key: const Key('tripNameField'),
            controller: _name,
            enabled: !_busy,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
            style: theme.textTheme.titleLarge,
            decoration: InputDecoration(labelText: l10n.createName, hintText: l10n.createNameHint),
            validator: (v) => (v == null || v.trim().isEmpty) ? l10n.createNameRequired : null,
          ),
          const SizedBox(height: AppSizes.gapL),
          Text(l10n.createDestination, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSizes.gapS),
          if (d.isEmpty)
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickDestination,
              icon: const Icon(Icons.add_location_alt),
              label: Text(l10n.createPickOnMap),
            )
          else
            Card(
              child: ListTile(
                leading: const Icon(Icons.flag, size: 32),
                title: Text(d.name ?? l10n.detailsDestination, style: theme.textTheme.titleMedium),
                subtitle: d.hasPosition ? Text('${d.lat!.toStringAsFixed(4)}, ${d.lng!.toStringAsFixed(4)}') : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.createChangeDestination,
                      onPressed: _busy ? null : _pickDestination,
                      icon: const Icon(Icons.edit_location_alt),
                    ),
                    IconButton(
                      tooltip: l10n.createClearDestination,
                      onPressed: _busy ? null : () => setState(() => _destination = const Destination()),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSizes.gapM),
            Text(_error!, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: AppSizes.gapXl),
          FilledButton(
            key: const Key('createTripButton'),
            onPressed: _busy ? null : _create,
            child: _busy
                ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                : Text(l10n.createSubmit),
          ),
        ],
      ),
    );
  }

  Widget _createdView(BuildContext context, AppLocalizations l10n, Trip trip) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSizes.gapL),
      children: [
        Icon(Icons.check_circle, size: 72, color: theme.colorScheme.primary),
        const SizedBox(height: AppSizes.gapM),
        Text(trip.name, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSizes.gapS),
        Text(l10n.createdShareHint, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
        const SizedBox(height: AppSizes.gapL),
        JoinCodeCard(code: trip.code, tripName: trip.name),
        const SizedBox(height: AppSizes.gapXl),
        FilledButton.icon(
          onPressed: () => context.go(AppRoutes.tripDetailsOf(trip.id)),
          icon: const Icon(Icons.arrow_forward),
          label: Text(l10n.openTrip),
        ),
      ],
    );
  }
}
