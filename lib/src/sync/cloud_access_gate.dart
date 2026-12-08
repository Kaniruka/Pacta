import '../auth/auth_repository.dart';
import '../auth/user_lifecycle.dart';

/// Decides whether a cloud module may still act for [userId].
///
/// One gate serves version inspection, automatic upload and manual transfer, so
/// every path agrees on what "the account may touch the cloud" means. Both
/// checks re-read the account identity after the lifecycle read: an account
/// switch that lands mid-read denies access instead of letting the previous
/// account's work continue.
///
/// [canAccess] refreshes lifecycle state before work that writes or reads cloud
/// data; [isAccessible] trusts the cached state for background scheduling that
/// must not wait on the network.
class CloudAccessGate {
  const CloudAccessGate({
    required this.userId,
    required this.auth,
    required this.lifecycle,
  });

  final String userId;
  final AuthRepository auth;
  final UserLifecycleStatusRepository lifecycle;

  Future<bool> canAccess() async {
    if (auth.currentUserId != userId) return false;
    final status = await lifecycle.refresh();
    return auth.currentUserId == userId && !status.isSuspended;
  }

  Future<bool> isAccessible() async {
    if (auth.currentUserId != userId) return false;
    final status = await lifecycle.readCachedStatus();
    return auth.currentUserId == userId &&
        status != null &&
        !status.isSuspended;
  }
}
