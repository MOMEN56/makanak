import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:makanak/core/deep_linking/deep_link_navigator.dart';
import 'package:makanak/core/deep_linking/deep_link_service.dart';
import 'package:makanak/core/deep_linking/install_referrer_service.dart';
import 'package:makanak/core/routing/app_router.dart';
import 'package:makanak/core/services/service_locator.dart';
import 'package:makanak/core/services/services.dart';
import 'package:makanak/core/utils/app_colors.dart';
import 'package:makanak/core/utils/app_navigator_key.dart';
import 'package:makanak/core/utils/app_route_tracker.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/app_remote_config/domain/entities/app_access_result.dart';
import 'package:makanak/features/app_remote_config/presentation/manager/app_remote_config_cubit/app_remote_config_state.dart';
import 'package:makanak/features/app_remote_config/presentation/manager/app_remote_config_cubit/app_remote_config_cubit.dart';
import 'package:makanak/features/app_remote_config/presentation/views/app_remote_config_gate_view.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_state.dart';
import 'package:makanak/features/auth/presentation/views/auth_gate_view.dart';
import 'package:makanak/shared/views/release_error_view.dart';
import 'package:makanak/shared/widgets/app_system_ui_wrapper.dart';

class MakanakApp extends StatefulWidget {
  const MakanakApp({super.key});

  @override
  State<MakanakApp> createState() => _MakanakAppState();
}

class _MakanakAppState extends State<MakanakApp> with WidgetsBindingObserver {
  late final AuthCubit _authCubit;
  late final DeepLinkNavigator _links;
  late final PushNotificationService _push;
  bool _hadAuthenticatedSession = false;
  late final AppRemoteConfigCubit _appRemoteConfigCubit;
  late final DeepLinkService _deepLinkService;
  late final InstallReferrerService _installReferrerService;
  late final ErrorWidgetBuilder _previousErrorWidgetBuilder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authCubit = getIt<AuthCubit>();
    _links = getIt<DeepLinkNavigator>();
    _push = getIt<PushNotificationService>();
    _previousErrorWidgetBuilder = ErrorWidget.builder;
    _configureReleaseErrorWidget();
    _deepLinkService = getIt<DeepLinkService>();
    _installReferrerService = getIt<InstallReferrerService>();
    _appRemoteConfigCubit = getIt<AppRemoteConfigCubit>();
    unawaited(_appRemoteConfigCubit.checkAccessOnce());
    unawaited(_deepLinkService.initialize());
    unawaited(_installReferrerService.initialize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resetNavigation();
    unawaited(_deepLinkService.dispose());
    _restoreErrorWidgetBuilder();
    _appRemoteConfigCubit.close();
    super.dispose();
  }

  void _configureReleaseErrorWidget() {
    if (!kReleaseMode) return;

    ErrorWidget.builder =
        (details) => ReleaseErrorView(onReturnHome: _returnToHome);
  }

  void _restoreErrorWidgetBuilder() {
    if (!kReleaseMode) return;
    ErrorWidget.builder = _previousErrorWidgetBuilder;
  }

  void _returnToHome() {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return;

    appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  bool get _accessAllowed {
    final config = _appRemoteConfigCubit.state;
    return config is AppRemoteConfigResolved &&
        config.result.status == AppAccessStatus.allowed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_authCubit.state is AuthAuthenticated &&
        _authCubit.authenticatedUserId == null) {
      unawaited(_authCubit.retrySession());
    } else {
      unawaited(_enableNavigation());
    }
  }

  void _resetNavigation() {
    _links.resetNavigationReadiness();
    _push.resetNavigationReadiness();
  }

  Future<void> _enableNavigation() async {
    if (!_accessAllowed || _authCubit.authenticatedUserId == null) return;
    await WidgetsBinding.instance.endOfFrame;
    String? currentUser() =>
        mounted && _accessAllowed && appNavigatorKey.currentState != null
            ? _authCubit.authenticatedUserId
            : null;

    final user = currentUser();
    if (user == null) return;
    await _links.openPendingAfterLogin(currentUser);
    if (currentUser() == user) await _push.markNavigationReady();
  }

  void _handleAuthState(BuildContext context, AuthState state) {
    if (state != _authCubit.state) return;
    if (state is! AuthAuthenticated) _resetNavigation();
    if (state is AuthLoading) return;

    final signedIn = state is AuthAuthenticated;
    if (!signedIn && _hadAuthenticatedSession) {
      unawaited(resetAuthenticatedSessionState());
    }
    final returnToGate =
        signedIn || _hadAuthenticatedSession || state is AuthCheckFailed;
    _hadAuthenticatedSession = signedIn;
    if (returnToGate) {
      appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
        AuthGateView.routeName,
        (route) => false,
      );
    }
    if (signedIn) unawaited(_enableNavigation());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthCubit>(
      create: (_) => _authCubit..initialize(),
      child: MultiBlocListener(
        listeners: [
          BlocListener<AuthCubit, AuthState>(listener: _handleAuthState),
          BlocListener<AppRemoteConfigCubit, AppRemoteConfigState>(
            bloc: _appRemoteConfigCubit,
            listener: (_, state) {
              if (_accessAllowed) {
                unawaited(_enableNavigation());
              } else {
                _resetNavigation();
              }
            },
          ),
        ],
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          navigatorObservers: [appRouteObserver],
          title: AppStrings.appTitle,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Cairo',
            primaryColor: AppColors.primaryColor,
            progressIndicatorTheme: const ProgressIndicatorThemeData(
              color: AppColors.primaryColor,
            ),
            scaffoldBackgroundColor: AppColors.greyBackground,
          ),
          builder: (context, child) {
            final gatedChild = BlocProvider.value(
              value: _appRemoteConfigCubit,
              child: AppRemoteConfigGateView(
                child: child ?? const SizedBox.shrink(),
              ),
            );

            return AppSystemUiWrapper(child: gatedChild);
          },
          initialRoute: AuthGateView.routeName,
          onGenerateRoute: onGenerateRoute,
        ),
      ),
    );
  }
}
