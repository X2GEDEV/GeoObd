import '../models/dtc_code.dart';

class _DtcEntry {
  final DtcSeverity severity;
  final String systemEn;
  final String systemKa;
  final String titleEn;
  final String titleKa;
  final String descriptionEn;
  final String descriptionKa;
  final List<String> causesEn;
  final List<String> causesKa;

  const _DtcEntry({
    required this.severity,
    required this.systemEn,
    required this.systemKa,
    required this.titleEn,
    required this.titleKa,
    required this.descriptionEn,
    required this.descriptionKa,
    required this.causesEn,
    required this.causesKa,
  });
}

/// Bilingual (Georgian & English) OBD-II Diagnostic Trouble Code database
/// with intelligent category fallback for any SAE J2012 code.
class DtcDatabase {
  static DtcCode lookup(String code, DtcType type) {
    final normalized = code.toUpperCase().trim();
    final entry = _entries[normalized];
    if (entry != null) {
      return DtcCode(
        code: normalized,
        type: type,
        severity: entry.severity,
        systemEn: entry.systemEn,
        systemKa: entry.systemKa,
        titleEn: entry.titleEn,
        titleKa: entry.titleKa,
        descriptionEn: entry.descriptionEn,
        descriptionKa: entry.descriptionKa,
        causesEn: entry.causesEn,
        causesKa: entry.causesKa,
      );
    }

    return _fallbackFor(normalized, type);
  }

  static DtcCode _fallbackFor(String code, DtcType type) {
    final prefix = code.isNotEmpty ? code[0] : 'P';
    final isManufacturer = code.length > 1 && code[1] == '1';

    final (sysEn, sysKa) = switch (prefix) {
      'P' => ('Powertrain / Engine & Transmission', 'ძრავა და გადაცემათა კოლოფი'),
      'C' => ('Chassis / ABS & Stability', 'სავალი ნაწილი / ABS'),
      'B' => ('Body / Airbag & Comfort', 'ძარის ელექტრონიკა / კომფორტი'),
      'U' => ('Network / CAN Bus Communication', 'ქსელური კავშირი / CAN Bus'),
      _ => ('Vehicle Control System', 'ავტომობილის მართვის სისტემა'),
    };

    return DtcCode(
      code: code,
      type: type,
      severity: DtcSeverity.warning,
      systemEn: sysEn,
      systemKa: sysKa,
      titleEn: isManufacturer
          ? 'Manufacturer-Specific Code ($code)'
          : 'Generic OBD-II Fault ($code)',
      titleKa: isManufacturer
          ? 'მწარმოებლის სპეციფიკური კოდი ($code)'
          : 'სტანდარტული OBD-II შეცდომა ($code)',
      descriptionEn:
          'The ECU reported diagnostic trouble code $code in the $sysEn subsystem.',
      descriptionKa:
          'ავტომობილის კომპიუტერმა (ECU) დააფიქსირა შეცდომა $code ($sysKa).',
      causesEn: const [
        'Faulty sensor or out-of-range signal',
        'Damaged wiring harness or corroded connector',
        'Control module calibration or mechanical wear',
      ],
      causesKa: const [
        'დაზიანებული სენსორი ან ნორმიდან გადახრილი სიგნალი',
        'გაყვანილობის ან კონექტორის კონტაქტის პრობლემა',
        'მექანიკური ცვეთა ან მართვის ბლოკის ხარვეზი',
      ],
    );
  }

