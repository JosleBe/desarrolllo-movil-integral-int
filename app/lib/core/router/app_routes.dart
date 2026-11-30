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
  static const modosDemo = '/modos-demo';
  static const users = '/users';
  static const rentals = '/rentals';

  /// Ruta de una conversaci��n por id.
  static String chat(String id) => '$chats/$id';

  /// Ruta de detalle de una publicaci��n por id.
  static String listingDetail(String id) => '$listing/$id';

  /// Ruta del perfil p��blico de un usuario por id.
  static String userProfile(String id) => '$users/$id';

  /// Ruta del detalle de una renta por id (HU-52).
  static String rentalDetail(String id) => '$rentals/$id';

  /// Rutas accesibles sin sesión iniciada.
  static const public = {login, register, verify, forgotPassword, modosDemo};

  /// Rutas que solo tienen sentido sin sesión iniciada.
  static const guestOnly = {login, register};
}
