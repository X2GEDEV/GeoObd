enum AppLanguage { ka, en }

class AppStrings {
  final AppLanguage lang;

  const AppStrings(this.lang);

  bool get isKa => lang == AppLanguage.ka;

  String t(String ka, String en) => isKa ? ka : en;

  // App & Navigation
  String get appName => 'ApexOBD';
  String get navDashboard => t('დაფა', 'Dashboard');
  String get navDiagnostics => t('დიაგნოსტიკა', 'Diagnostics');
  String get navSensors => t('სენსორები', 'Sensors');
  String get navPerformance => t('ტესტი / ECU', 'Perf & ECU');
  String get navSettings => t('კავშირი', 'Connect');

  // Connection states
  String get connected => t('დაკავშირებულია', 'Connected');
  String get connecting => t('უკავშირდება...', 'Connecting...');
  String get initializing => t('ELM327 ინიციალიზაცია...', 'Initializing ELM327...');
  String get disconnected => t('გათიშულია', 'Disconnected');
  String get connect => t('დაკავშირება', 'Connect');
  String get disconnect => t('გათიშვა', 'Disconnect');
  String get demoMode => t('დემო სიმულატორი', 'Demo Simulator');
  String get tapToConnect => t('დააჭირეთ OBD2-ზე დასაკავშირებლად', 'Tap to connect OBD2');

  // Dashboard
  String get sportCockpit => t('სპორტული დაფა', 'Sport Cockpit');
  String get turboMetrics => t('ტურბო და ძრავა', 'Turbo & Engine');
  String get hudMode => t('HUD რეჟიმი', 'HUD Mode');
  String get mirrorHud => t('სარკისებრი პროექცია', 'Mirror Projection');
  String get exitHud => t('გასვლა', 'Exit HUD');
  String get rpm => t('ბრუნი', 'RPM');
  String get speed => t('სიჩქარე', 'SPEED');
  String get coolant => t('წყლის ტემპ.', 'COOLANT');
  String get boost => t('ტურბო / ბუსტი', 'BOOST');
  String get battery => t('აკუმულატორი', 'BATTERY');
  String get engineLoad => t('ძრავის დატვირთვა', 'ENGINE LOAD');
  String get throttle => t('დროსელი', 'THROTTLE');
  String get fuelConsumption => t('მყისიერი წვა', 'INST. FUEL');
  String get intakeTemp => t('შემავალი ჰაერი', 'INTAKE TEMP');
  String get oilTemp => t('ზეთის ტემპ.', 'OIL TEMP');
  String get maf => t('ჰაერის ნაკადი (MAF)', 'MAF AIRFLOW');
  String get timing => t('ანთების კუთხე', 'TIMING ADV.');
  String get stft => t('მოკლე კორექცია (STFT)', 'SHORT FUEL TRIM');
  String get ltft => t('გრძელი კორექცია (LTFT)', 'LONG FUEL TRIM');

  // Diagnostics
  String get diagTitle => t('შეცდომების დიაგნოსტიკა', 'DTC Diagnostics');
  String get scanNow => t('სკანირება', 'Scan All Systems');
  String get scanning => t('იკითხება ECU...', 'Scanning ECU...');
  String get clearCodes => t('შეცდომების წაშლა', 'Clear DTCs');
  String get clearCodesTitle => t('წავშალოთ შეცდომები (Mode 04)?', 'Clear Trouble Codes (Mode 04)?');
  String get clearCodesBody => t(
        'ეს ბრძანება წაშლის Check Engine (MIL) ნათურას, შენახულ შეცდომებს და Freeze Frame მონაცემებს. რეკომენდებულია ზამოკი იყოს ჩართული, ძრავა კი გამორთული.',
        'This resets the Check Engine Light (MIL), stored DTCs, and Freeze Frame data. Recommended: Ignition ON with Engine OFF.',
      );
  String get cancel => t('გაუქმება', 'Cancel');
  String get confirmClear => t('დიახ, წაშლა', 'Yes, Clear Codes');
  String get noFaultsTitle => t('შეცდომები არ მოიძებნა', 'No Trouble Codes Found');
  String get noFaultsSub => t(
        'ყველა სისტემა მწყობრშია. ჩაატარეთ სკანირება ECU-ს ხელახლა შესამოწმებლად.',
        'All monitored systems look healthy. Run a scan anytime to re-check your ECU.',
      );
  String get filterAll => t('ყველა', 'All');
  String get filterStored => t('შენახული (03)', 'Stored (03)');
  String get filterPending => t('მიმდინარე (07)', 'Pending (07)');
  String get filterPermanent => t('მუდმივი (0A)', 'Permanent (0A)');
  String get probableCauses => t('სავარაუდო მიზეზები', 'Probable Causes');
  String get freezeFrame => t('Freeze Frame მონაცემები', 'Freeze Frame Snapshot');
  String get imReadiness => t('ემისიების მზადყოფნა (I/M)', 'Emissions Readiness (I/M)');
  String get ready => t('მზადაა', 'Ready');
  String get notReady => t('არ არის მზად', 'Not Ready');

