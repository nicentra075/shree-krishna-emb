import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shree_krishna_core/errors/failures.dart';
import 'package:shree_krishna_core/models/user_model.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart' show ThemeCubit;
import 'package:shree_krishna_core/utils/either.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_bloc.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_event.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_state.dart';
import 'package:shree_krishna_emb/core/constants/app_constants.dart';
import 'package:shree_krishna_emb/core/di/service_locator.dart';
import 'package:shree_krishna_emb/data/services/remembered_login_store.dart';
import 'package:shree_krishna_emb/domain/repositories/auth_repository.dart';
import 'package:shree_krishna_emb/domain/usecases/auth_usecases.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:shree_krishna_emb/routes/app_routes.dart';
import 'package:shree_krishna_emb/screens/auth/complete_profile_screen.dart';
import 'package:shree_krishna_emb/screens/auth/otp_verification_screen.dart';
import 'package:shree_krishna_emb/screens/settings/settings_screen.dart';

const _phone = '+919876543210';
final _settingsNavigator = GlobalKey<NavigatorState>();

UserModel _user({String method = 'google', String? name, String? phone}) =>
    UserModel(
      id: 'u1',
      email: 'a@b.com',
      name: name,
      phoneNumber: phone,
      loginMethod: method,
      createdAt: DateTime(2026),
      isActive: true,
    );

class _FakeRepo implements AuthRepository {
  AuthResult? google;
  AuthResult? phone;
  UserModel? current;
  List<String> verificationIds = ['id-1', 'id-2'];
  int sends = 0;
  Either<Failure, void> deletion = const Right(null);
  int deletions = 0;
  final verifiedWith = <String>[];

  @override
  Future<Either<Failure, UserModel>> signInWithEmail({
    required String email,
    required String password,
  }) async => const Left(ServerFailure('nope'));

  @override
  Future<Either<Failure, AuthResult>> signInWithGoogle() async =>
      Right(google!);

  @override
  Future<Either<Failure, String>> sendPhoneOtp(String phoneNumber) async =>
      Right(verificationIds[sends++]);

  @override
  Future<Either<Failure, AuthResult>> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
    String? phoneNumber,
  }) async {
    verifiedWith.add(verificationId);
    return Right(phone!);
  }

  @override
  Future<Either<Failure, void>> deleteAccount() async {
    deletions++;
    return deletion;
  }

  @override
  Future<Either<Failure, UserModel?>> getCurrentUser() async => Right(current);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AuthBloc _bloc(AuthRepository repo) => AuthBloc(
  signUpUseCase: SignUpUseCase(repo),
  signInUseCase: SignInUseCase(repo),
  signInWithGoogleUseCase: SignInWithGoogleUseCase(repo),
  signInWithAppleUseCase: SignInWithAppleUseCase(repo),
  sendPhoneOtpUseCase: SendPhoneOtpUseCase(repo),
  verifyPhoneOtpUseCase: VerifyPhoneOtpUseCase(repo),
  completeGoogleProfileUseCase: CompleteGoogleProfileUseCase(repo),
  completePhoneProfileUseCase: CompletePhoneProfileUseCase(repo),
  signOutUseCase: SignOutUseCase(repo),
  deleteAccountUseCase: DeleteAccountUseCase(repo),
  getCurrentUserUseCase: GetCurrentUserUseCase(repo),
  sendPasswordResetEmailUseCase: SendPasswordResetEmailUseCase(repo),
);

