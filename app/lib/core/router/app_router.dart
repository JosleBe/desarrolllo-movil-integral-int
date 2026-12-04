import 'package:flutter/foundation.dart';
import '../config/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/change_password_page.dart';
import '../../features/auth/presentation/delete_account_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/notifications_page.dart';
import '../../features/auth/presentation/profile_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/auth/presentation/sessions_page.dart';
import '../../features/auth/presentation/verify_email_page.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/catalog/presentation/categories_page.dart';
import '../../features/catalog/presentation/favorites_page.dart';
import '../../features/catalog/presentation/listing_detail_page.dart';
import '../../features/chat/domain/chat_conversation.dart';
import '../../features/chat/presentation/chat_list_page.dart';
import '../../features/chat/presentation/conversation_page.dart';
import '../../features/diagnostico/presentation/panel_modos_page.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/rentals/presentation/payment_history_page.dart';
import '../../features/rentals/presentation/rental_detail_page.dart';
import '../../features/rentals/presentation/seller_earnings_page.dart';
import '../../features/reviews/presentation/user_profile_page.dart';
import 'app_routes.dart';

export 'app_routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.login,
    // Reevalúa las redirecciones cuando cambia el estado de sesión.
    refreshListenable: _AuthRefresh(ref),
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);

      // Mientras se resuelve la sesión inicial, no redirigir.
      if (auth.isLoading && auth.user == null) return null;

      final loggedIn = auth.isAuthenticated;
      final location = state.matchedLocation;
      final onAuthFlow = AppRoutes.public.contains(location);

      // Sin sesión y fuera del flujo de auth: ir a login.
      if (!loggedIn && !onAuthFlow) return AppRoutes.login;

      // Con sesión y en login/registro: ir a home.
      if (loggedIn && AppRoutes.guestOnly.contains(location)) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: AppRoutes.verify,
        builder: (context, state) {
          final args = state.extra as VerifyArgs?;
          // Si se entra sin argumentos (p. ej. recarga web), vuelve a login.
          if (args == null) {
            return const LoginPage();
          }
          return VerifyEmailPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeShell(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.paymentHistory,
        builder: (context, state) => const PaymentHistoryPage(),
      ),
      GoRoute(
        path: AppRoutes.sellerEarnings,
        builder: (context, state) => const SellerEarningsPage(),
      ),
      if (!Env.isProd)
        GoRoute(
          path: AppRoutes.modosDemo,
          builder: (context, state) => const PanelModosPage(),
        ),
      GoRoute(
        path: '${AppRoutes.listing}/:id',
        builder: (context, state) =>
            ListingDetailPage(listingId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.changePassword,
        builder: (context, state) => const ChangePasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.sessions,
        builder: (context, state) => const SessionsPage(),
      ),
      GoRoute(
        path: AppRoutes.deleteAccount,
        builder: (context, state) => const DeleteAccountPage(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsPage(),
      ),
      GoRoute(
        path: AppRoutes.favorites,
        builder: (context, state) => const FavoritesPage(),
      ),
      GoRoute(
        path: AppRoutes.categories,
        builder: (context, state) => const CategoriesPage(),
      ),
      GoRoute(
        path: AppRoutes.chats,
        builder: (context, state) => const ChatListPage(),
      ),
      GoRoute(
        path: '${AppRoutes.chats}/:id',
        builder: (context, state) {
          final conversation = state.extra;
          if (conversation is! ChatConversation) {
            return const ChatListPage();
          }
          return ChatConversationPage(conversation: conversation);
        },
      ),
      GoRoute(
        path: '${AppRoutes.rentals}/:id',
        builder: (context, state) =>
            RentalDetailPage(rentalId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${AppRoutes.users}/:id',
        builder: (context, state) => UserProfilePage(
          userId: state.pathParameters['id']!,
          displayName: state.extra as String?,
        ),
      ),
    ],
  );
});

/// Adapta el provider de sesión a un [Listenable] para que go_router
/// reevalúe `redirect` cada vez que cambia la autenticación.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
  }
}
