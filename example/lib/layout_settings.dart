import 'package:flutter/widgets.dart';
import 'package:screen_size_adapter/screen_size_adapter.dart';

enum DesignPreset {
  phone('手机 · 390 × 844', Size(390, 844)),
  tablet('平板 · 768 × 1024', Size(768, 1024)),
  desktop('桌面 · 1440 × 900', Size(1440, 900));

  const DesignPreset(this.label, this.size);
  final String label;
  final Size size;
}

@immutable
class LayoutSettings {
  const LayoutSettings({
    this.enabled = false,
    this.desktop = true,
    this.bounded = true,
    this.adaptMenu = true,
    this.preset = DesignPreset.phone,
    this.axis = ScaleAxis.width,
  });
  final bool enabled;
  final bool desktop;
  final bool bounded;
  final bool adaptMenu;
  final DesignPreset preset;
  final ScaleAxis axis;
  ScreenSizeAdapterConfig get config => ScreenSizeAdapterConfig(
    designSize: preset.size,
    scaleAxis: axis,
    enableDesktopScaling: desktop,
    // Keep the lab usable even with a desktop reference on a small view.
    minScale: bounded ? 0.8 : 0.5,
    maxScale: bounded ? 1.4 : 2,
  );
  LayoutSettings copyWith({
    bool? enabled,
    bool? desktop,
    bool? bounded,
    bool? adaptMenu,
    DesignPreset? preset,
    ScaleAxis? axis,
  }) => LayoutSettings(
    enabled: enabled ?? this.enabled,
    desktop: desktop ?? this.desktop,
    bounded: bounded ?? this.bounded,
    adaptMenu: adaptMenu ?? this.adaptMenu,
    preset: preset ?? this.preset,
    axis: axis ?? this.axis,
  );
}