void main() {
  late _FakeRepo repo;
  late AuthBloc bloc;

  setUp(() {
    repo = _FakeRepo();
    bloc = _bloc(repo);
  });

  tearDown(() => bloc.close());

  Future<AuthState> settle(AuthEvent event) {
    final next = bloc.stream.firstWhere((s) => s is! AuthLoading);
    bloc.add(event);
    return next;
  }

  group('delete account on the Settings screen', () {
    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppLocalization.initialize(prefs);
      final authBloc = _bloc(repo);
      addTearDown(authBloc.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<ThemeCubit>(create: (_) => ThemeCubit(prefs)),
          ],
          child: MaterialApp(
            navigatorKey: _settingsNavigator,
            home: const SettingsScreen(),
            routes: {AppRoutes.login: (_) => const Text('login page')},
          ),
        ),
      );
      AppSnackbar.setNavigatorKey(_settingsNavigator);
      await tester.pumpAndSettle();
      final row = find.text(AppLocalization.strings.deleteAccount);
      await tester.scrollUntilVisible(row, 100);
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    testWidgets('cancel keeps the account', (tester) async {
      await open(tester);
      await tester.tap(find.text(AppLocalization.strings.cancel));
      await tester.pumpAndSettle();
      expect(repo.deletions, 0);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('confirming deletes it and opens login', (tester) async {
      await open(tester);
      await tester.tap(find.text(AppLocalization.strings.delete));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(repo.deletions, 1);
      expect(find.text('login page'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  group('delete account', () {
    Future<List<AuthState>> run() async {
      repo.current = _user(name: 'Asha', phone: _phone);
      await settle(const CheckAuthStatusEvent());
      final states = <AuthState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(const DeleteAccountEvent());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      return states;
    }

    test('signs the user out', () async {
      final states = await run();
      expect(states.last, isA<AuthAccountDeleted>());
      expect(states.last, isA<AuthUnauthenticated>());
    });

    test('a failure shows the error and keeps the user signed in', () async {
      repo.deletion = const Left(ServerFailure('nope'));
      final states = await run();
      expect(states[1], const AuthError(message: 'nope'));
      expect(states.last, isA<AuthAuthenticated>());
    });
  });

  group('interrupted profile completion', () {
    test('Google user without a phone is sent to complete profile', () async {
      repo.google = AuthResult(user: _user(name: 'Asha'), isNewUser: false);
      expect(
        await settle(const SignInWithGoogleEvent()),
        isA<AuthNewGoogleUser>(),
      );
    });

    test('phone user without a name is sent to complete profile', () async {
      repo.phone = AuthResult(
        user: _user(method: 'phone', phone: _phone),
        isNewUser: false,
      );
      expect(
        await settle(
          const VerifyPhoneOtpEvent(
            verificationId: 'id-1',
            smsCode: '123456',
            phoneNumber: _phone,
          ),
        ),
        isA<AuthNewPhoneUser>(),
      );
    });

    test('restored session with incomplete profile is not signed in', () async {
      repo.current = _user(name: 'Asha');
      expect(
        await settle(const CheckAuthStatusEvent()),
        isA<AuthNewGoogleUser>(),
      );
    });

    test('complete and email profiles sign straight in', () async {
      repo.current = _user(name: 'Asha', phone: _phone);
      expect(
        await settle(const CheckAuthStatusEvent()),
        isA<AuthAuthenticated>(),
      );
      repo.current = _user(method: 'email');
      expect(
        await settle(const CheckAuthStatusEvent()),
        isA<AuthAuthenticated>(),
      );
    });
  });

  test('instantly verified phone skips the OTP screen', () async {
    repo.verificationIds = [AuthRepository.instantVerificationId];
    repo.phone = AuthResult(
      user: _user(method: 'phone', phone: _phone),
      isNewUser: true,
    );
    expect(
      await settle(const SendPhoneOtpEvent(phoneNumber: _phone)),
      isA<AuthNewPhoneUser>(),
    );
    expect(repo.verifiedWith, [AuthRepository.instantVerificationId]);
  });

  group('stacked auth screens', () {
    late GlobalKey<NavigatorState> nav;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      await AppLocalization.initialize(await SharedPreferences.getInstance());
      nav = GlobalKey<NavigatorState>();
      AppSnackbar.setNavigatorKey(nav);
    });

    tearDown(() {
      getIt.unregister<AuthBloc>();
      getIt.unregister<RememberedLoginStore>();
    });

    Future<void> pumpLogin(WidgetTester tester) async {
      // Built inside the test body so its streams run on the fake clock.
      bloc = _bloc(repo);
      getIt.registerSingleton<AuthBloc>(bloc);
      final store = RememberedLoginStore(
        prefs: await SharedPreferences.getInstance(),
      );
      await store.cleanUp(); // as main() does at startup
      getIt.registerSingleton<RememberedLoginStore>(store);
      tester.view.physicalSize = const Size(1200, 2800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          onGenerateInitialRoutes: (_) => [
            AppRoutes.onGenerateRoute(
              const RouteSettings(name: AppRoutes.login),
            ),
          ],
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
    }

    Future<void> flush(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    TextEditingController field(WidgetTester tester, int index) =>
        tester.widget<TextField>(find.byType(TextField).at(index)).controller!;

    testWidgets('login starts empty on a fresh install', (tester) async {
      await pumpLogin(tester);
      expect(field(tester, 0).text, isEmpty);
      expect(field(tester, 1).text, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a password saved by an older version is never prefilled', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefKeyRememberMe: true,
        AppConstants.prefKeySavedEmail: 'a@b.com',
        AppConstants.prefKeySavedPassword: 'secret1',
      });
      await pumpLogin(tester);
      expect(field(tester, 0).text, 'a@b.com');
      expect(field(tester, 1).text, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('remember me keeps the password only in secure storage', (
      tester,
    ) async {
      await pumpLogin(tester);
      await tester.enterText(find.byType(TextField).at(0), 'a@b.com');
      await tester.enterText(find.byType(TextField).at(1), 'secret1');
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('Sign In'));
      await flush(tester);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.prefKeySavedEmail), 'a@b.com');
      expect(
        prefs.getKeys().map(prefs.get).where((v) => v == 'secret1'),
        isEmpty,
      );
      expect(
        await const FlutterSecureStorage().read(
          key: AppConstants.secureKeySavedPassword,
        ),
        'secret1',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a remembered password is prefilled but cannot be revealed', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefKeyRememberMe: true,
        AppConstants.prefKeySavedEmail: 'a@b.com',
      });
      FlutterSecureStorage.setMockInitialValues({
        AppConstants.secureKeySavedPassword: 'secret1',
      });
      await pumpLogin(tester);
      expect(field(tester, 1).text, 'secret1');

      await tester.tap(find.byIcon(Icons.visibility_off));
      await tester.pump();
      expect(field(tester, 1).text, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a password left by a previous install is deleted', (
      tester,
    ) async {
      FlutterSecureStorage.setMockInitialValues({
        AppConstants.secureKeySavedPassword: 'secret1',
      });
      await pumpLogin(tester);
      expect(field(tester, 1).text, isEmpty);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('resending an OTP keeps one screen and uses the new id', (
      tester,
    ) async {
      repo.phone = AuthResult(
        user: _user(method: 'phone', phone: _phone),
        isNewUser: true,
      );
      await pumpLogin(tester);
      bloc.add(const SendPhoneOtpEvent(phoneNumber: _phone));
      await flush(tester);
      bloc.add(const SendPhoneOtpEvent(phoneNumber: _phone));
      await flush(tester);

      expect(
        find.byType(OtpVerificationScreen, skipOffstage: false),
        findsOneWidget,
      );

      for (var i = 0; i < 6; i++) {
        await tester.enterText(find.byType(TextField).at(i), '${i + 1}');
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.tap(find.text('Verify OTP'));
      await flush(tester);

      expect(repo.verifiedWith, ['id-2']);
      expect(
        find.byType(CompleteProfileScreen, skipOffstage: false),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Google sign-up opens complete profile exactly once', (
      tester,
    ) async {
      repo.google = AuthResult(user: _user(name: 'Asha'), isNewUser: true);
      await pumpLogin(tester);
      nav.currentState!.pushNamed(AppRoutes.signup);
      await flush(tester);
      bloc.add(const SignInWithGoogleEvent());
      await flush(tester);

      expect(
        find.byType(CompleteProfileScreen, skipOffstage: false),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
