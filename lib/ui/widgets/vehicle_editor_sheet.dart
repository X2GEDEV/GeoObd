import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../obd/services/vin_decoder_service.dart';
import '../../state/obd_provider.dart';

/// Modal bottom sheet allowing the user to:
/// 1) Auto-fill Vehicle Name, Engine, Fuel & Body silhouette from any 17-char VIN
/// 2) Pick their own real car photo from phone Gallery / Camera
/// 3) Choose a built-in studio body silhouette (Sedan / SUV / Hatchback / Coupe)
/// 4) Edit Vehicle Name & Subtitle manually.
Future<void> showVehicleEditorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.bgSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: AppColors.borderSubtle),
    ),
    builder: (_) => const _VehicleEditorContent(),
  );
}

class _VehicleEditorContent extends StatefulWidget {
  const _VehicleEditorContent();

  @override
  State<_VehicleEditorContent> createState() => _VehicleEditorContentState();
}

class _VehicleEditorContentState extends State<_VehicleEditorContent> {
  late final TextEditingController _vinCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subCtrl;
  late VehicleBodyType _bodyType;
  String? _vinStatus;

  @override
  void initState() {
    super.initState();
    final obd = context.read<ObdProvider>();
    _vinCtrl = TextEditingController(text: obd.vehicleInfo.vin ?? '');
    _titleCtrl = TextEditingController(text: obd.vehicleTitle);
    _subCtrl = TextEditingController(text: obd.vehicleSubtitle);
    _bodyType = obd.vehicleBodyType;
  }

  @override
  void dispose() {
    _vinCtrl.dispose();
    _titleCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ObdProvider obd, ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 600,
        imageQuality: 82,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await obd.setCustomCarPhoto(bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo error: $e')),
        );
      }
    }
  }

  Future<void> _decodeVin(ObdProvider obd) async {
    final vin = _vinCtrl.text.trim().toUpperCase();
    if (vin.length != 17) {
      setState(() {
        _vinStatus = obd.isKa
            ? 'შეიყვანეთ სწორი 17-ნიშნა VIN კოდი'
            : 'Please enter a valid 17-character VIN';
      });
      return;
    }
    setState(() => _vinStatus = null);
    final decoded = await obd.decodeAndApplyVin(vin);
    if (!mounted) return;
    if (decoded != null) {
      setState(() {
        _titleCtrl.text = decoded.title;
        _subCtrl.text = decoded.subtitle(obd.isKa);
        _bodyType = decoded.bodyType;
        _vinStatus = decoded.fromOnlineApi
            ? (obd.isKa ? 'ნაპოვნია NHTSA ბაზაში!' : 'Decoded from NHTSA database!')
            : (obd.isKa ? 'ამოცნობილია ოფლაინ VIN-ით' : 'Decoded via offline WMI');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderBright,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isKa ? 'ავტომობილის პროფილი და ფოტო' : 'Vehicle Profile & Photo',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),

            // Photo Preview & Upload Buttons
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 120,
                    height: 68,
                    child: obd.customCarPhotoBytes != null
                        ? Image.memory(obd.customCarPhotoBytes!, fit: BoxFit.cover)
                        : Image.asset(_bodyType.assetPath, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickPhoto(obd, ImageSource.gallery),
                        icon: Icon(Icons.photo_library_outlined, size: 17, color: accent),
                        label: Text(
                          isKa ? 'საკუთარი ფოტო' : 'Pick Photo',
                          style: TextStyle(color: accent, fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: accent.withValues(alpha: 0.55)),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      if (obd.customCarPhotoBytes != null)
                        TextButton(
                          onPressed: () => obd.setCustomCarPhoto(null),
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          child: Text(
                            isKa ? 'სტუდიურ ფოტოზე დაბრუნება' : 'Reset to studio image',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // VIN Auto-Decode Bar
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _vinCtrl,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 17,
                    style: const TextStyle(fontSize: 13.5, fontFamily: 'monospace'),
                    decoration: InputDecoration(
                      labelText: isKa ? 'VIN კოდი (17 სიმბოლო)' : 'VIN Code (17 chars)',
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.bgCard,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: obd.isDecodingVin ? null : () => _decodeVin(obd),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: obd.isDecodingVin
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isKa ? 'VIN-ით' : 'Decode',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            if (_vinStatus != null) ...[
              const SizedBox(height: 6),
              Text(
                _vinStatus!,
                style: TextStyle(fontSize: 11.5, color: accent, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 14),

            // Body Silhouette Selector
            Text(
              isKa ? 'ძარის ტიპი (ფოტო)' : 'Body Silhouette',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: VehicleBodyType.values.map((bt) {
                final selected = _bodyType == bt;
                return ChoiceChip(
                  label: Text(
                    bt.label(isKa),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                  selected: selected,
                  selectedColor: accent,
                  backgroundColor: AppColors.bgCard,
                  onSelected: (_) => setState(() => _bodyType = bt),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Manual Model Name & Subtitle Fields
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: isKa ? 'მანქანის დასახელება' : 'Vehicle Name',
                isDense: true,
                filled: true,
                fillColor: AppColors.bgCard,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subCtrl,
              decoration: InputDecoration(
                labelText: isKa ? 'წელი • ძრავა • საწვავი' : 'Year • Engine • Fuel',
                isDense: true,
                filled: true,
                fillColor: AppColors.bgCard,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: () async {
                  await obd.updateVehicleProfile(
                    title: _titleCtrl.text,
                    subtitle: _subCtrl.text,
                    bodyType: _bodyType,
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  isKa ? 'შენახვა' : 'Save Profile',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
