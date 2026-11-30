/// Definición centralizada de rutas de navegación de la aplicación.
abstract final class AppRoutes {
  static const login = '/login';
  static const register = '/register';
  static const verify = '/verify';
  static const home = '/home';
  static const profile = '/profile';
  static const listing = '/listing';
  static const forgotPassword = '/forgot-password';
  static const changePassword = '/change-password';
  static const sessions = '/sessions';
  static const deleteAccount = '/delete-account';
  static const notifications = '/notifications';
  static const favorites = '/favorites';
  static const categories = '/categories';
  static const chats = '/chats';
  static const paymentHistory = '/payment-history';
  static const sellerEarnings = '/seller-earnings';
  static const rentalDetail = '/rental';
  static const modosDemo = '/modos-demo';

  /// Ruta de una conversación por id.
  static String chat(String id) => '$chats/$id';

  /// Ruta de detalle de una publicación por id.
  static String listingDetail(String id) => '$listing/$id';

  /// Ruta de detalle de una renta por id.
  static String rentalDetailId(String id) => '$rentalDetail/$id';

  /// Rutas accesibles sin sesión iniciada.
  static const public = {login, register, verify, forgotPassword, modosDemo};

  /// Rutas que solo tienen sentido sin sesión iniciada.
  static const guestOnly = {login, register};
}
