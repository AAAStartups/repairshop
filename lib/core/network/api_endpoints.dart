class ApiEndpoints {
  // Unified production API used identically across Web, iOS, and Android.
  // Override locally when needed via: --dart-define=API_BASE_URL=http://10.0.2.2:5000/api
  static const String productionBaseUrl = 'https://kaptonlab-api.akashhga.workers.dev/api';
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: productionBaseUrl,
  );
  static const String localAndroidEmulatorBaseUrl = 'http://10.0.2.2:5000/api';

  // Endpoints
  static const String health = '/health';
  
  // Auth & Member Profile
  static const String sendOtp = '/auth/send-otp';
  static const String verifyOtp = '/auth/verify-otp';
  static const String me = '/auth/me';
  static const String profile = '/auth/profile';
  static const String addresses = '/auth/addresses';

  // Catalog
  static const String brands = '/catalog/brands';
  static const String popularRepairs = '/catalog/repairs/popular';
  static const String searchModels = '/catalog/search';
  static const String flagshipModels = '/catalog/flagships';
  static String brandModels(String brandId) => '/catalog/brands/${Uri.encodeComponent(brandId)}/models';
  static String modelRepairs(String modelId) => '/catalog/models/${Uri.encodeComponent(modelId)}/repairs';

  // Bookings & Orders
  static const String bookings = '/bookings';
  static String cancelBooking(String id) => '/bookings/${Uri.encodeComponent(id)}/cancel';
  static String rescheduleBooking(String id) => '/bookings/${Uri.encodeComponent(id)}/reschedule';
  static const String orderQueue = '/orders/queue';
  static String trackOrder(String orderId) => '/orders/${Uri.encodeComponent(orderId)}/track';
  static String advanceOrderStage(String orderId) => '/orders/${Uri.encodeComponent(orderId)}/advance-stage';
  static String claimOrder(String orderId) => '/orders/${Uri.encodeComponent(orderId)}/claim';
  static String warranty(String orderId) => '/orders/${Uri.encodeComponent(orderId)}/warranty';

  // Cloud Storage
  static const String storageUpload = '/storage/upload';
}
