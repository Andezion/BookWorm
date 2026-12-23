import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

Future<Color?> pickColor(BuildContext context, {required String title, required Color initial}) =>
    showDialog<Color>(
      context: context,
      builder: (_) => _ColorPickerDialog(title: title, initial: initial),
    );

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.title, required this.initial});

  final String title;
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial.withValues(alpha: 1));
  late final _hex = TextEditingController(text: _hexOf(widget.initial));

  static const swatches = [
    Color(0xFFFFFFFF), Color(0xFFFBF7EF), Color(0xFFF1E4C8), Color(0xFFE8F0E3), Color(0xFFE3ECF5), Color(0xFFF5E6EA),
    
    Color(0xFF000000), Color(0xFF111111), Color(0xFF1E1E24), Color(0xFF1B2430), Color(0xFF22302A), Color(0xFF2E2220),
    
    Color(0xFF1A1A1A), Color(0xFF2B2622), Color(0xFF4A3B2A), Color(0xFF5B6770), Color(0xFFB9B4AA), Color(0xFFE5E5E7),
    
    Color(0xFF355C7D), Color(0xFF7B4397), Color(0xFF134E5E), Color(0xFFB24592), Color(0xFF8C5A2B), Color(0xFFC0392B),
    Color(0xFFE67E22), Color(0xFFF1C40F), Color(0xFF27AE60), Color(0xFF16A085), Color(0xFF2980B9), Color(0xFF8E44AD),
  ];

  Color get _color => _hsv.toColor();

  static String _hexOf(Color c) => (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  void _set(HSVColor hsv, {bool updateHex = true}) {
    setState(() => _hsv = hsv);
    if (updateHex) _hex.text = _hexOf(hsv.toColor());
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget track(String label, double value, double max, List<Color> colors, ValueChanged<double> onChanged) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.textTheme.labelMedium),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), gradient: LinearGradient(colors: colors)),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: Colors.transparent,
                inactiveTrackColor: Colors.transparent,
                thumbColor: _color,
                overlayColor: _color.withValues(alpha: 0.2),
              ),
              child: Slider(value: value, max: max, onChanged: onChanged),
            ),
          ],
        ),
      ],
    );

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 56,
                decoration: BoxDecoration(
                  color: _color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.colorScheme.outlineVariant),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in swatches)
                    InkWell(
                      onTap: () => _set(HSVColor.fromColor(c)),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _hexOf(c) == _hexOf(_color) ? t.colorScheme.primary : Colors.grey.withValues(alpha: 0.5),
                            width: _hexOf(c) == _hexOf(_color) ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              track(
                'Hue',
                _hsv.hue,
                360,
                [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()],
                (v) => _set(_hsv.withHue(v)),
              ),
              track(
                'Saturation',
                _hsv.saturation,
                1,
                [_hsv.withSaturation(0).toColor(), _hsv.withSaturation(1).toColor()],
                (v) => _set(_hsv.withSaturation(v)),
              ),
              track(
                'Brightness',
                _hsv.value,
                1,
                [Colors.black, _hsv.withValue(1).toColor()],
                (v) => _set(_hsv.withValue(v)),
              ),
              TextField(
                controller: _hex,
                decoration: const InputDecoration(prefixText: '#', labelText: 'HEX', isDense: true),
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]'))],
                onChanged: (v) {
                  if (v.length == 6) _set(HSVColor.fromColor(Color(0xFF000000 | int.parse(v, radix: 16))), updateHex: false);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _color), child: const Text('Choose')),
      ],
    );
  }
}
