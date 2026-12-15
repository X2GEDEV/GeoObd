import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';

class _Workshop {
  final String name;
  final String city;
  final String address;
  final String specialtyKa;
  final String specialtyEn;
  final double rating;
  final String phone;

  const _Workshop({
    required this.name,
    required this.city,
    required this.address,
    required this.specialtyKa,
    required this.specialtyEn,
    required this.rating,
    required this.phone,
  });
}

/// GeoOBD Auto Services & Workshops directory ("ხელოსნები").
class WorkshopsScreen extends StatefulWidget {
  const WorkshopsScreen({super.key});

  @override
  State<WorkshopsScreen> createState() => _WorkshopsScreenState();
}

class _WorkshopsScreenState extends State<WorkshopsScreen> {
  String _city = 'ყველა';

  static const _workshops = [
    _Workshop(
      name: 'Bavaria Diag & Turbo Lab',
      city: 'თბილისი',
      address: 'დიღმის მასივი, ბელიაშვილის ქ. 42',
      specialtyKa: 'BMW / VAG დიაგნოსტიკა • ტურბო • ელექტრონიკა',
      specialtyEn: 'BMW / VAG Diagnostics • Turbo • Electrical',
      rating: 4.9,
      phone: '+995 599 10 20 30',
    ),
    _Workshop(
      name: 'GeoExhaust & Catalyst Pro',
      city: 'თბილისი',
      address: 'საბურთალო, უნივერსიტეტის ქ. 18',
      specialtyKa: 'კატალიზატორი • ლამბდა სენსორები • P0420',
      specialtyEn: 'Catalytic Converter • O2 Sensors • P0420',
      rating: 4.8,
      phone: '+995 577 44 55 66',
    ),
    _Workshop(
      name: 'AutoTech ECU & Injection',
      city: 'თბილისი',
      address: 'ისანი, კახეთის გზატკეცილი 11',
      specialtyKa: 'ინჟექტორები • ანთების სისტემა • Misfire',
      specialtyEn: 'Injectors • Ignition • Misfire Repair',
      rating: 4.7,
      phone: '+995 595 88 12 34',
    ),
    _Workshop(
      name: 'Batumi OBD & Hybrid Center',
      city: 'ბათუმი',
      address: 'აღმაშენებლის ქ. 25',
      specialtyKa: 'ჰიბრიდები • დიაგნოსტიკა • ელექტრიკოსი',
      specialtyEn: 'Hybrids • Full OBD2 Scan • Auto Electrician',
      rating: 4.8,
      phone: '+995 591 22 33 44',
    ),
    _Workshop(
      name: 'WestMotors Diagnostics',
      city: 'ქუთაისი',
      address: 'ნიკეას ქ. 14',
      specialtyKa: 'ძრავის დიაგნოსტიკა • გადაცემათა კოლოფი',
      specialtyEn: 'Engine Diagnostics • Transmission',
      rating: 4.7,
      phone: '+995 598 71 82 93',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;
    final cities = ['ყველა', 'თბილისი', 'ბათუმი', 'ქუთაისი'];

    final filtered = _city == 'ყველა'
        ? _workshops
        : _workshops.where((w) => w.city == _city).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isKa ? 'ხელოსნები და სერვისები' : 'Workshops & Services'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
          physics: const BouncingScrollPhysics(),
          children: [
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: cities.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final c = cities[i];
                  final active = _city == c;
                  return ChoiceChip(
                    label: Text(
                      c,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                    selected: active,
                    selectedColor: accent,
                    backgroundColor: AppColors.bgCard,
                    onSelected: (_) => setState(() => _city = c),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            ...filtered.map(
              (w) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              w.name,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.statusWarn.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star_rounded, size: 14, color: AppColors.statusWarn),
                                const SizedBox(width: 3),
                                Text(
                                  '${w.rating}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.statusWarn,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isKa ? w.specialtyKa : w.specialtyEn,
                        style: TextStyle(fontSize: 12.5, color: accent, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 15, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${w.city} • ${w.address}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined, size: 15, color: AppColors.statusOk),
                          const SizedBox(width: 6),
                          Text(
                            w.phone,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.statusOk,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
