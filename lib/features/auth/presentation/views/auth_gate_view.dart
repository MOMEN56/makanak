import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_state.dart';
import 'package:makanak/features/auth/presentation/views/widgets/auth_gate_view_body.dart';

class AuthGateView extends StatefulWidget {
  const AuthGateView({super.key});

  static const String routeName = '/';

  @override
  State<AuthGateView> createState() => _AuthGateViewState();
}

class _AuthGateViewState extends State<AuthGateView> {
  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthCubit>();
    if (auth.state is AuthAuthenticated && auth.authenticatedUserId == null) {
      auth.retrySession();
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: AuthGateViewBody());
  }
}
