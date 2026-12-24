abstract class AppointmentsPaths {
  static const home = '/appointments';
  static const create = '/appointments/new';
  static const myModifications = '/appointments/modifications';
  static const hospitalRequests = '/hospital/appointments/requests';
  static const hospitalModifications = '/hospital/appointments/modifications';
  static const hospitalSearch = '/hospital/appointments/search';
  static const hospitalStatistics = '/hospital/appointments/statistics';
  static const hospitalSchedule = '/hospital/appointments/schedule';
  static const scanQr = '/hospital/appointments/scan-qr';
  static String detail(int id) => '/appointments/$id';
  static String edit(int id) => '/appointments/$id/edit';
  static String requestModification(int id) => '/appointments/$id/request-modification';
}
