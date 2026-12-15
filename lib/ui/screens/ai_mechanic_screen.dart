import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../obd/models/dtc_code.dart';
import '../../obd/protocol/dtc_database.dart';
import '../../state/obd_provider.dart';

class _ChatMessage {
  final bool isUser;
  final String text;
  final List<String> causes;
  final String? recommendation;

  const _ChatMessage({
    required this.isUser,
    required this.text,
    this.causes = const [],
    this.recommendation,
  });
}

/// GeoOBD AI Mechanic screen matching Screen 4 of the mockup:
/// Vivid purple user bubbles, dark AI cards with bulleted causes & highlighted purple recommendation box.
class AiMechanicScreen extends StatefulWidget {
  final String? initialQuestion;

  const AiMechanicScreen({super.key, this.initialQuestion});

  @override
  State<AiMechanicScreen> createState() => _AiMechanicScreenState();
}

class _AiMechanicScreenState extends State<AiMechanicScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_seeded) {
      _seeded = true;
      final obd = context.read<ObdProvider>();
      if (widget.initialQuestion != null) {
        _submitMessage(widget.initialQuestion!, obd);
      } else {
        final isKa = obd.isKa;
        final seedQ = isKa
            ? 'მანქანას უქვეითდება ძალა და ხშირად ინთება Check Engine. კოდი არის P0420. რას ნიშნავს?'
            : 'My car feels low on power and the Check Engine light shows P0420. What does it mean?';
        _messages.add(_ChatMessage(isUser: true, text: seedQ));
        _messages.add(_buildAiResponse(seedQ, obd));
      }
    }
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _submitMessage(String rawText, ObdProvider obd) {
    final text = rawText.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();

    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: text));
      _messages.add(_buildAiResponse(text, obd));
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Context-aware local Georgian/English diagnostic reasoning using active OBD2 DTCs & live sensors.
  _ChatMessage _buildAiResponse(String query, ObdProvider obd) {
    final isKa = obd.isKa;
    final lower = query.toLowerCase();

    // 1. Check if the user mentioned a specific OBD2 DTC code (e.g. P0420, P0300, U0100)
    final dtcMatch = RegExp(r'\b([PCBU][0-9A-Fa-f]{4})\b', caseSensitive: false).firstMatch(query);
    if (dtcMatch != null) {
      final code = dtcMatch.group(1)!.toUpperCase();
      final info = DtcDatabase.lookup(code, DtcType.stored);
      return _ChatMessage(
        isUser: false,
        text: isKa
            ? '$code ნიშნავს: ${info.titleKa}. ${info.descriptionKa}'
            : '$code means: ${info.titleEn}. ${info.descriptionEn}',
        causes: info.causes(isKa),
        recommendation: _recommendationForCode(code, isKa),
      );
    }

    // 2. Check live ECU scan status if user asks about their car / active faults
    if (lower.contains('ჩემი') ||
        lower.contains('მანქან') ||
        lower.contains('შეცდომ') ||
        lower.contains('scan') ||
        lower.contains('status')) {
      final coolant = obd.sensors['0105']?.value;
      final volt = obd.sensors['0142']?.value ?? obd.vehicleInfo.adapterVoltage;
      if (obd.dtcs.isNotEmpty) {
        final first = obd.dtcs.first;
        final codesStr = obd.dtcs.map((e) => e.code).join(', ');
        return _ChatMessage(
          isUser: false,
          text: isKa
              ? 'თქვენი ${obd.vehicleTitle}-ის ECU-ში ამჟამად დაფიქსირებულია ${obd.dtcs.length} შეცდომა: $codesStr. ყველაზე პრიორიტეტულია ${first.code} — ${first.titleKa}.'
              : 'Your ${obd.vehicleTitle} currently has ${obd.dtcs.length} fault(s): $codesStr. Top priority is ${first.code} — ${first.titleEn}.',
          causes: first.causes(isKa),
          recommendation: _recommendationForCode(first.code, isKa),
        );
      } else {
        return _ChatMessage(
          isUser: false,
          text: isKa
              ? 'ამ ეტაპზე ECU-ში აქტიური DTC შეცდომა არ ჩანს${coolant != null ? ' (წყლის ტემპ: ${coolant.round()}°C' : ''}${volt != null ? ', ძაბვა: ${volt.toStringAsFixed(1)}V)' : (coolant != null ? ')' : '')}.'
              : 'No active DTC faults are currently stored in your ECU.',
          causes: isKa
              ? ['თუ Check Engine მაინც ანთია, დააჭირეთ დიაგნოსტიკის ეკრანზე განახლებას', 'შეამოწმეთ Live მონაცემებში STFT და LTFT კორექციები']
              : ['Run a fresh ECU scan in Diagnostics', 'Monitor STFT/LTFT fuel trims in Live Data'],
          recommendation: isKa
              ? 'რეკომენდებულია დააკვირდეთ გაგრილების ტემპერატურას (85–98°C) და ბატარეის დამუხტვას (13.8–14.4V).'
              : 'Keep an eye on coolant temp (85–98°C) and charging voltage (13.8–14.4V).',
        );
      }
    }

    // 3. Overheating / Coolant
    if (lower.contains('ცხელ') || lower.contains('წყალ') || lower.contains('temp') || lower.contains('coolant')) {
      return _ChatMessage(
        isUser: false,
        text: isKa
            ? 'ნორმალური სამუშაო ტემპერატურაა 85–98°C. თუ ტემპერატურა 105°C-ს სცდება, ძრავას გადახურების რისკი აქვს.'
            : 'Normal coolant temp is 85–98°C. Exceeding 105°C indicates an active cooling issue.',
        causes: isKa
            ? ['ანტიფრიზის ნაკლებობა ან ჰაერის საცობი', 'გაჭედილი თერმოსტატი', 'რადიატორის ვენტილატორის ან პომპის ხარვეზი']
            : ['Low coolant or air pocket', 'Stuck thermostat', 'Cooling fan or water pump issue'],
        recommendation: isKa
            ? 'გააჩერეთ ავტომობილი, არ გახსნათ ცხელი რადიატორის თავსახური და შეამოწმეთ ანტიფრიზის დონე და ვენტილატორის ჩართვა.'
            : 'Pull over safely, let the engine cool completely, and inspect coolant level and fan operation.',
      );
    }

    // 4. Battery / Voltage
    if (lower.contains('ბატარ') || lower.contains('აკუმ') || lower.contains('ძაბვ') || lower.contains('battery') || lower.contains('volt')) {
      return _ChatMessage(
        isUser: false,
        text: isKa
            ? 'ჩამქრალ ძრავზე აკუმულატორი უნდა იყოს 12.4–12.7V, ხოლო დაქოქილზე გენერატორი (დინამო) უნდა აძლევდეს 13.8–14.4V-ს.'
            : 'Engine-off battery voltage should be 12.4–12.7V; engine running alternator output should be 13.8–14.4V.',
        causes: isKa
            ? ['დასუსტებული აკუმულატორი (<12.1V)', 'გენერატორის (დინამოს) რელე-რეგულატორის ცვეთა', 'დაჟანგული კლემები ან მასის კონტაქტი']
            : ['Aging battery (<12.1V)', 'Failing alternator/regulator', 'Corroded battery terminals'],
        recommendation: isKa
            ? 'შეამოწმეთ ბატარეის ძაბვა Live მონაცემებში დაქოქვის მომენტში და დატვირთვაზე (ფარები + კონდიციონერი).'
            : 'Check voltage in Live Data while idling with headlights and A/C switched on.',
      );
    }

    // 5. Generic helpful automotive guidance
    return _ChatMessage(
      isUser: false,
      text: isKa
          ? 'მომწერეთ კონკრეტული შეცდომის კოდი (მაგ: P0420, P0300, P0171, P0299) ან სიმპტომი (მაგ: ძრავა ცხელდება, ბატარეის ძაბვა, პერებოი) და დეტალურად აგიხსნით მიზეზებსა და მოგვარების გზას.'
          : 'Enter a specific DTC code (e.g. P0420, P0300, P0171, P0299) or symptom (overheating, battery voltage, misfire) for a tailored diagnostic breakdown.',
      causes: isKa
          ? ['P0420 — კატალიზატორი / ლამბდა სენსორი', 'P0300 — ცილინდრების ანთების გამოტოვება (პერებოი)', 'P0171 — ღარიბი საწვავის ნარევი / ჰაერის შეწოვა']
          : ['P0420 — Catalyst / O2 Sensor', 'P0300 — Random Cylinder Misfire', 'P0171 — System Too Lean / Vacuum Leak'],
      recommendation: isKa
          ? 'შეგიძლიათ დააჭიროთ დიაგნოსტიკის ეკრანზე ნებისმიერ კოდს და პირდაპირ გადმომიგზავნოთ გასაანალიზებლად.'
          : 'You can tap any fault code in Diagnostics to send it directly here for analysis.',
    );
  }

  String _recommendationForCode(String code, bool isKa) {
    switch (code) {
      case 'P0420':
        return isKa
            ? 'შეამოწმეთ ლამბდა (O2) სენსორი, გამონაბოლქვის სისტემა (გაჟონვა) და კატალიზატორის მდგომარეობა.'
            : 'Inspect rear O2 sensor waveforms, check for exhaust leaks before the cat, and test catalyst health.';
      case 'P0300':
      case 'P0301':
      case 'P0302':
      case 'P0303':
      case 'P0304':
        return isKa
            ? 'პირველ რიგში შეამოწმეთ სანთლები (სვეჩები) და ბაბინები. ძლიერი პერებოის დროს მოერიდეთ მაღალ ბრუნებს კატალიზატორის დასაცავად.'
            : 'Inspect spark plugs and ignition coils first. Avoid heavy throttle while misfiring to protect the catalytic converter.';
      case 'P0171':
      case 'P0174':
        return isKa
            ? 'შეამოწმეთ შემშვები მილები ჰაერის შეწოვაზე (ბოლის ტესტით), გაწმინდეთ MAF სენსორი და ნახეთ STFT/LTFT მნიშვნელობები.'
            : 'Perform a smoke test for vacuum leaks, clean the MAF sensor, and watch STFT/LTFT trims at idle vs 2500 RPM.';
      case 'P0299':
        return isKa
            ? 'შეამოწმეთ ინტერქულერის მილები, diverter კლაპანი და ტურბოს ვესტგეიტის აქტუატორი (N75).'
            : 'Pressure-test boost pipes/intercooler, inspect the diverter valve, and check the wastegate actuator.';
      default:
        return isKa
            ? 'გადაამოწმეთ დაკავშირებული სენსორის კონექტორი, გაყვანილობა და Live მონაცემების ჩვენებები სერვისში მისვლამდე.'
            : 'Inspect the related sensor connector, harness integrity, and live PID values before replacing parts.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;

    final quickPrompts = isKa
        ? ['P0420', 'P0300', 'P0171', 'ჩემი მანქანის სტატუსი', 'ბატარეის ძაბვა']
        : ['P0420', 'P0300', 'P0171', 'My car status', 'Battery voltage'];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Text(isKa ? 'AI მექანიკოსი' : 'AI Mechanic'),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Quick Diagnostic Prompt Chips
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: quickPrompts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ActionChip(
                  label: Text(
                    quickPrompts[i],
                    style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                  ),
                  backgroundColor: AppColors.bgCard,
                  side: const BorderSide(color: AppColors.borderSubtle),
                  onPressed: () => _submitMessage(quickPrompts[i], obd),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Chat Feed
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                physics: const BouncingScrollPhysics(),
                itemCount: _messages.length,
                itemBuilder: (_, idx) {
                  final msg = _messages[idx];
                  if (msg.isUser) {
                    return Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14, left: 42),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(18),
                            topRight: Radius.circular(18),
                            bottomLeft: Radius.circular(18),
                            bottomRight: Radius.circular(6),
                          ),
                        ),
                        child: Text(
                          msg.text,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.auto_awesome_rounded, color: accent, size: 17),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                msg.text,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (msg.causes.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            isKa ? 'შესაძლო მიზეზები:' : 'Possible causes:',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...msg.causes.map(
                            (c) => Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '•  ',
                                    style: TextStyle(color: accent, fontWeight: FontWeight.w800),
                                  ),
                                  Expanded(
                                    child: Text(
                                      c,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        if (msg.recommendation != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: accent.withValues(alpha: 0.35)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.build_rounded, size: 15, color: accent),
                                    const SizedBox(width: 6),
                                    Text(
                                      isKa ? 'რეკომენდაცია:' : 'Recommendation:',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  msg.recommendation!,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textPrimary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),

            // Bottom Input Bar ("დასვი კითხვა..." + Purple Send Button)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: isKa ? 'დასვი კითხვა...' : 'Ask a question...',
                        hintStyle: const TextStyle(color: AppColors.textMuted),
                        filled: true,
                        fillColor: AppColors.bgCard,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.borderSubtle),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.borderSubtle),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: accent),
                        ),
                      ),
                      onSubmitted: (v) => _submitMessage(v, obd),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    width: 48,
                    child: FilledButton(
                      onPressed: () => _submitMessage(_inputCtrl.text, obd),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
