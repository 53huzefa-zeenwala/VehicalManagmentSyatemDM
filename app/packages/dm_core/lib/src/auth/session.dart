import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/error_reporting.dart';
import '../models/models.dart';
import '../net/api_exception.dart';
import '../push/push.dart';
import '../repos/repos.dart';

/// Where the user is: still checking the stored session, signed out (optionally with why), or signed in.
sealed class SessionState {
  const SessionState();
}

final class SessionChecking extends SessionState {
  const SessionChecking();
}

final class SignedOut extends SessionState {
  const SignedOut({this.message});

  /// Why the user was signed out (session ended, account deactivated), shown on the sign-in screen.
  final String? message;
}

final class SignedIn extends SessionState {
  const SignedIn(this.me);

  final Me me;
}

/// This app version is below the minimum an admin set (D-058). Only signing out works until a newer version is
/// installed.
final class UpdateRequired extends SessionState {
  const UpdateRequired(this.message);

  final String message;
}

/// Staff or Admin, picked on the sign-in screen (D-088). Sign-in is refused when the account's role differs (the
/// server still checks every call); a stored session opens as the account's own role and sets this to it.
final appRoleProvider = StateProvider<UserRole>((ref) => UserRole.guard);

/// Sign-in state for the whole app. The session itself is the API's HttpOnly cookie, kept by the API client.
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    final api = ref.watch(apiClientProvider)
      ..onSessionEnded = ((error) => _endSession(error.detail))
      ..onUpdateRequired = ((error) => state = UpdateRequired(error.detail));
    ref.onDispose(() {
      api
        ..onSessionEnded = null
        ..onUpdateRequired = null;
    });
    listenSelf((previous, next) {
      ErrorReporting.setUser(next is SignedIn ? next.me : null);
      if (next is SignedIn && previous is! SignedIn) {
        // Push to this phone from now on (D-061); never holds up sign-in.
        unawaited(ref.read(pushRegistrationProvider).register());
      }
    });
    Future.microtask(restore);
    return const SessionChecking();
  }

  Repos get _repos => ref.read(reposProvider);

  /// "Check again" on the update screen: back to the normal start-up check (signed in again if the minimum was
  /// lowered, or the sign-in screen when there is no session).
  Future<void> recheck() async {
    state = const SessionChecking();
    await restore();
  }

  /// On start-up: a stored cookie that is still valid signs the user straight in, as their own role.
  Future<void> restore() async {
    try {
      state = _signedIn(await _repos.me());
    } on ApiException catch (error) {
      if (error.isUpdateRequired) {
        state = UpdateRequired(error.detail);
        return;
      }
      // No session, or the server can't be reached: show sign-in (it explains connection problems when used).
      state = SignedOut(message: error.endsSession ? null : (error.isTransient ? null : error.detail));
    }
  }

  /// Throws [ApiException] for wrong ID/password, lockout, deactivated, or connection problems.
  Future<void> login(String loginId, String password) async {
    final me = await _repos.login(loginId, password);
    final chosen = ref.read(appRoleProvider);
    if (me.role != chosen) {
      // Signed in on the server, but as the other role: end that session and say which toggle to use.
      await _repos.logout().catchError((Object _) {});
      await ref.read(apiClientProvider).clearSession();
      throw ApiException(
        status: 403,
        code: 'WRONG_ROLE',
        title: 'Wrong sign-in type',
        detail: me.role == UserRole.admin
            ? 'This is an admin account. Choose Admin above, then sign in.'
            : 'This is a staff account. Choose Staff above, then sign in.',
      );
    }
    state = _signedIn(me);
  }

  /// Reloads the profile (name, this month's totals, active-trip flag).
  Future<void> refreshMe() async {
    if (state is! SignedIn) {
      return;
    }
    state = _signedIn(await _repos.me());
  }

  Future<void> logout() async {
    // Stop pushes to this phone first, while the session can still tell the server (D-061).
    await ref.read(pushRegistrationProvider).unregister();
    try {
      await _repos.logout();
    } on ApiException {
      // Sign out locally even if the server can't be reached.
    }
    await ref.read(apiClientProvider).clearSession();
    state = const SignedOut();
  }

  /// Signed in as [me]; the sign-in toggle follows, so it shows their side after they sign out.
  SessionState _signedIn(Me me) {
    ref.read(appRoleProvider.notifier).state = me.role;
    return SignedIn(me);
  }

  /// The server ended a live session (expired, password changed elsewhere, deactivated). Ignored while the app is
  /// still checking a stored session at start-up: having no session then is normal, not news for the user.
  Future<void> _endSession(String message) async {
    if (state is! SignedIn) {
      return;
    }
    unawaited(ref.read(pushRegistrationProvider).unregister(server: false));
    await ref.read(apiClientProvider).clearSession();
    state = SignedOut(message: message);
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

/// The signed-in user; only read this inside signed-in screens.
final meProvider = Provider<Me>((ref) {
  final session = ref.watch(sessionProvider);
  if (session is SignedIn) {
    return session.me;
  }
  throw StateError('Not signed in');
});
