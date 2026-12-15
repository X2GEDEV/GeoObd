import '../models/connection_device.dart';

abstract class ObdTransport {
  AdapterTransportType get transportType;
  bool get isConnected;
  Stream<String> get incomingData;
  Stream<bool> get connectionStateStream;

  Future<void> connect(ObdDeviceInfo device);
  Future<void> write(String command);
  Future<void> disconnect();
  void dispose();
}
