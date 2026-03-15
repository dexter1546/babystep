class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String babySetup = '/baby-setup';
  static const String babyList = '/babies';

  // Main shell
  static const String dashboard = '/dashboard';
  static const String quickLog = '/quick-log';
  static const String medical = '/medical';
  static const String growth = '/growth';
  static const String functions = '/functions';
  static const String settings = '/settings';

  // Quick log sub-routes
  static const String logFeeding = '/quick-log/feeding';
  static const String logSleep = '/quick-log/sleep';
  static const String logDiaper = '/quick-log/diaper';

  // Medical sub-routes
  static const String medicalCalendar = '/medical/calendar';
  static const String medicalDocuments = '/medical/documents';

  // Nurse
  static const String nursePortal = '/nurse';

  // Camera
  static const String camera = '/camera';
}
