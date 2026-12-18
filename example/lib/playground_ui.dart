import 'package:flutter/material.dart';

class LabPage extends StatelessWidget {
  const LabPage({
    required this.title,
    required this.description,
    required this.package,
    required this.child,
    super.key,
  });
  final String title;
  final String description;
  final String package;
  final Widget child;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            StatusPill(label: package),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        child,
      ],
    ),
  );
}

class Workbench extends StatelessWidget {
  const Workbench({required this.controls, required this.preview, super.key});
  final Widget controls;
  final Widget preview;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 700;
      // Keep each panel's element subtree stable when crossing the breakpoint.
      return Wrap(
        spacing: 20,
        runSpacing: 16,
        children: [
          SizedBox(
            width: wide ? 264 : constraints.maxWidth,
            child: wide
                ? controls
                : ExpansionTile(
                    key: const Key('compact-parameters'),
                    title: const Text('参数配置'),
                    subtitle: const Text('展开调整，对比效果'),
                    leading: const Icon(Icons.tune),
                    tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                    childrenPadding: const EdgeInsets.only(top: 8),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    children: [controls],
                  ),
          ),
          SizedBox(
            width: wide ? constraints.maxWidth - 284 : constraints.maxWidth,
            child: preview,
          ),
        ],
      );
    },
  );
}

class LabPanel extends StatelessWidget {
  const LabPanel({
    required this.title,
    required this.child,
    this.caption,
    this.icon = Icons.tune,
    super.key,
  });
  final String title;
  final String? caption;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
          if (caption != null) ...[
            const SizedBox(height: 6),
            Text(
              caption!,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class ControlSwitch extends StatelessWidget {
  const ControlSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    this.detail,
    this.controlKey,
    super.key,
  });
  final String label;
  final String? detail;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Key? controlKey;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
              if (detail != null) ...[
                const SizedBox(height: 3),
                Text(
                  detail!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          label: label,
          child: Switch(key: controlKey, value: value, onChanged: onChanged),
        ),
      ],
    ),
  );
}

class LabSelect<T> extends StatelessWidget {
  const LabSelect({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    super.key,
  });
  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T>? onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: DropdownButtonFormField<T>(
      key: ValueKey(value),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final entry in items.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: onChanged == null
          ? null
          : (next) {
              if (next != null) onChanged!(next);
            },
    ),
  );
}

class StatusPill extends StatelessWidget {
  const StatusPill({required this.label, this.active = false, super.key});
  final String label;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class LabHint extends StatelessWidget {
  const LabHint(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer
          .withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      message,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.6),
    ),
  );
}

class MetricTile extends StatelessWidget {
  const MetricTile({required this.label, required this.value, super.key});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 100),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