  static const Map<String, _DtcEntry> _entries = {
    'P0100': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Air Metering (MAF)',
      systemKa: 'ჰაერის მიწოდება (MAF)',
      titleEn: 'Mass Air Flow (MAF) Circuit Malfunction',
      titleKa: 'ჰაერის ნაკადის სენსორის (MAF) წრედის ხარვეზი',
      descriptionEn: 'ECU detected an electrical fault or implausible signal from the MAF sensor.',
      descriptionKa: 'ECU-მ დააფიქსირა ელექტრული ხარვეზი ან არასწორი სიგნალი MAF სენსორიდან.',
      causesEn: ['Dirty or faulty MAF sensor', 'Air intake leak after MAF', 'Damaged MAF connector/wiring'],
      causesKa: ['დაბინძურებული ან დაზიანებული MAF სენსორი', 'ჰაერის გაჟონვა შემშვებ მილში', 'დაზიანებული კონექტორი ან გაყვანილობა'],
    ),
    'P0101': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Air Metering (MAF)',
      systemKa: 'ჰაერის მიწოდება (MAF)',
      titleEn: 'Mass Air Flow (MAF) Range/Performance',
      titleKa: 'MAF სენსორის დიაპაზონის / მუშაობის დარღვევა',
      descriptionEn: 'Measured airflow does not match expected engine load and RPM.',
      descriptionKa: 'გაზომილი ჰაერის ნაკადი არ შეესაბამება ძრავის ბრუნსა და დატვირთვას.',
      causesEn: ['Contaminated MAF element', 'Vacuum or boost hose leak', 'Clogged air filter'],
      causesKa: ['დაბინძურებული MAF ელემენტი', 'ვაკუუმის ან ტურბოს მილის გაჟონვა', 'გაჭედილი ჰაერის ფილტრი'],
    ),
    'P0113': _DtcEntry(
      severity: DtcSeverity.info,
      systemEn: 'Air Intake',
      systemKa: 'ჰაერის შეწოვა',
      titleEn: 'Intake Air Temperature (IAT) Sensor High Input',
      titleKa: 'შემავალი ჰაერის ტემპერატურის სენსორის მაღალი სიგნალი',
      descriptionEn: 'IAT sensor circuit reads abnormally high voltage (open circuit).',
      descriptionKa: 'IAT სენსორის წრედში დაფიქსირდა გაწყვეტა ან ზედმეტად მაღალი ძაბვა.',
      causesEn: ['Unplugged IAT sensor', 'Broken sensor wire', 'Failed IAT thermistor'],
      causesKa: ['გამორთული IAT სენსორის შტეკერი', 'გაწყვეტილი სადენი', 'დაზიანებული სენსორი'],
    ),
    'P0118': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Cooling System',
      systemKa: 'გაგრილების სისტემა',
      titleEn: 'Engine Coolant Temp (ECT) Circuit High',
      titleKa: 'წყლის ტემპერატურის სენსორის მაღალი სიგნალი',
      descriptionEn: 'Coolant temperature sensor signal is out of high limit, affecting fueling and fans.',
      descriptionKa: 'გაგრილების სითხის სენსორის სიგნალი ნორმას სცდება, რაც გავლენას ახდენს ვენტილატორსა და წვაზე.',
      causesEn: ['Faulty ECT sensor', 'Open wire or bad ground', 'Low coolant / air pocket'],
      causesKa: ['დაზიანებული წყლის ტემპერატურის სენსორი', 'გაწყვეტილი სადენი ან ცუდი მასა', 'ანტიფრიზის ნაკლებობა / ჰაერის საცობი'],
    ),
    'P0128': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Cooling System',
      systemKa: 'გაგრილების სისტემა',
      titleEn: 'Coolant Thermostat Below Regulating Temp',
      titleKa: 'თერმოსტატი — ძრავა ვერ აღწევს სამუშაო ტემპერატურას',
      descriptionEn: 'Engine takes too long to reach normal operating temperature.',
      descriptionKa: 'ძრავა ვერ თბება სამუშაო ტემპერატურამდე საჭირო დროში (თერმოსტატი ღიაა).',
      causesEn: ['Thermostat stuck open', 'Faulty coolant temperature sensor', 'Low coolant level'],
      causesKa: ['ღია მდგომარეობაში გაჭედილი თერმოსტატი', 'დაზიანებული ECT სენსორი', 'ანტიფრიზის დაბალი დონე'],
    ),
    'P0171': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Fuel & Air Mixture',
      systemKa: 'საწვავისა და ჰაერის ნარევი',
      titleEn: 'System Too Lean (Bank 1)',
      titleKa: 'ღარიბი საწვავის ნარევი (Bank 1)',
      descriptionEn: 'Too much air or too little fuel detected in Bank 1; ECU is adding maximum fuel trim.',
      descriptionKa: 'დაფიქსირდა ზედმეტი ჰაერი ან საწვავის ნაკლებობა (Bank 1); ECU იძულებულია გაზარდოს წვა.',
      causesEn: ['Vacuum or intake hose leak', 'Dirty MAF sensor', 'Weak fuel pump or clogged injector', 'PCV valve leak'],
      causesKa: ['ვაკუუმის ან შემშვები მილის ჰაერის შეწოვა', 'დაბინძურებული MAF სენსორი', 'სუსტი ბენზონასოსი ან გაჭედილი ინჟექტორი', 'PCV კლაპნის გაჟონვა'],
    ),
    'P0172': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Fuel & Air Mixture',
      systemKa: 'საწვავისა და ჰაერის ნარევი',
      titleEn: 'System Too Rich (Bank 1)',
      titleKa: 'მდიდარი საწვავის ნარევი (Bank 1)',
      descriptionEn: 'Excess fuel or insufficient air detected in combustion chamber.',
      descriptionKa: 'წვის კამერაში საწვავის სიჭარბე ან ჰაერის ნაკლებობა ფიქსირდება.',
      causesEn: ['Leaking fuel injector', 'Faulty upstream O2 sensor', 'High fuel rail pressure', 'Dirty air filter'],
      causesKa: ['მჟონავი ინჟექტორი', 'დაზიანებული ლამბდა (O2) სენსორი', 'საწვავის ზედმეტი წნევა', 'დაბინძურებული ჰაერის ფილტრი'],
    ),
    'P0174': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Fuel & Air Mixture',
      systemKa: 'საწვავისა და ჰაერის ნარევი',
      titleEn: 'System Too Lean (Bank 2)',
      titleKa: 'ღარიბი საწვავის ნარევი (Bank 2)',
      descriptionEn: 'Excess unmetered air or insufficient fuel on cylinder Bank 2.',
      descriptionKa: 'ცილინდრების მე-2 რიგში (Bank 2) დაფიქსირდა ღარიბი ნარევი.',
      causesEn: ['Intake manifold gasket leak', 'Vacuum line crack', 'MAF sensor error'],
      causesKa: ['შემშვები კოლექტორის საფენის გაჟონვა', 'გაბზარული ვაკუუმის მილი', 'MAF სენსორის ცდომილება'],
    ),
    'P0299': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Turbocharger / Boost',
      systemKa: 'ტურბოკომპრესორი / ბუსტი',
      titleEn: 'Turbocharger / Supercharger Underboost',
      titleKa: 'ტურბოს წნევის ნაკლებობა (Underboost)',
      descriptionEn: 'Actual boost pressure is significantly lower than ECU target boost.',
      descriptionKa: 'ტურბოს ფაქტობრივი წნევა მნიშვნელოვნად დაბალია ECU-ს მიერ მოთხოვნილ წნევაზე.',
      causesEn: ['Boost pipe or intercooler leak', 'Faulty diverter / blow-off valve', 'Stuck wastegate actuator (N75)', 'Worn turbocharger'],
      causesKa: ['ინტერქულერის ან ტურბოს მილის გაჟონვა', 'დაზიანებული ბაიპას / diverter კლაპანი', 'გაჭედილი ვესტგეიტი ან N75 სოლენოიდი', 'ტურბინის ცვეთა'],
    ),
    'P0300': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Ignition System',
      systemKa: 'ანთების სისტემა',
      titleEn: 'Random / Multiple Cylinder Misfire Detected',
      titleKa: 'მრავალჯერადი / შემთხვევითი აფეთქების გამოტოვება (Misfire)',
      descriptionEn: 'Multiple cylinders are failing to ignite properly, risking catalytic converter damage.',
      descriptionKa: 'რამდენიმე ცილინდრში ფიქსირდება აფეთქების გამოტოვება (პერებოი). საშიშია კატალიზატორისთვის.',
      causesEn: ['Worn spark plugs or ignition coils', 'Vacuum leak or low fuel pressure', 'Low cylinder compression'],
      causesKa: ['გაცვეთილი სანთლები (სვეჩები) ან ბაბინები', 'ჰაერის შეწოვა ან საწვავის დაბალი წნევა', 'დაბალი კომპრესია ცილინდრებში'],
    ),
    'P0301': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Ignition System',
      systemKa: 'ანთების სისტემა',
      titleEn: 'Cylinder 1 Misfire Detected',
      titleKa: 'მე-1 ცილინდრში აფეთქების გამოტოვება (Misfire)',
      descriptionEn: 'ECU detected repeated misfires in Cylinder #1.',
      descriptionKa: 'ECU-მ დააფიქსირა აფეთქების გამოტოვება პირველ ცილინდრში.',
      causesEn: ['Cylinder 1 spark plug or coil pack', 'Cylinder 1 fuel injector', 'Compression loss'],
      causesKa: ['მე-1 ცილინდრის სანთელი ან ბაბინა', 'მე-1 ცილინდრის ინჟექტორი', 'კომპრესიის დაკარგვა'],
    ),
    'P0302': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Ignition System',
      systemKa: 'ანთების სისტემა',
      titleEn: 'Cylinder 2 Misfire Detected',
      titleKa: 'მე-2 ცილინდრში აფეთქების გამოტოვება (Misfire)',
      descriptionEn: 'ECU detected repeated misfires in Cylinder #2.',
      descriptionKa: 'ECU-მ დააფიქსირა აფეთქების გამოტოვება მეორე ცილინდრში.',
      causesEn: ['Cylinder 2 spark plug or coil pack', 'Cylinder 2 fuel injector', 'Wiring issue'],
      causesKa: ['მე-2 ცილინდრის სანთელი ან ბაბინა', 'მე-2 ცილინდრის ინჟექტორი', 'კონტაქტის/გაყვანილობის ხარვეზი'],
    ),
    'P0303': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Ignition System',
      systemKa: 'ანთების სისტემა',
      titleEn: 'Cylinder 3 Misfire Detected',
      titleKa: 'მე-3 ცილინდრში აფეთქების გამოტოვება (Misfire)',
      descriptionEn: 'ECU detected repeated misfires in Cylinder #3.',
      descriptionKa: 'ECU-მ დააფიქსირა აფეთქების გამოტოვება მესამე ცილინდრში.',
      causesEn: ['Cylinder 3 spark plug or coil pack', 'Cylinder 3 injector', 'Vacuum leak near port 3'],
      causesKa: ['მე-3 ცილინდრის სანთელი ან ბაბინა', 'მე-3 ცილინდრის ინჟექტორი', 'ვაკუუმის გაჟონვა'],
    ),
    'P0304': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Ignition System',
      systemKa: 'ანთების სისტემა',
      titleEn: 'Cylinder 4 Misfire Detected',
      titleKa: 'მე-4 ცილინდრში აფეთქების გამოტოვება (Misfire)',
      descriptionEn: 'ECU detected repeated misfires in Cylinder #4.',
      descriptionKa: 'ECU-მ დააფიქსირა აფეთქების გამოტოვება მეოთხე ცილინდრში.',
      causesEn: ['Cylinder 4 spark plug or coil pack', 'Cylinder 4 injector', 'Valve/compression wear'],
      causesKa: ['მე-4 ცილინდრის სანთელი ან ბაბინა', 'მე-4 ცილინდრის ინჟექტორი', 'სარქვლის ან კომპრესიის პრობლემა'],
    ),
    'P0335': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'Ignition & Timing',
      systemKa: 'ანთება და სინქრონიზაცია',
      titleEn: 'Crankshaft Position Sensor "A" Circuit',
      titleKa: 'მუხლა ლილვის (კალენვალის) სენსორის წრედის ხარვეზი',
      descriptionEn: 'Loss of crankshaft position signal can cause hard starting or engine stalling.',
      descriptionKa: 'მუხლა ლილვის სენსორის სიგნალის დაკარგვა იწვევს ძრავის ჩაქრობას ან დაქოქვის პრობლემას.',
      causesEn: ['Failed crankshaft sensor', 'Damaged reluctor ring', 'Sensor harness short'],
      causesKa: ['დაზიანებული კალენვალის დაჩიკი', 'დაზიანებული მთვლელი რგოლი', 'სადენის დაზიანება'],
    ),
    'P0340': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Ignition & Timing',
      systemKa: 'ანთება და სინქრონიზაცია',
      titleEn: 'Camshaft Position Sensor "A" Circuit',
      titleKa: 'გამანაწილებელი ლილვის (რასპრედვალის) სენსორის ხარვეზი',
      descriptionEn: 'ECU lost or detected irregular camshaft position pulses.',
      descriptionKa: 'ECU-მ დააფიქსირა რასპრედვალის სენსორის სიგნალის ხარვეზი.',
      causesEn: ['Faulty camshaft sensor', 'Stretched timing chain', 'Wiring connector issue'],
      causesKa: ['დაზიანებული რასპრედვალის სენსორი', 'გაწელილი ჯაჭვი (ცეპი)', 'კონექტორის პრობლემა'],
    ),
    'P0401': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Emissions (EGR)',
      systemKa: 'გამონაბოლქვი (EGR)',
      titleEn: 'Exhaust Gas Recirculation (EGR) Flow Insufficient',
      titleKa: 'EGR სისტემის არასაკმარისი გამტარობა',
      descriptionEn: 'EGR valve is not allowing enough exhaust gas back into the intake manifold.',
      descriptionKa: 'EGR კლაპანი ვერ ატარებს საკმარის გამონაბოლქვ აირს ნამწვის გამო.',
      causesEn: ['Carbon-clogged EGR valve or passages', 'Faulty EGR solenoid', 'DPFE pressure sensor fault'],
      causesKa: ['ნამწვით გაჭედილი EGR კლაპანი', 'დაზიანებული EGR სოლენოიდი', 'წნევის სენსორის ხარვეზი'],
    ),
    'P0420': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Emissions / Catalyst',
      systemKa: 'გამონაბოლქვი / კატალიზატორი',
      titleEn: 'Catalyst System Efficiency Below Threshold (Bank 1)',
      titleKa: 'კატალიზატორის ეფექტურობა ნორმაზე დაბალია (Bank 1)',
      descriptionEn: 'Downstream O2 sensor indicates the catalytic converter is not scrubbing exhaust gases effectively.',
      descriptionKa: 'უკანა ლამბდა სენსორი აფიქსირებს, რომ კატალიზატორი ვეღარ ასუფთავებს გამონაბოლქვს ეფექტურად.',
      causesEn: ['Degraded or missing catalytic converter', 'Exhaust leak before rear O2 sensor', 'Faulty rear O2 sensor'],
      causesKa: ['გაცვეთილი ან ამოღებული კატალიზატორი', 'გამონაბოლქვის სისტემის გაჟონვა', 'დაზიანებული უკანა ლამბდა სენსორი'],
    ),
    'P0442': _DtcEntry(
      severity: DtcSeverity.info,
      systemEn: 'EVAP System',
      systemKa: 'საწვავის ორთქლის სისტემა (EVAP)',
      titleEn: 'EVAP System Small Leak Detected',
      titleKa: 'EVAP სისტემაში მცირე გაჟონვა',
      descriptionEn: 'A small vapor leak was detected in the fuel tank evaporative system.',
      descriptionKa: 'საწვავის ავზის ორთქლის შეკავების სისტემაში მცირე ჰერმეტულობის დარღვევაა.',
      causesEn: ['Loose or worn fuel cap', 'Cracked EVAP hose', 'Leaking purge valve'],
      causesKa: ['არასათანადოდ დახურული ან დაზიანებული ბაკის თავსახური', 'გაბზარული EVAP მილი', 'მჟონავი EVAP კლაპანი'],
    ),
    'P0455': _DtcEntry(
      severity: DtcSeverity.info,
      systemEn: 'EVAP System',
      systemKa: 'საწვავის ორთქლის სისტემა (EVAP)',
      titleEn: 'EVAP System Gross Leak Detected',
      titleKa: 'EVAP სისტემაში დიდი გაჟონვა',
      descriptionEn: 'Large vapor leak detected; commonly triggered by a missing/loose gas cap.',
      descriptionKa: 'დაფიქსირდა დიდი გაჟონვა EVAP სისტემაში; ხშირად ბაკის თავსახურის ბრალია.',
      causesEn: ['Loose gas cap', 'Disconnected EVAP line', 'Stuck open purge solenoid'],
      causesKa: ['ღია ან გაფუჭებული ბაკის თავსახური', 'გამძვრალი EVAP მილი', 'ღია მდგომარეობაში გაჭედილი კლაპანი'],
    ),
    'P0505': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Idle Control',
      systemKa: 'უქმე სვლის მართვა',
      titleEn: 'Idle Air Control (IAC) System Malfunction',
      titleKa: 'უქმე სვლის (ხალასტოი) რეგულატორის ხარვეზი',
      descriptionEn: 'Engine idle RPM cannot be maintained within target range.',
      descriptionKa: 'ძრავა ვერ ინარჩუნებს სტაბილურ უქმე ბრუნს (თამაშობს აბაროტი).',
      causesEn: ['Dirty throttle body', 'Vacuum leak', 'Faulty IAC valve'],
      causesKa: ['დაბინძურებული დროსელის ფარი', 'ვაკუუმის გაჟონვა', 'დაზიანებული ხალასტოი ხოდის რეგულატორი'],
    ),
    'P0562': _DtcEntry(
      severity: DtcSeverity.warning,
      systemEn: 'Charging / Electrical',
      systemKa: 'ელექტრო დამუხტვა',
      titleEn: 'System Voltage Low',
      titleKa: 'სისტემის დაბალი ძაბვა',
      descriptionEn: 'Battery or alternator charging voltage dropped below normal operating threshold.',
      descriptionKa: 'აკუმულატორის ან გენერატორის (დინამოს) ძაბვა დაეცა დასაშვებ ნორმაზე დაბლა.',
      causesEn: ['Weak or aging battery', 'Failing alternator / voltage regulator', 'Corroded battery terminals'],
      causesKa: ['დამჯდარი ან ძველი აკუმულატორი', 'დაზიანებული დინამო / რელე-რეგულატორი', 'დაჟანგული აკუმულატორის კლემები'],
    ),
    'U0100': _DtcEntry(
      severity: DtcSeverity.critical,
      systemEn: 'CAN Bus Network',
      systemKa: 'CAN Bus ქსელი',
      titleEn: 'Lost Communication With ECM/PCM "A"',
      titleKa: 'დაიკარგა კავშირი ძრავის კომპიუტერთან (ECM/PCM)',
      descriptionEn: 'Another control module stopped receiving CAN bus messages from the Engine Control Module.',
      descriptionKa: 'სხვა მოდულებმა დაკარგეს CAN ქსელის კავშირი ძრავის მართვის ბლოკთან.',
      causesEn: ['Blown ECU fuse or relay', 'Low battery voltage', 'CAN High/Low wiring fault'],
      causesKa: ['დამწვარი ECU დამცველი ან რელე', 'დაბალი ძაბვა', 'CAN ქსელის სადენის დაზიანება'],
    ),
  };
}
