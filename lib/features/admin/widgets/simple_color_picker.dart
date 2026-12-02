import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';

class SimpleColorPicker extends StatefulWidget {
  final String initialHex;
  final List<String> presets;
  final ValueChanged<String> onColorChanged;

  const SimpleColorPicker({
    super.key,
    required this.initialHex,
    required this.presets,
    required this.onColorChanged,
  });

  @override
  State<SimpleColorPicker> createState() => _SimpleColorPickerState();
}

class _SimpleColorPickerState extends State<SimpleColorPicker> {
  late HSVColor _hsv;
  late String _currentHex;
  bool _showCustomPicker = false;

  @override
  void initState() {
    super.initState();
    _currentHex = widget.initialHex.toLowerCase();
    _hsv = HSVColor.fromColor(_parseHex(_currentHex));
  }

  Color _parseHex(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      }
    } catch (_) {}
    return AppColors.cyan;
  }

  String _toHex(Color c) {
    final rgb = (c.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, '0');
    return '#$rgb';
  }

  void _selectPreset(String hex) {
    final normalized = hex.toLowerCase();
    setState(() {
      _currentHex = normalized;
      _hsv = HSVColor.fromColor(_parseHex(normalized));
      _showCustomPicker = false;
    });
    widget.onColorChanged(normalized);
  }

  void _updateHsv(HSVColor next) {
    final hex = _toHex(next.toColor());
    setState(() {
      _hsv = next;
      _currentHex = hex;
    });
    widget.onColorChanged(hex);
  }

  @override
  Widget build(BuildContext context) {
    final isPresetSelected = widget.presets.any((p) => p.toLowerCase() == _currentHex);
    final selectedColor = _hsv.toColor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'COLOR ACCENT',
              style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.2),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: selectedColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: selectedColor.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: selectedColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _currentHex.toUpperCase(),
                    style: AppColors.geistBold(10).copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Preset Swatches + Custom Color Picker Toggle
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ...widget.presets.map((hex) {
              final color = _parseHex(hex);
              final isSelected = _currentHex == hex.toLowerCase() && !_showCustomPicker;
              return GestureDetector(
                onTap: () => _selectPreset(hex),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? Colors.white : Colors.transparent,
                      width: 2.5,
                    ),
                    boxShadow: isSelected
                        ? [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 10)]
                        : null,
                  ),
                  child: isSelected
                      ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF040A12))
                      : null,
                ),
              );
            }),

            // Custom Color Picker Trigger
            GestureDetector(
              onTap: () => setState(() => _showCustomPicker = !_showCustomPicker),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: (_showCustomPicker || !isPresetSelected)
                      ? selectedColor.withValues(alpha: 0.18)
                      : const Color(0xFF040A12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: (_showCustomPicker || !isPresetSelected)
                        ? selectedColor
                        : Colors.white.withValues(alpha: 0.2),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.colorize_rounded,
                      size: 14,
                      color: (_showCustomPicker || !isPresetSelected) ? selectedColor : Colors.white70,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Custom',
                      style: AppColors.geistBold(11).copyWith(
                        color: (_showCustomPicker || !isPresetSelected) ? Colors.white : Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Expanded Interactive 2D Saturation/Value + Hue Picker
        if (_showCustomPicker) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF040A12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Column(
              children: [
                // 2D Saturation & Brightness Pad
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    const height = 115.0;
                    final hueColor = HSVColor.fromAHSV(1.0, _hsv.hue, 1.0, 1.0).toColor();

                    void handlePadTouch(Offset local) {
                      final sat = (local.dx / width).clamp(0.0, 1.0);
                      final val = 1.0 - (local.dy / height).clamp(0.0, 1.0);
                      _updateHsv(_hsv.withSaturation(sat).withValue(val));
                    }

                    return GestureDetector(
                      onPanDown: (d) => handlePadTouch(d.localPosition),
                      onPanUpdate: (d) => handlePadTouch(d.localPosition),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: width,
                          height: height,
                          child: Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [Colors.white, hueColor]),
                                ),
                              ),
                              Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Colors.black],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: (_hsv.saturation * width - 9).clamp(0.0, width - 18),
                                top: ((1.0 - _hsv.value) * height - 9).clamp(0.0, height - 18),
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: selectedColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2.2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.5),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Hue Spectrum Slider
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    const height = 18.0;

                    void handleHueTouch(Offset local) {
                      final hue = ((local.dx / width).clamp(0.0, 1.0)) * 360.0;
                      _updateHsv(_hsv.withHue(hue >= 360.0 ? 359.9 : hue));
                    }

                    return GestureDetector(
                      onPanDown: (d) => handleHueTouch(d.localPosition),
                      onPanUpdate: (d) => handleHueTouch(d.localPosition),
                      child: SizedBox(
                        width: width,
                        height: height + 6,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(
                              height: height,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(9),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF0000),
                                    Color(0xFFFFFF00),
                                    Color(0xFF00FF00),
                                    Color(0xFF00FFFF),
                                    Color(0xFF0000FF),
                                    Color(0xFFFF00FF),
                                    Color(0xFFFF0000),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: ((_hsv.hue / 360.0) * width - 10).clamp(0.0, width - 20),
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: HSVColor.fromAHSV(1.0, _hsv.hue, 1.0, 1.0).toColor(),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2.2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