  // Sensors & Charts
  String get sensorsTitle => t('ცოცხალი სენსორები', 'Live Sensors');
  String get searchSensors => t('სენსორის ძიება (მაგ: RPM, წყალი, MAF)...', 'Search sensors (RPM, Coolant, MAF)...');
  String get liveChart => t('რეალურ დროში გრაფიკი', 'Live Telemetry Chart');
  String get tapSensorToChart => t('დააჭირეთ სენსორს გრაფიკზე დასამატებლად (მაქს. 3)', 'Tap any sensor to plot on live chart (max 3)');
  String get minVal => t('მინ', 'MIN');
  String get maxVal => t('მაქს', 'MAX');
  String get pauseChart => t('პაუზა', 'Pause');
  String get resumeChart => t('გაგრძელება', 'Resume');

  // Performance & Vehicle
  String get perfTitle => t('აჩქარება და ავტომობილი', 'Performance & Vehicle');
  String get accelTimer => t('აჩქარების ტესტი', 'Acceleration Timer');
  String get zeroToHundred => t('0 – 100 კმ/სთ', '0 – 100 km/h');
  String get zeroToSixty => t('0 – 60 მილი/სთ', '0 – 60 mph');
  String get armedWaiting => t('მზადაა — დაძარით ავტომობილი!', 'ARMED — Launch when ready!');
  String get runningTest => t('აჩქარება მიმდინარეობს...', 'Acceleration in progress...');
  String get stopToArm => t('გააჩერეთ ავტომობილი (0 კმ/სთ) ტესტის დასაწყებად', 'Come to a full stop (0 km/h) to arm timer');
  String get armTest => t('ტესტის ჩართვა', 'Arm Launch');
  String get resetTest => t('განულება', 'Reset');
  String get bestTime => t('საუკეთესო დრო', 'Best Run');
  String get vehicleInfo => t('ავტომობილის და ECU ინფო', 'Vehicle & ECU Info');
  String get vinCode => t('VIN კოდი', 'VIN Code');
  String get protocol => t('OBD2 პროტოკოლი', 'OBD2 Protocol');
  String get adapterVersion => t('ადაპტერი', 'Adapter');
  String get supportedPids => t('მხარდაჭერილი PID-ები', 'Supported PIDs');
  String get readVin => t('VIN-ის წაკითხვა', 'Read VIN');

  // Connection & Settings
  String get connectionCenter => t('OBD2 კავშირის ცენტრი', 'OBD2 Connection Center');
  String get tabBle => t('BLE 4.0/5.0', 'BLE 4.0/5.0');
  String get tabWifi => t('Wi-Fi', 'Wi-Fi');
  String get tabClassic => t('BT Classic', 'BT Classic');
  String get tabDemo => t('Demo', 'Demo');
  String get scanDevices => t('მოწყობილობების ძიება', 'Scan Devices');
  String get scanningDevices => t('მიმდინარეობს ძიება...', 'Scanning...');
  String get wifiHint => t(
        'დაუკავშირდით ადაპტერის Wi-Fi ქსელს (მაგ: WiFi_OBDII) ტელეფონის პარამეტრებიდან, შემდეგ დააჭირეთ დაკავშირებას.',
        'Join your adapter Wi-Fi network (e.g. WiFi_OBDII) in phone settings, then tap Connect.',
      );
  String get classicAndroidOnly => t(
        'Bluetooth Classic (SPP) მხარდაჭერილია მხოლოდ Android-ზე. iOS-ისთვის გამოიყენეთ BLE 4.0/5.0 ან Wi-Fi ELM327 ადაპტერი.',
        'Bluetooth Classic (SPP) is supported on Android only. On iOS, use a BLE 4.0/5.0 or Wi-Fi ELM327 adapter.',
      );
  String get settings => t('პარამეტრები', 'Settings');
  String get language => t('ენა', 'Language');
  String get units => t('საზომი ერთეულები', 'Units');
  String get metric => t('მეტრული (კმ/სთ, °C, bar)', 'Metric (km/h, °C, bar)');
  String get imperial => t('იმპერიული (mph, °F, psi)', 'Imperial (mph, °F, psi)');
  String get cockpitTheme => t('დაფის ფერი', 'Cockpit Accent');
  String get openTerminal => t('ELM327 AT ტერმინალი', 'ELM327 AT Terminal');
  String get terminalSub => t('პირდაპირი OBD / AT ბრძანებების გაგზავნა', 'Send raw AT & OBD2 hex commands');
  String get demoScenario => t('სიმულატორის რეჟიმი', 'Simulator Scenario');
}
