enum UnitSystem { metric, imperial }

class UnitConverter {
  static double speed(double kmh, UnitSystem system) {
    return system == UnitSystem.metric ? kmh : kmh * 0.621371;
  }

  static String speedUnit(UnitSystem system, bool isKa) {
    if (system == UnitSystem.metric) return isKa ? 'კმ/სთ' : 'km/h';
    return 'mph';
  }

  static double temperature(double celsius, UnitSystem system) {
    return system == UnitSystem.metric ? celsius : (celsius * 9 / 5) + 32;
  }

  static String tempUnit(UnitSystem system) {
    return system == UnitSystem.metric ? '°C' : '°F';
  }

  static double boostBar(double bar, UnitSystem system) {
    return system == UnitSystem.metric ? bar : bar * 14.5038;
  }

  static String boostUnit(UnitSystem system) {
    return system == UnitSystem.metric ? 'bar' : 'psi';
  }

  static double pressureKpa(double kpa, UnitSystem system) {
    return system == UnitSystem.metric ? kpa : kpa * 0.145038;
  }

  static String pressureUnit(UnitSystem system) {
    return system == UnitSystem.metric ? 'kPa' : 'psi';
  }

  static double fuelConsumption(double lPer100Km, UnitSystem system) {
    if (system == UnitSystem.metric) return lPer100Km;
    if (lPer100Km <= 0.1) return 99.9;
    return (235.215 / lPer100Km).clamp(0.0, 99.9);
  }

  static String fuelUnit(UnitSystem system, bool isKa) {
    if (system == UnitSystem.metric) return isKa ? 'ლ/100კმ' : 'L/100km';
    return 'MPG';
  }

  static double distanceKm(double km, UnitSystem system) {
    return system == UnitSystem.metric ? km : km * 0.621371;
  }

  static String distanceUnit(UnitSystem system, bool isKa) {
    if (system == UnitSystem.metric) return isKa ? 'კმ' : 'km';
    return 'mi';
  }
}
