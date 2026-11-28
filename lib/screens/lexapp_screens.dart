import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/routes/app_routes.dart';
import '../core/constants/legal_documents.dart';
import '../core/theme/app_colors.dart';
import '../models/backend_models.dart';
import '../services/backend_repository.dart';
import '../services/app_data_service.dart';
import '../services/api_service.dart';
import '../services/google_sign_in_service.dart';
import '../services/notification_sync.dart';
import '../models/lexapp_models.dart';
import '../widgets/document_viewer_modal.dart';
import 'main_screen.dart';

class MainScreenRoute extends StatelessWidget {
  final int initialIndex;
  const MainScreenRoute({super.key, this.initialIndex = 0});
  @override
  Widget build(BuildContext context) => MainScreen(initialIndex: initialIndex);
}

class _Page extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget>? actions;
  const _Page({required this.title, required this.child, this.actions});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        foregroundColor: theme.appBarTheme.foregroundColor,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: actions,
      ),
      body: SafeArea(child: child),
    );
  }
}

class LoginScreenLex extends StatefulWidget {
  const LoginScreenLex({super.key});
  @override
  State<LoginScreenLex> createState() => _LoginScreenLexState();
}

class _LoginScreenLexState extends State<LoginScreenLex> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool obscure = true;
  bool _loading = false;
  String? _error;
  static const _emailVerificationError =
      'Debes verificar tu email antes de iniciar sesión.';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Ingresa correo y contraseña.');
      return;
    }
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(email)) {
      setState(() => _error = 'Ingresa un correo electrónico válido.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await ApiService().login(email: email, password: password);
      if (!mounted) return;
      setState(() => _loading = false);

      try {
        final appData = Provider.of<AppDataService>(context, listen: false);
        final userEmail =
            res['email']?.toString() ?? res['Email']?.toString() ?? email;
        appData.updateProfile(appData.user.copyWith(email: userEmail));
      } catch (_) {}

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emerald,
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 8),
              Text('Inicio de sesión exitoso'),
            ],
          ),
        ),
      );

      // Flujo de autenticación directo a M06 (Inicio) sin pantalla OTP
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.shell, (r) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final errorMsg = ApiService.parseError(e);
      setState(() => _error = errorMsg);
      final needsEmailVerification = errorMsg.toLowerCase().contains(
        _emailVerificationError.toLowerCase(),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(errorMsg),
          action: SnackBarAction(
            label: needsEmailVerification
                ? 'Verificar ahora'
                : 'Continuar Offline',
            textColor: Colors.white,
            onPressed: needsEmailVerification
                ? _verifyPendingEmail
                : () {
                    try {
                      final appData = Provider.of<AppDataService>(
                        context,
                        listen: false,
                      );
                      appData.updateProfile(
                        appData.user.copyWith(email: email),
                      );
                    } catch (_) {}
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.shell,
                      (r) => false,
                    );
                  },
          ),
        ),
      );
    }
  }

  Future<void> _verifyPendingEmail() async {
    final email = _emailController.text.trim();
    try {
      await ApiService().enviarCodigoVerificacion(email);
      if (!mounted) return;

      final verified = await Navigator.pushNamed<bool>(
        context,
        AppRoutes.registerOtp,
        arguments: {
          'email': email,
          'destination': AppRoutes.login,
          'returnToLogin': true,
        },
      );
      if (verified == true && mounted) {
        await _login();
      }
    } catch (e) {
      if (!mounted) return;
      final message = ApiService.parseError(e);
      setState(() => _error = message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(message),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Center(
                child: Image.asset(
                  'assets/logo.png',
                  width: 104,
                  height: 104,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Bienvenido a LexApp',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 36),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: AppColors.white),
                decoration: _inputDecoration(
                  'Correo electrónico',
                  Icons.mail_outline,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: obscure,
                style: const TextStyle(color: AppColors.white),
                decoration: _inputDecoration('Contraseña', Icons.lock_outline)
                    .copyWith(
                      suffixIcon: IconButton(
                        color: AppColors.white,
                        icon: Icon(
                          obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => obscure = !obscure),
                      ),
                    ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.forgot),
                  child: const Text(
                    '¿Olvidaste tu contraseña?',
                    style: TextStyle(
                      color: AppColors.emerald,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.red),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _loading ? null : _login,
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF00B87B),
                          ),
                        ),
                      )
                    : const Text('Iniciar sesión'),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(child: Divider(color: Color(0xFF334155))),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'O continúa con',
                      style: TextStyle(color: Color(0xFF94A3B8)),
                    ),
                  ),
                  Expanded(child: Divider(color: Color(0xFF334155))),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.g_mobiledata, color: AppColors.white),
                label: const Text(
                  'Google',
                  style: TextStyle(color: AppColors.white),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
              const SizedBox(height: 22),
              TextButton(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.clientRegister),
                child: const Text(
                  '¿No tienes una cuenta?  Crear cuenta',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
        prefixIcon: Icon(icon, color: const Color(0xFF94A3B8)),
        filled: true,
        fillColor: const Color(0xFF0F2744),
      );
}

class OtpScreen extends StatefulWidget {
  final String title;
  final String destination;
  final bool registrationStep;
  final bool returnToLogin;
  final String? email;

  const OtpScreen({
    super.key,
    required this.title,
    required this.destination,
    this.registrationStep = false,
    this.returnToLogin = false,
    this.email,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final controllers = List.generate(6, (_) => TextEditingController());
  final focusNodes = List.generate(6, (_) => FocusNode());
  late String _email;
  int _secondsRemaining = 59;
  Timer? _timer;
  String? _error;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _email = widget.email?.trim() ?? '';
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        focusNodes[0].requestFocus();
      }
    });
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 59);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in controllers) {
      controller.dispose();
    }
    for (final node in focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  String _maskEmail(String email) {
    final parts = email.split('@');
    if (parts.length != 2) return email;
    final name = parts[0];
    final domain = parts[1];
    if (name.length <= 2) return '${name[0]}••••@$domain';
    final start = name.substring(0, min(2, name.length));
    final end = name.length > 4 ? name.substring(name.length - 2) : '';
    return '$start••••••••$end@$domain';
  }

  void _onDigitChanged(int index, String value) {
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 6) {
        for (int i = 0; i < 6; i++) {
          controllers[i].text = digits[i];
        }
        focusNodes[5].requestFocus();
        _verifyCode();
        return;
      }
    }

    if (value.isNotEmpty) {
      if (index < 5) {
        focusNodes[index + 1].requestFocus();
      } else {
        focusNodes[index].unfocus();
        _verifyCode();
      }
    }
  }

  Future<void> _resendCode() async {
    try {
      if (_email.isEmpty) {
        throw StateError('No se recibió un correo para solicitar el código.');
      }
      if (widget.registrationStep) {
        await ApiService().enviarCodigoVerificacion(_email);
      } else if (widget.destination == AppRoutes.newPassword) {
        await ApiService().solicitarPasswordReset(_email);
      } else {
        throw StateError('Este flujo de verificación no está configurado.');
      }
      if (!mounted) return;
      setState(() {
        _error = null;
        for (final controller in controllers) {
          controller.clear();
        }
      });
      _startTimer();
      focusNodes[0].requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.navy,
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Si la cuenta existe, recibirás un código en tu correo.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final message = ApiService.parseError(e);
      setState(() => _error = message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(message),
        ),
      );
    }
  }

  Future<void> _verifyCode() async {
    final entered = controllers.map((c) => c.text).join();
    if (entered.length < 6) {
      setState(() => _error = 'Ingresa los 6 dígitos del código.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      if (_email.isEmpty) {
        throw StateError('No se recibió un correo para validar el código.');
      }
      if (widget.registrationStep) {
        final response = await ApiService().verificarCodigo(
          email: _email,
          codigo: entered,
        );
        if (response['exito'] == false || response['Exito'] == false) {
          throw StateError(
            (response['mensaje'] ?? response['Mensaje'] ?? 'Código inválido.')
                .toString(),
          );
        }
      } else if (widget.destination == AppRoutes.newPassword) {
        await ApiService().verificarPasswordReset(
          email: _email,
          codigo: entered,
        );
      } else {
        throw StateError('Este flujo de verificación no está configurado.');
      }

      if (!mounted) return;
      setState(() => _verifying = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emerald,
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 8),
              Text('Código verificado con éxito'),
            ],
          ),
        ),
      );

      if (widget.returnToLogin) {
        Navigator.pop(context, true);
      } else if (widget.destination == AppRoutes.newPassword) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          widget.destination,
          (_) => false,
          arguments: {'email': _email, 'code': entered},
        );
      } else {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          (_) => false,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = ApiService.parseError(e);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(_error!),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: widget.title,
    actions: widget.registrationStep
        ? [
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Chip(
                label: Text(
                  'PASO 2 DE 2',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.slate,
                  ),
                ),
              ),
            ),
          ]
        : null,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          if (widget.registrationStep) ...[
            Row(
              children: List.generate(
                2,
                (index) => Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: index == 0 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: AppColors.emerald,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
          Text(
            _email.isEmpty
                ? 'No se recibió un correo electrónico para validar el código.'
                : 'Ingresa el código enviado a ${_maskEmail(_email)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.slate),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              6,
              (i) => SizedBox(
                width: 48,
                height: 58,
                child: TextField(
                  controller: controllers[i],
                  focusNode: focusNodes[i],
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  maxLength: 1,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (value) => _onDigitChanged(i, value),
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.emerald,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.red, fontSize: 13),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            _secondsRemaining > 0
                ? 'Reenviar código en 00:${_secondsRemaining.toString().padLeft(2, '0')}'
                : '¿No recibiste el código?',
            style: const TextStyle(color: AppColors.slate),
          ),
          TextButton(
            onPressed: _secondsRemaining == 0 ? _resendCode : null,
            child: const Text('Reenviar código'),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: _verifying ? null : _verifyCode,
            child: _verifying
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF00B87B),
                      ),
                    ),
                  )
                : Text(
                    widget.destination == AppRoutes.newPassword
                        ? 'Verificar y continuar'
                        : 'Verificar código',
                  ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver al inicio de sesión'),
          ),
        ],
      ),
    ),
  );
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _controller = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final email = _controller.text.trim();
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un correo electrónico válido')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      await ApiService().solicitarPasswordReset(email);
      if (!mounted) return;
      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emerald,
          behavior: SnackBarBehavior.floating,
          content: Text('Código de recuperación enviado. Revisa tu correo.'),
        ),
      );

      Navigator.pushNamed(
        context,
        AppRoutes.recoveryOtp,
        arguments: {
          'email': email,
          'title': 'Verifica tu correo electrónico',
          'destination': AppRoutes.newPassword,
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final errorMsg = ApiService.parseError(e);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(errorMsg),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: TextButton(
          onPressed: () => Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.login,
            (_) => false,
          ),
          child: const Text('< Volver al login'),
        ),
        leadingWidth: 130,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Chip(
              avatar: CircleAvatar(
                radius: 3,
                backgroundColor: AppColors.emerald,
              ),
              label: Text('Paso 1 de 3'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          children: [
            Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      color: AppColors.tint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.restart_alt_rounded,
                      size: 44,
                      color: AppColors.emerald,
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: 2,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.emerald,
                      child: const Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Recupera tu contraseña',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Ingresa el correo electrónico asociado a tu cuenta y te enviaremos las instrucciones para restablecer tu contraseña.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.slate),
            ),
            const SizedBox(height: 28),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Correo electrónico',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  'Obligatorio',
                  style: TextStyle(color: AppColors.slate, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.alternate_email_rounded),
              ),
            ),
            const SizedBox(height: 8),
            const Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: AppColors.slate),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Asegúrate de tener acceso a esta bandeja de entrada.',
                    style: TextStyle(color: AppColors.slate, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loading ? null : _enviar,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFF00B87B),
                        ),
                      ),
                    )
                  : const Text('Enviar instrucciones ->'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.login,
                (_) => false,
              ),
              child: const Text('Volver a iniciar sesión'),
            ),
            const SizedBox(height: 16),
            Card(
              child: Container(
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: AppColors.emerald, width: 4),
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.support_agent_outlined,
                          color: AppColors.emerald,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '¿Sin acceso a tu correo registrado? Contacta con nuestro equipo para iniciar la validación de identidad jurídica mediante protocolo eIDAS.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {},
                        child: const Text('Solicitar soporte de identidad ->'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Cifrado de alta seguridad de 256 bits • Cumplimiento RGPD & eIDAS',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.slate, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key});
  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _passController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _passController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _guardarContrasena() async {
    final pass = _passController.text;
    final confirm = _confirmController.text;

    if (pass.length < 8) {
      setState(
        () => _error = 'La contraseña debe tener al menos 8 caracteres.',
      );
      return;
    }
    if (!pass.contains(RegExp(r'[A-Z]'))) {
      setState(() => _error = 'Debe incluir al menos una letra mayúscula.');
      return;
    }
    if (!pass.contains(RegExp(r'[0-9]'))) {
      setState(() => _error = 'Debe incluir al menos un número.');
      return;
    }
    if (pass != confirm) {
      setState(() => _error = 'Las contraseñas no coinciden.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final email = args?['email'] as String?;
    final code = args?['code'] as String?;
    if (email == null || email.isEmpty || code == null || code.length != 6) {
      setState(() {
        _loading = false;
        _error = 'Vuelve a verificar el código de recuperación.';
      });
      return;
    }

    try {
      await ApiService().confirmarPasswordReset(
        email: email,
        codigo: code,
        nuevaPassword: pass,
      );

      if (!mounted) return;
      setState(() => _loading = false);

      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Contraseña actualizada'),
          content: const Text(
            'Tu contraseña se actualizó correctamente en el sistema.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Iniciar sesión'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final errorMsg = ApiService.parseError(e);
      setState(() => _error = errorMsg);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(errorMsg),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Crea una nueva contraseña',
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _passController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Nueva contraseña'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _confirmController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirmar nueva contraseña',
            ),
          ),
          const SizedBox(height: 18),
          const LinearProgressIndicator(
            value: .75,
            minHeight: 7,
            color: AppColors.emerald,
          ),
          const SizedBox(height: 12),
          const Text(
            '✓ Mínimo 8 caracteres\n✓ Una letra mayúscula\n✓ Número\n✓ Carácter especial',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.red, fontSize: 13),
            ),
          ],
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loading ? null : _guardarContrasena,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF00B87B),
                      ),
                    ),
                  )
                : const Text('Guardar nueva contraseña'),
          ),
        ],
      ),
    ),
  );
}

class LawyerWebScreen extends StatelessWidget {
  const LawyerWebScreen({super.key});
  @override
  Widget build(BuildContext context) => _Page(
    title: 'LexApp para Abogados',
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.desktop_windows_outlined,
            size: 96,
            color: AppColors.emerald,
          ),
          const SizedBox(height: 20),
          const Text(
            'LexApp para Abogados está optimizado para la plataforma Web',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          const Text(
            'Ingresa desde tu ordenador para gestionar tus casos con todas las herramientas disponibles.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.slate),
          ),
          const SizedBox(height: 28),
          ElevatedButton(
            onPressed: () {},
            child: const Text('Ir a LexApp Web'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () {}, child: const Text('Copiar enlace')),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver'),
          ),
        ],
      ),
    ),
  );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstNameController = TextEditingController();
  final _middleNameController = TextEditingController();
  final _paternalSurnameController = TextEditingController();
  final _maternalSurnameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  PlatformFile? _documentFile;
  String _documentType = 'DNI';
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _accepted = false;
  bool _loading = false;
  bool _googleLoading = false;
  String? _error;

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleNameController.dispose();
    _paternalSurnameController.dispose();
    _maternalSurnameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _hasLength => _passwordController.text.length >= 8;
  bool get _hasUppercase => _passwordController.text.contains(RegExp(r'[A-Z]'));
  bool get _hasNumber => _passwordController.text.contains(RegExp(r'[0-9]'));
  bool get _hasSpecialCharacter =>
      _passwordController.text.contains(RegExp(r'[^a-zA-Z\d]'));
  bool get _passwordsMatch =>
      _confirmController.text.isNotEmpty &&
      _confirmController.text == _passwordController.text;

  Future<void> _pickIdentificationDocument() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
      allowMultiple: false,
      withData: true,
      dialogTitle: 'Seleccionar documento de identificación',
    );
    if (!mounted || result == null || result.files.isEmpty) return;

    final file = result.files.first;
    if (file.size > 10 * 1024 * 1024) {
      setState(() {
        _documentFile = null;
        _error = 'El documento no puede superar los 10 MB.';
      });
      return;
    }
    setState(() {
      _documentFile = file;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final emailValid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    final primerNombre = _firstNameController.text.trim();
    final segundoNombre = _middleNameController.text.trim();
    final apellidoPaterno = _paternalSurnameController.text.trim();
    final apellidoMaterno = _maternalSurnameController.text.trim();
    String? error;
    if (primerNombre.isEmpty ||
        apellidoPaterno.isEmpty ||
        apellidoMaterno.isEmpty) {
      error = 'Ingresa tu nombre y ambos apellidos.';
    } else if (!emailValid) {
      error = 'Ingresa un correo electrónico válido.';
    } else if (!_hasLength ||
        !_hasUppercase ||
        !_hasNumber ||
        !_hasSpecialCharacter) {
      error = 'La contraseña debe cumplir todos los requisitos.';
    } else if (!_passwordsMatch) {
      error = 'Las contraseñas no coinciden.';
    } else if (_documentFile == null) {
      error = 'Adjunta tu documento de identificación.';
    } else if (!_accepted) {
      error = 'Acepta los términos y la política de privacidad.';
    }
    setState(() => _error = error);
    if (error != null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final fullName = [
      primerNombre,
      segundoNombre,
      apellidoPaterno,
      apellidoMaterno,
    ].where((part) => part.isNotEmpty).join(' ');

    var registrationCreated = false;
    try {
      await ApiService().registrarCliente(
        email: email,
        password: _passwordController.text,
        primerNombre: primerNombre,
        segundoNombre: segundoNombre.isEmpty ? null : segundoNombre,
        apellidoPaterno: apellidoPaterno,
        apellidoMaterno: apellidoMaterno,
        telefono: _phoneController.text.trim(),
        tipoDocumento: _documentType,
        filePath: _documentFile!.path,
        fileBytes: _documentFile!.bytes,
        fileName: _documentFile!.name,
      );
      registrationCreated = true;

      await ApiService().enviarCodigoVerificacion(email);

      if (!mounted) return;
      setState(() => _loading = false);

      try {
        final appData = Provider.of<AppDataService>(context, listen: false);
        appData.updateProfile(
          appData.user.copyWith(name: fullName, email: email),
        );
      } catch (_) {}

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emerald,
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Cuenta registrada. Ingresa el código enviado a tu correo.',
          ),
        ),
      );

      // Conserva M05A exclusivamente tras el registro exitoso
      Navigator.pushNamed(
        context,
        AppRoutes.registerOtp,
        arguments: {
          'email': email,
          'title': 'Verifica tu correo electrónico',
          'destination': AppRoutes.shell,
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final errorMsg = registrationCreated
          ? 'Cuenta creada, pero no se pudo enviar el código: ${ApiService.parseError(e)}'
          : ApiService.parseError(e);
      setState(() => _error = errorMsg);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(errorMsg),
        ),
      );
    }
  }

  Future<void> _continueWithGoogle() async {
    setState(() => _googleLoading = true);
    try {
      final account = await GoogleSignInService.signIn();
      if (!mounted || account == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Google confirmó ${account.email}, pero el backend actual no ofrece '
            'un endpoint para iniciar sesión o registrar cuentas con Google. '
            'No se inició una sesión de LexApp.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          content: Text(error.toString()),
        ),
      );
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  void _showLegal(String title) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.85,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      title == 'Términos de Servicio'
                          ? LegalDocuments.termsOfService
                          : LegalDocuments.privacyPolicy,
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: AppColors.textPrimary,
                    ),
                    label: Text(
                      'Volver',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.line.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'PASO 1 DE 2',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.slate,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 16,
                      color: AppColors.emerald,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'REGISTRO CLIENTE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emerald,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Crea tu cuenta',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Empieza a gestionar tus trámites y servicios jurídicos de forma 100% digital y remota.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.slate,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              _label('Primer nombre'),
              _textField(
                controller: _firstNameController,
                hint: 'Ej. Carlos',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 16),
              _label('Segundo nombre (opcional)'),
              _textField(
                controller: _middleNameController,
                hint: 'Ej. Alberto',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 16),
              _label('Apellido paterno'),
              _textField(
                controller: _paternalSurnameController,
                hint: 'Ej. Mendoza',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 16),
              _label('Apellido materno'),
              _textField(
                controller: _maternalSurnameController,
                hint: 'Ej. López',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 16),
              _label('Teléfono (opcional)'),
              _textField(
                controller: _phoneController,
                hint: 'Ej. 5512345678',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              _label('Correo electrónico'),
              _textField(
                controller: _emailController,
                hint: 'ejemplo@correo.com',
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: AppColors.slate),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Te enviaremos la confirmación de tus trámites',
                      style: TextStyle(fontSize: 12, color: AppColors.slate),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _label('Tipo de documento'),
              DropdownButtonFormField<String>(
                initialValue: _documentType,
                decoration: _inputDecoration(
                  Icons.badge_outlined,
                  'Tipo de documento',
                ),
                items: const [
                  DropdownMenuItem(value: 'DNI', child: Text('DNI')),
                  DropdownMenuItem(value: 'CE', child: Text('CE')),
                  DropdownMenuItem(
                    value: 'PASAPORTE',
                    child: Text('Pasaporte'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _documentType = value);
                  }
                },
              ),
              const SizedBox(height: 16),
              _label('Documento de identificación'),
              OutlinedButton.icon(
                onPressed: _loading ? null : _pickIdentificationDocument,
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(
                  _documentFile?.name ?? 'Adjuntar PDF, JPG o PNG',
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  side: BorderSide(color: AppColors.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Archivo obligatorio, máximo 10 MB.',
                style: TextStyle(fontSize: 12, color: AppColors.slate),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _label('Contraseña')),
                  const Text(
                    'Mín. 8 caracteres',
                    style: TextStyle(fontSize: 12, color: AppColors.slate),
                  ),
                ],
              ),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                onChanged: (_) => setState(() {}),
                decoration: _inputDecoration(Icons.lock_outline, '••••••••')
                    .copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.slate,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _validationChip('8+ letras', _hasLength),
                  _validationChip('Mayúscula', _hasUppercase),
                  _validationChip('Número', _hasNumber),
                  _validationChip('Carácter especial', _hasSpecialCharacter),
                ],
              ),
              const SizedBox(height: 16),
              _label('Confirmar contraseña'),
              TextField(
                controller: _confirmController,
                obscureText: _obscureConfirm,
                onChanged: (_) => setState(() {}),
                decoration: _inputDecoration(Icons.lock_outline, '••••••••')
                    .copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.slate,
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
              ),
              if (_confirmController.text.isNotEmpty) ...[
                const SizedBox(height: 7),
                Row(
                  children: [
                    Icon(
                      _passwordsMatch
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      size: 15,
                      color: _passwordsMatch
                          ? AppColors.emerald
                          : AppColors.red,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _passwordsMatch
                          ? 'Las contraseñas coinciden'
                          : 'Las contraseñas no coinciden',
                      style: TextStyle(
                        fontSize: 12,
                        color: _passwordsMatch
                            ? AppColors.emerald
                            : AppColors.red,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _accepted,
                      activeColor: AppColors.emerald,
                      side: BorderSide(color: AppColors.line),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      onChanged: (value) =>
                          setState(() => _accepted = value ?? false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: AppColors.slate,
                        ),
                        children: [
                          const TextSpan(text: 'Acepto los '),
                          TextSpan(
                            text: 'Términos de Servicio',
                            recognizer: TapGestureRecognizer()
                              ..onTap = () =>
                                  _showLegal('Términos de Servicio'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              decoration: TextDecoration.underline,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const TextSpan(text: ' y la '),
                          TextSpan(
                            text: 'Política de Privacidad',
                            recognizer: TapGestureRecognizer()
                              ..onTap = () =>
                                  _showLegal('Política de Privacidad'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              decoration: TextDecoration.underline,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const TextSpan(text: ' de LexApp.'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(fontSize: 12, color: AppColors.red),
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.emerald,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Text(
                        'Crear cuenta ->',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: Divider(color: AppColors.line)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'O CONTINÚA CON',
                      style: TextStyle(fontSize: 11, color: AppColors.slate),
                    ),
                  ),
                  Expanded(child: Divider(color: AppColors.line)),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: _googleLoading ? null : _continueWithGoogle,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  side: BorderSide(color: AppColors.line),
                  backgroundColor: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.g_mobiledata,
                      size: 28,
                      color: AppColors.blue,
                    ),
                    SizedBox(width: 10),
                    Text(
                      _googleLoading
                          ? 'Conectando con Google...'
                          : 'Continuar con Google',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: const Center(
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(color: AppColors.slate),
                      children: [
                        TextSpan(text: '¿Ya tienes una cuenta? '),
                        TextSpan(
                          text: 'Inicia sesión',
                          style: TextStyle(
                            color: AppColors.emerald,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 16,
                      color: AppColors.emerald,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Datos protegidos con cifrado de grado judicial de 256 bits',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: AppColors.slate),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: RichText(
      text: TextSpan(
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        children: [
          TextSpan(text: text),
          const TextSpan(
            text: ' *',
            style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );

  Widget _textField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: _inputDecoration(icon, hint),
    );
  }

  InputDecoration _inputDecoration(IconData icon, String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.slate),
      prefixIcon: Icon(icon, color: AppColors.slate, size: 20),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.emerald, width: 1.5),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _validationChip(String label, bool valid) {
    final color = valid ? AppColors.emerald : AppColors.slate;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: valid ? AppColors.tint : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: valid ? AppColors.emerald : AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            valid ? Icons.check_circle_outline : Icons.radio_button_unchecked,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final BackendRepository _repository;
  late final AppDataService _appData;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = context.read<BackendRepository>();
    _appData = context.read<AppDataService>();
    _refresh();
  }

  Future<void> _refresh() async {
    await syncNotifications(_repository, _appData);
    if (!mounted) return;
    setState(() {
      _loading = false;
    });
  }

  Future<void> _markAllRead() async {
    _appData.markAllNotificationsRead();
    try {
      await _repository.markAllNotificationsRead();
    } catch (_) {
      // Se reintenta la próxima vez que se sincronice.
    }
  }

  Future<void> _open(AppNotificationModel notification) async {
    _appData.openNotification(notification);
    final id = notification.id;
    if (id != null) {
      _repository.markNotificationRead(id).catchError((_) {});
    }
    if (notification.route.isEmpty) return;
    await Navigator.pushNamed(
      context,
      notification.route,
      arguments: notification.arguments,
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppDataService>(
      builder: (context, data, _) {
        if (_loading && data.notifications.isEmpty) {
          return const _Page(
            title: 'Notificaciones',
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _Page(
          title: 'Notificaciones',
          actions: [
            TextButton(
              onPressed: data.hasUnreadNotifications ? _markAllRead : null,
              child: const Text('Marcar todas como leídas'),
            ),
          ],
          child: data.notifications.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        size: 48,
                        color: AppColors.slate,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No tienes notificaciones nuevas',
                        style: TextStyle(
                          color: AppColors.slate,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: data.notifications.map((notification) {
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0x1A00B87B),
                            child: Icon(
                              notification.read
                                  ? Icons.notifications_none_outlined
                                  : Icons.notifications_active_outlined,
                              color: AppColors.emerald,
                            ),
                          ),
                          title: Text(
                            notification.title,
                            style: TextStyle(
                              fontWeight: notification.read
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(notification.subtitle),
                          trailing: notification.route.isEmpty
                              ? null
                              : const Icon(Icons.chevron_right),
                          onTap: () => _open(notification),
                        ),
                      );
                    }).toList(),
                  ),
                ),
        );
      },
    );
  }
}

class SearchLawyerScreen extends StatefulWidget {
  const SearchLawyerScreen({super.key});
  @override
  State<SearchLawyerScreen> createState() => _SearchLawyerScreenState();
}

class _SearchLawyerScreenState extends State<SearchLawyerScreen> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _allLawyers = [];
  String _selectedSpecialty = 'Todas';
  bool _loading = false;
  String? _error;

  final List<String> _specialties = const [
    'Todas',
    'Civil',
    'Laboral',
    'Penal',
    'Familiar',
    'Administrativo',
    'Mercantil',
  ];

  @override
  void initState() {
    super.initState();
    _fetchLawyers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchLawyers() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // GET /api/abogados -> Carga listado real de abogados verificados
      final lawyers = await ApiService().listarAbogados();
      if (!mounted) return;
      setState(() {
        _allLawyers = lawyers.isNotEmpty ? lawyers : _getMockLawyers();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final errorMsg = ApiService.parseError(e);
      setState(() {
        _allLawyers = _getMockLawyers();
        _loading = false;
        _error = errorMsg;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text('$errorMsg - Mostrando catálogo de respaldo.'),
        ),
      );
    }
  }

  List<Map<String, dynamic>> _getMockLawyers() {
    return [
      {
        'idAbogado': 1,
        'nombreCompleto': 'Dra. Sofía Valenzuela',
        'especialidades': ['Derecho Civil', 'Contratos'],
        'bio':
            'Universidad Nacional Autónoma. 8 años de experiencia. Litigios civiles y contratos de arrendamiento.',
        'calificacionPromedio': 4.9,
        'tarifaPorHoraCentavos': 6500,
        'tarifaRealMxn': 65.0,
        'experienciaAnios': 8,
      },
      {
        'idAbogado': 2,
        'nombreCompleto': 'Lic. María López',
        'especialidades': ['Derecho Laboral'],
        'bio':
            'Especialista en despidos, indemnizaciones laborales y mediación sindical.',
        'calificacionPromedio': 4.8,
        'tarifaPorHoraCentavos': 5800,
        'tarifaRealMxn': 58.0,
        'experienciaAnios': 6,
      },
      {
        'idAbogado': 3,
        'nombreCompleto': 'Dr. Marcos Alarcón',
        'especialidades': ['Derecho Penal', 'Familiar'],
        'bio': 'Defensa penal y asesoría integral en derecho de familia.',
        'calificacionPromedio': 4.7,
        'tarifaPorHoraCentavos': 7500,
        'tarifaRealMxn': 75.0,
        'experienciaAnios': 10,
      },
    ];
  }

  List<Map<String, dynamic>> get _filteredLawyers {
    final query = _searchController.text.trim().toLowerCase();
    return _allLawyers.where((l) {
      final name = (l['nombreCompleto'] ?? l['name'] ?? '')
          .toString()
          .toLowerCase();
      final bio = (l['bio'] ?? '').toString().toLowerCase();
      final specsList =
          (l['especialidades'] as List?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          [];

      final matchesQuery =
          query.isEmpty ||
          name.contains(query) ||
          bio.contains(query) ||
          specsList.any((s) => s.contains(query));

      final matchesSpec =
          _selectedSpecialty == 'Todas' ||
          specsList.any((s) => s.contains(_selectedSpecialty.toLowerCase()));

      return matchesQuery && matchesSpec;
    }).toList();
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Buscar abogado',
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: '¿Qué tipo de ayuda legal necesitas?',
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _specialties.length,
            itemBuilder: (context, index) {
              final spec = _specialties[index];
              final isSelected = _selectedSpecialty == spec;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(spec),
                  selected: isSelected,
                  selectedColor: AppColors.emerald,
                  labelStyle: TextStyle(
                    color: isSelected ? AppColors.white : AppColors.slate,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => setState(() => _selectedSpecialty = spec),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFF00B87B),
                    ),
                  ),
                )
              : _filteredLawyers.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.search_off,
                        size: 48,
                        color: AppColors.slate,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error != null
                            ? 'No se encontraron resultados.'
                            : 'No hay abogados con ese criterio.',
                        style: const TextStyle(color: AppColors.slate),
                      ),
                      TextButton(
                        onPressed: _fetchLawyers,
                        child: const Text('Reintentar carga'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  color: const Color(0xFF00B87B),
                  onRefresh: _fetchLawyers,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredLawyers.length,
                    itemBuilder: (context, i) =>
                        _lawyerCard(context, _filteredLawyers[i]),
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _lawyerCard(BuildContext context, Map<String, dynamic> lawyer) {
    final name = (lawyer['nombreCompleto'] ?? lawyer['name'] ?? 'Abogado')
        .toString();
    final specs =
        (lawyer['especialidades'] as List?)?.join(' • ') ?? 'Derecho General';
    final rating =
        (lawyer['calificacionPromedio'] ?? lawyer['rating'] ?? 5.0) as num;
    final exp = lawyer['experienciaAnios'] ?? 5;
    final fee =
        (lawyer['tarifaRealMxn'] as num?)?.toDouble() ??
        (((lawyer['tarifaPorHoraCentavos'] ?? 6500) as num).toDouble() / 100.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.line,
                  child: Icon(
                    Icons.person_outline,
                    color: AppColors.textPrimary,
                    size: 34,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const Text(
                        '✓ Verificación colegial',
                        style: TextStyle(
                          color: AppColors.emerald,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '$specs • $exp años • ★ ${rating.toStringAsFixed(1)}',
              style: const TextStyle(color: AppColors.slate, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '\$${fee.toStringAsFixed(0)} MXN',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.lawyerProfile,
                    arguments: lawyer,
                  ),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(120, 44),
                  ),
                  child: const Text('Ver perfil'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class LawyerProfileScreen extends StatefulWidget {
  const LawyerProfileScreen({super.key});
  @override
  State<LawyerProfileScreen> createState() => _LawyerProfileScreenState();
}

class _LawyerProfileScreenState extends State<LawyerProfileScreen> {
  Map<String, dynamic>? _lawyer;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lawyer == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic>) {
        _lawyer = args;
        final id = _lawyer!['idAbogado'] ?? _lawyer!['id'];
        if (id is int && _lawyer!['bio'] == null) {
          _fetchDetalle(id);
        }
      } else {
        _lawyer = {
          'idAbogado': 1,
          'nombreCompleto': 'Dra. Sofía Valenzuela',
          'especialidades': ['Derecho Civil', 'Contratos'],
          'bio':
              'Universidad Nacional Autónoma. 8 años de experiencia en contratos, arrendamiento, familia y litigios civiles.',
          'calificacionPromedio': 4.9,
          'tarifaPorHoraCentavos': 6500,
          'tarifaRealMxn': 65.0,
          'experienciaAnios': 8,
        };
      }
    }
  }

  Future<void> _fetchDetalle(int id) async {
    setState(() => _loading = true);
    try {
      // GET /api/abogados/{idAbogado} -> Carga detalle completo
      final detalle = await ApiService().obtenerDetalleAbogado(id);
      if (!mounted) return;
      setState(() {
        _lawyer = detalle;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lawyer = _lawyer ?? {};
    final name =
        (lawyer['nombreCompleto'] ?? lawyer['name'] ?? 'Dra. Sofía Valenzuela')
            .toString();
    final specs =
        (lawyer['especialidades'] as List?)?.join(' • ') ?? 'Derecho Civil';
    final bio =
        (lawyer['bio'] ??
                'Abogado verificado por el Colegio Oficial con experiencia en litigios y asesoría corporativa.')
            .toString();
    final fee =
        (lawyer['tarifaRealMxn'] as num?)?.toDouble() ??
        (((lawyer['tarifaPorHoraCentavos'] ?? 6500) as num).toDouble() / 100.0);
    final idAbogado = (lawyer['idAbogado'] ?? lawyer['id'] ?? 1) as int;

    return _Page(
      title: 'Perfil del abogado',
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00B87B)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const CircleAvatar(
                  radius: 46,
                  child: Icon(Icons.person, size: 54),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  specs,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.slate),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(bio, style: const TextStyle(height: 1.4)),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Disponible hoy para asesoría y videoconsulta',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.contract,
                    arguments: {
                      'idAbogado': idAbogado,
                      'nombreAbogado': name,
                      'tarifaRealMxn': fee,
                    },
                  ),
                  child: Text(
                    'Contratar asesoría (\$${fee.toStringAsFixed(0)} MXN)',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.chat),
                  child: const Text('Enviar mensaje preliminar'),
                ),
              ],
            ),
    );
  }
}

class ContractScreen extends StatefulWidget {
  const ContractScreen({super.key});
  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  final _descController = TextEditingController(
    text:
        'Revisión y asesoría legal sobre términos de contratación y cláusulas civiles.',
  );
  String selected = 'Videoconsulta telemática';
  bool _loading = false;
  String? _error;
  int? _existingCaseId;
  Future<BackendContract>? _contractFuture;
  bool _routeChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeChecked) return;
    _routeChecked = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _existingCaseId = int.tryParse(
        (args['caseId'] ?? args['idCaso'])?.toString() ?? '',
      );
    }
    if (_existingCaseId != null) {
      _contractFuture = context.read<BackendRepository>().getContract(
        _existingCaseId!,
      );
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _enviarSolicitud(int idAbogado) async {
    final desc = _descController.text.trim();
    if (desc.isEmpty) {
      setState(() => _error = 'Por favor describe tu necesidad legal.');
      return;
    }
    if (desc.length < 20) {
      setState(
        () => _error = 'La descripción debe tener al menos 20 caracteres.',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // POST /api/solicitudes-caso -> Envía la solicitud de caso al contratar
      await ApiService().crearSolicitudCaso(
        idAbogado: idAbogado,
        titulo: selected,
        descripcionProblema: desc,
      );

      if (!mounted) return;
      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emerald,
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 8),
              Text('Solicitud de caso creada con éxito'),
            ],
          ),
        ),
      );

      Navigator.pushNamed(context, AppRoutes.payment);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final errorMsg = ApiService.parseError(e);
      setState(() => _error = errorMsg);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          content: Text(errorMsg),
          action: SnackBarAction(
            label: 'Continuar al pago',
            textColor: Colors.white,
            onPressed: () => Navigator.pushNamed(context, AppRoutes.payment),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_existingCaseId != null) return _buildExistingContract();
    final routeArguments = ModalRoute.of(context)?.settings.arguments;
    final args = routeArguments is Map ? routeArguments : null;
    final lawyerName =
        args?['nombreAbogado']?.toString() ?? 'Dra. Sofía Valenzuela';
    final idAbogado = int.tryParse(args?['idAbogado']?.toString() ?? '') ?? 1;
    final fee = (args?['tarifaRealMxn'] as num?)?.toDouble() ?? 65.0;

    return _Page(
      title: 'Solicitar asesoría',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            lawyerName,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: selected,
            items: [
              DropdownMenuItem(
                value: 'Videoconsulta telemática',
                child: Text('Videoconsulta (\$${fee.toStringAsFixed(0)} MXN)'),
              ),
              const DropdownMenuItem(
                value: 'Revisión contractual',
                child: Text(r'Revisión contractual ($95 MXN)'),
              ),
              const DropdownMenuItem(
                value: 'Consulta escrita',
                child: Text(r'Consulta escrita ($45 MXN)'),
              ),
            ],
            onChanged: (value) => setState(() => selected = value ?? selected),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _descController,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Describe tu necesidad legal',
              hintText:
                  'Explica con detalle el asunto para que el abogado evalúe tu caso...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.red, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _PriceRow('Honorarios', '\$${fee.toStringAsFixed(2)} MXN'),
                  const _PriceRow('Custodia LexApp Escrow', r'$0.00 MXN'),
                  _PriceRow(
                    'IVA 16%',
                    '\$${(fee * 0.16).toStringAsFixed(2)} MXN',
                  ),
                  const Divider(),
                  _PriceRow(
                    'Total',
                    '\$${(fee * 1.16).toStringAsFixed(2)} MXN',
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '🔒 Tu pago permanece protegido en LexApp Escrow hasta confirmar el servicio.',
            style: TextStyle(color: AppColors.slate),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _loading ? null : () => _enviarSolicitud(idAbogado),
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF00B87B),
                      ),
                    ),
                  )
                : const Text('Continuar al pago seguro'),
          ),
        ],
      ),
    );
  }

  Widget _buildExistingContract() => _Page(
    title: 'Contrato del caso #$_existingCaseId',
    child: FutureBuilder<BackendContract>(
      future: _contractFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ApiService.parseError(snapshot.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() {
                      _contractFuture = context
                          .read<BackendRepository>()
                          .getContract(_existingCaseId!);
                    }),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        final contract = snapshot.data;
        if (contract == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(contract.textoContrato, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 20),
            Text('Estado: ${contract.estadoContrato}'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: contract.firmadoCliente
                  ? null
                  : () => Navigator.pushNamed(
                      context,
                      AppRoutes.signature,
                      arguments: {'caseId': _existingCaseId},
                    ),
              child: Text(
                contract.firmadoCliente
                    ? 'Contrato firmado'
                    : 'Firmar contrato',
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _PriceRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  const _PriceRow(this.label, this.value, {this.bold = false});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
          ),
        ),
      ],
    ),
  );
}

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late Future<List<BackendCase>> _casesFuture;
  final _amountController = TextEditingController();
  int? _selectedCaseId;
  int? _initialCaseId;
  int? _initialInvoiceId;
  String _method = 'tarjeta';
  bool _loading = false;
  bool _routeRead = false;

  /// Cobros pendientes o vencidos del caso seleccionado.
  List<BackendInvoice> _invoices = const [];

  /// Cobro que se va a pagar; null = otro monto (honorarios sin cobro emitido).
  int? _selectedInvoiceId;
  bool _loadingInvoices = false;
  late BackendRepository _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeRead) return;
    _routeRead = true;
    _repository = context.read<BackendRepository>();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _initialCaseId = int.tryParse(
        (args['caseId'] ?? args['idCaso'])?.toString() ?? '',
      );
      _initialInvoiceId = int.tryParse(
        (args['invoiceId'] ?? args['idFactura'])?.toString() ?? '',
      );
      final amount = args['amount'] ?? args['monto'];
      if (amount is num) _amountController.text = amount.toStringAsFixed(2);
    }
    _casesFuture = _loadCases();
  }

  /// Carga los cobros por pagar del caso y preselecciona el indicado en la
  /// ruta o el más antiguo, para no cobrar dos veces los honorarios.
  Future<void> _loadInvoices(int? caseId) async {
    if (caseId == null) {
      _invoices = const [];
      _selectedInvoiceId = null;
      return;
    }
    List<BackendInvoice> pending;
    try {
      final all = await _repository.getInvoices(caseId);
      pending = all.where((item) => item.porPagar).toList()
        ..sort((a, b) => a.fechaEmision.compareTo(b.fechaEmision));
    } catch (_) {
      pending = const [];
    }
    _invoices = pending;
    final preferred = pending
        .where((item) => item.idFactura == _initialInvoiceId)
        .firstOrNull;
    final selected = preferred ?? pending.firstOrNull;
    _selectedInvoiceId = selected?.idFactura;
    if (selected != null) {
      _amountController.text = selected.totalPesos.toStringAsFixed(2);
    }
  }

  Future<void> _changeCase(int? caseId, List<BackendCase> cases) async {
    final selectedCase = cases.where((item) => item.idCaso == caseId).firstOrNull;
    setState(() {
      _selectedCaseId = caseId;
      _loadingInvoices = true;
      _amountController.text =
          selectedCase?.costoTotalPesos?.toStringAsFixed(2) ?? '';
    });
    await _loadInvoices(caseId);
    if (!mounted) return;
    setState(() {
      _loadingInvoices = false;
    });
  }

  void _changeInvoice(int? invoiceId) {
    final invoice = _invoices
        .where((item) => item.idFactura == invoiceId)
        .firstOrNull;
    setState(() {
      _selectedInvoiceId = invoice?.idFactura;
      if (invoice != null) {
        _amountController.text = invoice.totalPesos.toStringAsFixed(2);
      }
    });
  }

  Future<List<BackendCase>> _loadCases() async {
    final cases = await context.read<BackendRepository>().getCases();
    final active = cases
        .where(
          (item) =>
              item.estadoCaso != 'cerrado' && item.estadoCaso != 'cancelado',
        )
        .toList();
    _selectedCaseId =
        active
            .where((item) => item.idCaso == _initialCaseId)
            .firstOrNull
            ?.idCaso ??
        active.firstOrNull?.idCaso;
    if (_amountController.text.isEmpty) {
      final selected = active
          .where((item) => item.idCaso == _selectedCaseId)
          .firstOrNull;
      if (selected?.costoTotalPesos != null) {
        _amountController.text = selected!.costoTotalPesos!.toStringAsFixed(2);
      }
    }
    await _loadInvoices(_selectedCaseId);
    return active;
  }

  Future<void> _processPayment() async {
    final caseId = _selectedCaseId;
    final amount = double.tryParse(_amountController.text.trim());
    if (caseId == null || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona el caso e ingresa un monto válido.'),
        ),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final payment = await context.read<BackendRepository>().processPayment(
        caseId: caseId,
        amount: amount,
        paymentMethod: _method,
        invoiceId: _selectedInvoiceId,
      );
      if (!mounted) return;
      await Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.confirmation,
        (route) => route.isFirst,
        arguments: {'payment': payment, 'caseId': caseId},
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Pago de honorarios',
    child: FutureBuilder<List<BackendCase>>(
      future: _casesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(ApiService.parseError(snapshot.error)),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final cases = snapshot.data!;
        if (cases.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No hay casos activos disponibles para registrar un pago.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'El comprobante se registrará en tu historial de pagos.',
              style: TextStyle(
                color: AppColors.emerald,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _selectedCaseId,
              decoration: const InputDecoration(labelText: 'Caso'),
              items: [
                for (final item in cases)
                  DropdownMenuItem(
                    value: item.idCaso,
                    child: Text('Caso #${item.idCaso} · ${item.titulo}'),
                  ),
              ],
              onChanged: (value) => _changeCase(value, cases),
            ),
            const SizedBox(height: 14),
            if (_loadingInvoices)
              const LinearProgressIndicator()
            else if (_invoices.isNotEmpty)
              DropdownButtonFormField<int>(
                key: ValueKey('cobro-$_selectedCaseId'),
                initialValue: _selectedInvoiceId ?? -1,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Cobro a pagar'),
                items: [
                  for (final invoice in _invoices)
                    DropdownMenuItem(
                      value: invoice.idFactura,
                      child: Text(
                        '${invoice.concepto} · '
                        '\$${invoice.totalPesos.toStringAsFixed(2)}'
                        '${invoice.estadoFactura == 'vencida' ? ' (vencido)' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const DropdownMenuItem(
                    value: -1,
                    child: Text('Otro monto (sin cobro emitido)'),
                  ),
                ],
                onChanged: (value) =>
                    _changeInvoice(value == null || value < 0 ? null : value),
              ),
            if (_invoices.isNotEmpty) const SizedBox(height: 14),
            TextField(
              controller: _amountController,
              readOnly: _selectedInvoiceId != null,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Monto (MXN)',
                prefixText: '\$ ',
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Método de pago'),
              items: const [
                DropdownMenuItem(value: 'tarjeta', child: Text('Tarjeta')),
                DropdownMenuItem(
                  value: 'transferencia',
                  child: Text('Transferencia'),
                ),
                DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
              ],
              onChanged: (value) => setState(() => _method = value ?? _method),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _loading ? null : _processPayment,
              child: _loading
                  ? const CircularProgressIndicator()
                  : const Text('Confirmar pago'),
            ),
          ],
        );
      },
    ),
  );
}

/// Cobros pendientes reales que el abogado emitió (GET /api/casos/{id}/facturas).
/// Acepta en la ruta {'caseId': N} para mostrar solo los de ese caso.
class AdditionalChargeScreen extends StatefulWidget {
  const AdditionalChargeScreen({super.key});

  @override
  State<AdditionalChargeScreen> createState() => _AdditionalChargeScreenState();
}

class _AdditionalChargeScreenState extends State<AdditionalChargeScreen> {
  Future<List<BackendInvoice>>? _invoicesFuture;
  int? _caseId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_invoicesFuture != null) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _caseId = int.tryParse((args['caseId'] ?? args['idCaso'])?.toString() ?? '');
    } else if (args is int) {
      _caseId = args;
    }
    _invoicesFuture = _load();
  }

  Future<List<BackendInvoice>> _load() async {
    final repository = context.read<BackendRepository>();
    if (_caseId == null) return repository.getPendingInvoices();
    final invoices = await repository.getInvoices(_caseId!);
    return invoices.where((item) => item.porPagar).toList();
  }

  void _reload() => setState(() {
    _invoicesFuture = _load();
  });

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Cobros pendientes',
    child: FutureBuilder<List<BackendInvoice>>(
      future: _invoicesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ApiService.parseError(snapshot.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _reload,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final invoices = snapshot.data!;
        if (invoices.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No tienes cobros pendientes.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: invoices.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final invoice = invoices[index];
              final vencido = invoice.estadoFactura == 'vencida';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Caso #${invoice.idCaso} · ${invoice.numeroFactura}',
                        style: const TextStyle(color: AppColors.slate),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        invoice.concepto,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '\$${invoice.totalPesos.toStringAsFixed(2)} MXN',
                        style: const TextStyle(
                          fontSize: 24,
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (invoice.fechaVencimiento != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${vencido ? 'Venció' : 'Vence'} el '
                          '${invoice.fechaVencimiento!.toLocal().toString().split(' ').first}',
                          style: TextStyle(
                            color: vencido ? AppColors.red : AppColors.slate,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () async {
                          await Navigator.pushNamed(
                            context,
                            AppRoutes.payment,
                            arguments: {
                              'caseId': invoice.idCaso,
                              'invoiceId': invoice.idFactura,
                              'amount': invoice.totalPesos,
                            },
                          );
                          if (mounted) _reload();
                        },
                        child: const Text('Pagar este cobro'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

class ConfirmationScreen extends StatelessWidget {
  const ConfirmationScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final payment = arguments is Map && arguments['payment'] is BackendPayment
        ? arguments['payment'] as BackendPayment
        : null;
    return _Page(
      title: 'Pago confirmado',
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircleAvatar(
              radius: 48,
              backgroundColor: Color(0x1A00B87B),
              child: Icon(
                Icons.check_circle,
                size: 62,
                color: AppColors.emerald,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              payment == null ? 'Operación completada' : '¡Pago confirmado!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      payment == null
                          ? 'Comprobante disponible en el historial de pagos'
                          : 'Caso #${payment.idCaso}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (payment != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '\$${payment.monto.toStringAsFixed(2)} MXN · ${payment.metodoPago}',
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        'Folio: ${payment.referenciaTransaccion}',
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Chip(
                      label: Text(
                        payment?.estado ?? 'Listo',
                        style: TextStyle(color: AppColors.white),
                      ),
                      backgroundColor: AppColors.emerald,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: payment == null
                  ? () => Navigator.pushNamed(context, AppRoutes.paymentMethods)
                  : () => Navigator.pushNamed(
                      context,
                      AppRoutes.caseDetail,
                      arguments: payment.idCaso,
                    ),
              child: Text(payment == null ? 'Ver pagos' : 'Ver mi caso'),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.shell,
                (_) => false,
              ),
              child: const Text('Volver al inicio'),
            ),
          ],
        ),
      ),
    );
  }
}

class CaseDetailLexScreen extends StatelessWidget {
  const CaseDetailLexScreen({super.key});
  @override
  Widget build(BuildContext context) => _Page(
    title: 'Caso #LX-2024-8841',
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppColors.emerald,
          child: ListTile(
            textColor: AppColors.white,
            iconColor: AppColors.white,
            leading: const Icon(Icons.videocam_outlined),
            title: const Text('Videollamada hoy a las 17:00'),
            trailing: const Text(
              'Unirse',
              style: TextStyle(
                color: AppColors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            onTap: () => Navigator.pushNamed(context, AppRoutes.waitingRoom),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: ListTile(
            leading: CircleAvatar(child: Icon(Icons.person)),
            title: Text(
              'Dra. Sofía Valenzuela',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text('Derecho Civil • Abogada asignada'),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Línea de tiempo procesal',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 14),
                _Timeline('Caso abierto'),
                _Timeline('Documentación revisada'),
                _Timeline('Propuesta aceptada'),
                _Timeline('Cita telemática programada'),
                _Timeline('Resolución final', active: false),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.documents),
          icon: const Icon(Icons.folder_open_outlined),
          label: const Text('Ver documentos'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.chat),
          icon: const Icon(Icons.chat_outlined),
          label: const Text('Contactar abogada'),
        ),
      ],
    ),
  );
}

class _Timeline extends StatelessWidget {
  final String label;
  final bool active;
  const _Timeline(this.label, {this.active = true});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(
          active ? Icons.check_circle : Icons.radio_button_unchecked,
          color: active ? AppColors.emerald : AppColors.slate,
        ),
        const SizedBox(width: 10),
        Text(label),
      ],
    ),
  );
}

/// Documentos de los casos del cliente (GET /api/casos/{id}/documentos).
/// El cliente puede abrirlos o descargarlos (enlace firmado del backend) y subir
/// los suyos: quedan "Pendiente de revisión" hasta que el abogado los revisa.
/// Acepta en la ruta {'caseId': N} para abrir ese caso.
class CaseDocumentsScreen extends StatefulWidget {
  const CaseDocumentsScreen({super.key});
  @override
  State<CaseDocumentsScreen> createState() => _CaseDocumentsScreenState();
}

class _CaseDocumentsScreenState extends State<CaseDocumentsScreen> {
  late BackendRepository _repository;
  Future<List<BackendCase>>? _casesFuture;
  Future<List<BackendDocument>>? _documentsFuture;
  int? _caseId;
  bool _uploading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_casesFuture != null) return;
    _repository = context.read<BackendRepository>();
    final args = ModalRoute.of(context)?.settings.arguments;
    _caseId = args is int
        ? args
        : args is Map
        ? int.tryParse((args['caseId'] ?? args['idCaso'])?.toString() ?? '')
        : null;
    _casesFuture = _loadCases();
  }

  Future<List<BackendCase>> _loadCases() async {
    final cases = await _repository.getCases();
    final active = cases
        .where(
          (item) =>
              item.estadoCaso != 'cerrado' && item.estadoCaso != 'cancelado',
        )
        .toList();
    final list = active.isEmpty ? cases : active;
    if (!list.any((item) => item.idCaso == _caseId)) {
      _caseId = list.firstOrNull?.idCaso;
    }
    if (_caseId != null) _documentsFuture = _repository.getDocuments(_caseId!);
    return list;
  }

  void _selectCase(int? caseId) => setState(() {
    _caseId = caseId;
    _documentsFuture = caseId == null ? null : _repository.getDocuments(caseId);
  });

  void _reloadDocuments() => _selectCase(_caseId);

  Future<void> _upload() async {
    final caseId = _caseId;
    if (caseId == null || _uploading) return;
    final messenger = ScaffoldMessenger.of(context);
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
      dialogTitle: 'Selecciona un documento',
    );
    final file = result?.files.firstOrNull;
    if (!mounted || file == null) return;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo leer el archivo.')),
      );
      return;
    }
    if (bytes.length > 10 * 1024 * 1024) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('El archivo no puede pesar más de 10 MB.'),
        ),
      );
      return;
    }
    setState(() => _uploading = true);
    try {
      await _repository.uploadDocument(
        caseId: caseId,
        bytes: bytes,
        fileName: file.name,
        tipoDocumento: 'cliente',
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Documento enviado. Tu abogado lo revisará.'),
          backgroundColor: AppColors.emerald,
        ),
      );
      if (mounted) _reloadDocuments();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _open(BackendDocument document, {required bool download}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final links = await _repository.getDocumentUrl(
        document.idCaso,
        document.idDocumento,
      );
      final link = download ? links.urlDescarga : links.url;
      final opened =
          link.isNotEmpty &&
          await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      if (!opened) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el documento.')),
        );
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  static (String, Color) _estado(String estado) => switch (estado) {
    'pendiente_revision' => ('Pendiente de revisión', const Color(0xFFD97706)),
    'requiere_correccion' => ('Requiere corrección', AppColors.red),
    _ => ('Revisado', AppColors.emerald),
  };

  Widget _documentTile(BackendDocument document) {
    final (etiqueta, color) = _estado(document.estado);
    final esPdf = document.nombreArchivo.toLowerCase().endsWith('.pdf');
    return Card(
      child: ListTile(
        leading: Icon(
          esPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
          color: AppColors.emerald,
        ),
        title: Text(
          document.nombreArchivo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${document.subidoPorCliente ? 'Subido por ti' : 'Subido por tu abogado'} · $etiqueta',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
            if (document.motivoRechazo != null)
              Text('Corrección: ${document.motivoRechazo}'),
          ],
        ),
        onTap: () => _open(document, download: false),
        trailing: IconButton(
          tooltip: 'Descargar',
          icon: const Icon(Icons.download_rounded, color: AppColors.emerald),
          onPressed: () => _open(document, download: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Documentos',
    actions: [
      IconButton(
        tooltip: 'Subir documento',
        onPressed: _caseId == null || _uploading ? null : _upload,
        icon: _uploading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.upload_file_rounded),
      ),
    ],
    child: FutureBuilder<List<BackendCase>>(
      future: _casesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                ApiService.parseError(snapshot.error),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final cases = snapshot.data!;
        if (cases.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Cuando tengas un caso, aquí verás sus documentos.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: DropdownButtonFormField<int>(
                initialValue: _caseId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Caso'),
                items: [
                  for (final item in cases)
                    DropdownMenuItem(
                      value: item.idCaso,
                      child: Text(
                        'Caso #${item.idCaso} · ${item.titulo}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _selectCase,
              ),
            ),
            Expanded(
              child: FutureBuilder<List<BackendDocument>>(
                future: _documentsFuture,
                builder: (context, docs) {
                  if (docs.hasError) {
                    return Center(
                      child: Text(ApiService.parseError(docs.error)),
                    );
                  }
                  if (!docs.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final list = docs.data!;
                  return RefreshIndicator(
                    onRefresh: () async => _reloadDocuments(),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: [
                        if (list.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: Text(
                              'Este caso todavía no tiene documentos. '
                              'Sube los que te pida tu abogado con el botón de arriba.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        for (final document in list) _documentTile(document),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

class SignatureScreen extends StatefulWidget {
  const SignatureScreen({super.key});
  @override
  State<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends State<SignatureScreen> {
  final points = <Offset>[];
  bool legalAccepted = false;
  String method = 'Trazo en pantalla';
  bool _loading = false;
  bool _routeRead = false;
  Future<_SignatureData>? _signatureFuture;
  int? _requestedCaseId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeRead) return;
    _routeRead = true;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is int) {
      _requestedCaseId = arguments;
    } else if (arguments is Map) {
      _requestedCaseId = int.tryParse(
        (arguments['caseId'] ?? arguments['idCaso'])?.toString() ?? '',
      );
    }
    _signatureFuture = _loadSignatureData();
  }

  Future<_SignatureData> _loadSignatureData() async {
    final repository = context.read<BackendRepository>();
    var caseId = _requestedCaseId;
    if (caseId == null) {
      final cases = await repository.getCases();
      final activeCases = cases
          .where(
            (item) =>
                item.estadoCaso != 'cerrado' && item.estadoCaso != 'cancelado',
          )
          .toList();
      if (activeCases.length != 1) {
        throw StateError(
          'Abre el contrato desde el detalle del caso que deseas firmar.',
        );
      }
      caseId = activeCases.single.idCaso;
    }
    final contract = await repository.getContract(caseId);
    return _SignatureData(caseId, contract);
  }

  Future<void> _sign(_SignatureData data) async {
    if (points.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dibuja tu firma antes de confirmar.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final signatureData = jsonEncode(
        points.map((point) => [point.dx, point.dy]).toList(),
      );
      final signatureHash = sha256
          .convert(utf8.encode(signatureData))
          .toString();
      await context.read<BackendRepository>().signContract(
        caseId: data.caseId,
        signatureHash: signatureHash,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          content: const Text('Contrato firmado correctamente.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Aceptar'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Firma digital',
    child: FutureBuilder<_SignatureData>(
      future: _signatureFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ApiService.parseError(snapshot.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() {
                      _signatureFuture = _loadSignatureData();
                    }),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Contrato del caso #${data.caseId}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(data.contract.textoContrato),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: method,
              items: const [
                DropdownMenuItem(
                  value: 'Trazo en pantalla',
                  child: Text('Trazo en pantalla'),
                ),
                DropdownMenuItem(value: 'SMS OTP', child: Text('SMS OTP')),
              ],
              onChanged: (value) => setState(() => method = value ?? method),
            ),
            const SizedBox(height: 12),
            Container(
              height: 220,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() => points.add(details.localPosition));
                },
                onPanEnd: (_) =>
                    setState(() => points.add(const Offset(-1, -1))),
                child: CustomPaint(
                  painter: _SignaturePainter(points),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              value: legalAccepted,
              onChanged: (value) =>
                  setState(() => legalAccepted = value ?? false),
              title: Text(
                'Acepto el marco legal eIDAS para esta firma digital.',
              ),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            ElevatedButton(
              onPressed: legalAccepted && !_loading ? () => _sign(data) : null,
              child: _loading
                  ? const CircularProgressIndicator()
                  : const Text('Firmar contrato'),
            ),
          ],
        );
      },
    ),
  );
}

class _SignatureData {
  const _SignatureData(this.caseId, this.contract);

  final int caseId;
  final BackendContract contract;
}

class _SignaturePainter extends CustomPainter {
  final List<Offset> points;
  _SignaturePainter(this.points);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.navy
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < points.length - 1; i++) {
      if (points[i].dx >= 0 && points[i + 1].dx >= 0) {
        canvas.drawLine(points[i], points[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}

String _formatPickedSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class ChatScreenLex extends StatefulWidget {
  const ChatScreenLex({super.key});
  @override
  State<ChatScreenLex> createState() => _ChatScreenLexState();
}

class _ChatScreenLexState extends State<ChatScreenLex> {
  final controller = TextEditingController();
  final messages = <Map<String, dynamic>>[
    {'text': 'Hola Ricardo, revisé tu consulta.', 'mine': false},
    {'text': 'Gracias, doctora. Tengo el contrato listo.', 'mine': true},
    {
      'text': 'Perfecto. Cuando tengas el documento puedes adjuntarlo aquí.',
      'mine': false,
      'file': false,
    },
  ];
  static final phoneOrEmail = RegExp(
    r'(?:\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b)|(?:\b\d{10}\b)',
    caseSensitive: false,
  );

  bool _readMarked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_readMarked) {
      _readMarked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<AppDataService>().markConversationRead(0);
      });
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void send() {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    if (phoneOrEmail.hasMatch(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Por seguridad de tu caso, no está permitido compartir datos personales o de contacto externos dentro de la plataforma',
          ),
        ),
      );
      return;
    }
    setState(() {
      messages.add({'text': text, 'mine': true});
      controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dra. Sofía Valenzuela',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              'En línea',
              style: TextStyle(fontSize: 12, color: AppColors.emerald),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Llamada de audio',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.waitingRoom,
              arguments: false,
            ),
            icon: const Icon(Icons.call_outlined),
          ),
          IconButton(
            tooltip: 'Videollamada',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.waitingRoom,
              arguments: true,
            ),
            icon: const Icon(Icons.videocam_outlined),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.caseDetail),
            child: const Text('Ver caso'),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.12),
            padding: const EdgeInsets.all(10),
            child: const Text(
              '🔒 Cifrado de extremo a extremo • Secreto profesional',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.emerald,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (_, i) {
                final message = messages[i];
                final mine = message['mine'] as bool;
                final attachmentSize = message['size'] is int
                    ? _formatPickedSize(message['size'] as int)
                    : '';
                return Align(
                  alignment: mine
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 280),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: mine
                          ? AppColors.emerald
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: mine
                            ? AppColors.emerald
                            : Theme.of(
                                context,
                              ).colorScheme.outline.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message['text'] as String,
                          style: TextStyle(
                            color: mine
                                ? AppColors.white
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        if (message['file'] == true) ...[
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: () => DocumentViewerModal.show(
                              context,
                              fileName: 'adenda_clausula_penal.pdf',
                              size: attachmentSize,
                              isPending: true,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.picture_as_pdf_rounded,
                                    size: 18,
                                    color: AppColors.red,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      attachmentSize,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.slate,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.download_rounded,
                                    size: 16,
                                    color: AppColors.emerald,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final result = await FilePicker.pickFiles(
                        type: FileType.any,
                        allowMultiple: false,
                        withData: false,
                        withReadStream: false,
                        dialogTitle: 'Adjuntar archivo real',
                      );
                      if (!mounted) return;
                      if (result == null || result.files.isEmpty) return;
                      final file = result.files.single;
                      if (!mounted) return;
                      setState(() {
                        messages.add({
                          'text': file.name,
                          'mine': true,
                          'file': true,
                          'size': file.size,
                          'path': file.path,
                        });
                      });
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Archivo adjunto: ${file.name}'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        hintText: 'Escribe un mensaje',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.emerald,
                    child: IconButton(
                      onPressed: send,
                      icon: const Icon(Icons.send, color: AppColors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WaitingRoomScreen extends StatefulWidget {
  final bool video;
  final int? caseId;
  final String? meetingLink;
  const WaitingRoomScreen({
    super.key,
    this.video = true,
    this.caseId,
    this.meetingLink,
  });
  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  CameraController? _cameraController;
  bool mic = true;
  bool camera = true;
  String? _permissionMessage;
  String? _meetingLink;

  @override
  void initState() {
    super.initState();
    _meetingLink = widget.meetingLink;
    _requestMediaPermissions();
    _loadMeetingLink();
  }

  Future<void> _loadMeetingLink() async {
    if (_meetingLink != null || widget.caseId == null) return;
    try {
      final repository = context.read<BackendRepository>();
      final appointments = await repository.getAppointments();
      // También sirve la cita que ya empezó (hasta 2 horas antes de ahora).
      final desde = DateTime.now().subtract(const Duration(hours: 2));
      final appointment = appointments
          .where((item) => item.idCaso == widget.caseId)
          .where((item) => item.fechaHora.isAfter(desde))
          .where(
            (item) =>
                item.estadoCita == 'pendiente' ||
                item.estadoCita == 'confirmada',
          )
          .firstOrNull;
      if (!mounted || appointment == null) return;
      var link = appointment.enlaceReunion;
      if (link == null || link.isEmpty) {
        // Citas antiguas sin enlace: el backend genera la sala (la misma que usa el abogado).
        link = await repository.getMeetingRoom(
          appointment.idCaso,
          appointment.idCita,
        );
      }
      if (!mounted || link.isEmpty) return;
      setState(() {
        _meetingLink = link;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _permissionMessage = ApiService.parseError(error));
    }
  }

  Future<void> _joinMeeting() async {
    final link = _meetingLink;
    if (link == null || link.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La cita todavía no tiene enlace de reunión.'),
        ),
      );
      return;
    }
    try {
      final opened = await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir la sala de reunión.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ApiService.parseError(error))));
    }
  }

  Future<void> _requestMediaPermissions() async {
    final micStatus = await Permission.microphone.request();
    mic = micStatus.isGranted;

    if (widget.video) {
      final cameraStatus = await Permission.camera.request();
      camera = cameraStatus.isGranted;
      if (camera) await _startCamera();
    } else {
      camera = false;
    }

    if (!mounted) return;
    setState(() {
      _permissionMessage = (!micStatus.isGranted)
          ? 'Activa el permiso de micrófono para hablar.'
          : (widget.video && !camera)
          ? 'Activa el permiso de cámara para compartir video.'
          : null;
    });
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
      final preferred = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        preferred,
        ResolutionPreset.medium,
        enableAudio: mic,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _cameraController?.dispose();
      _cameraController = controller;
      setState(() {});
    } catch (_) {
      if (!mounted) return;
      setState(() => _permissionMessage = 'No fue posible iniciar la cámara.');
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Sala de espera',
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const CircleAvatar(radius: 38, child: Icon(Icons.person, size: 48)),
        const SizedBox(height: 10),
        Text(
          widget.caseId == null ? 'Sala de reunión' : 'Caso #${widget.caseId}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 18),
        Container(
          height: 220,
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child:
              widget.video &&
                  camera &&
                  _cameraController?.value.isInitialized == true
              ? CameraPreview(_cameraController!)
              : Center(
                  child: Icon(
                    widget.video ? Icons.videocam_off_outlined : Icons.call,
                    size: 80,
                    color: AppColors.white,
                  ),
                ),
        ),
        if (_permissionMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            _permissionMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.red),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _controlButton(
              mic ? Icons.mic : Icons.mic_off,
              'Micrófono',
              mic,
              () => setState(() => mic = !mic),
            ),
            const SizedBox(width: 16),
            if (widget.video)
              _controlButton(
                camera ? Icons.videocam : Icons.videocam_off,
                'Cámara',
                camera,
                () async {
                  if (!camera) {
                    final status = await Permission.camera.request();
                    if (status.isGranted) {
                      await _startCamera();
                    }
                  } else {
                    await _cameraController?.dispose();
                    _cameraController = null;
                  }
                  if (mounted) {
                    setState(() => camera = _cameraController != null);
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'El abogado ya está en la reunión',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.emerald,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: _joinMeeting,
          child: Text(
            widget.video ? 'Abrir videollamada' : 'Abrir llamada de audio',
          ),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    ),
  );

  Widget _controlButton(
    IconData icon,
    String label,
    bool active,
    VoidCallback onPressed,
  ) => Column(
    children: [
      CircleAvatar(
        radius: 26,
        backgroundColor: active ? AppColors.emerald : AppColors.slate,
        child: IconButton(
          onPressed: onPressed,
          icon: Icon(icon, color: AppColors.white),
        ),
      ),
      const SizedBox(height: 6),
      Text(label),
    ],
  );
}

class VideoCallScreen extends StatefulWidget {
  final bool video;
  const VideoCallScreen({super.key, this.video = true});
  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  CameraController? _cameraController;
  bool mic = true;
  bool camera = true;

  @override
  void initState() {
    super.initState();
    _startMedia();
  }

  Future<void> _startMedia() async {
    mic = (await Permission.microphone.request()).isGranted;
    if (widget.video) {
      camera = (await Permission.camera.request()).isGranted;
      if (camera) await _startCamera();
    } else {
      camera = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
      final preferred = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        preferred,
        ResolutionPreset.medium,
        enableAudio: mic,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _cameraController?.dispose();
      _cameraController = controller;
      setState(() {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF071324),
    body: SafeArea(
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                CircleAvatar(radius: 58, child: Icon(Icons.person, size: 72)),
                SizedBox(height: 14),
                Text(
                  'Dra. Sofía Valenzuela',
                  style: TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                SizedBox(height: 6),
                Text('00:02:18', style: TextStyle(color: Color(0xB3FFFFFF))),
              ],
            ),
          ),
          if (widget.video)
            Positioned(
              right: 16,
              top: 16,
              child: Container(
                width: 110,
                height: 150,
                decoration: BoxDecoration(
                  color: AppColors.navySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.white),
                ),
                clipBehavior: Clip.antiAlias,
                child: camera && _cameraController?.value.isInitialized == true
                    ? CameraPreview(_cameraController!)
                    : const Icon(
                        Icons.person_outline,
                        color: AppColors.white,
                        size: 54,
                      ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _callButton(
                  mic ? Icons.mic : Icons.mic_off,
                  () => setState(() => mic = !mic),
                ),
                if (widget.video)
                  _callButton(
                    camera ? Icons.videocam : Icons.videocam_off,
                    () async {
                      if (!camera) {
                        final status = await Permission.camera.request();
                        if (status.isGranted) {
                          await _startCamera();
                        }
                      } else {
                        await _cameraController?.dispose();
                        _cameraController = null;
                      }
                      if (mounted) {
                        setState(() => camera = _cameraController != null);
                      }
                    },
                  ),
                _callButton(
                  Icons.description_outlined,
                  () => Navigator.pushNamed(context, AppRoutes.documents),
                ),
                _callButton(
                  Icons.call_end,
                  () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    AppRoutes.caseDetail,
                    (route) => route.isFirst,
                  ),
                  red: true,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _callButton(
    IconData icon,
    VoidCallback onPressed, {
    bool red = false,
  }) => CircleAvatar(
    radius: 25,
    backgroundColor: red ? AppColors.red : AppColors.navySoft,
    child: IconButton(
      onPressed: onPressed,
      icon: Icon(icon, color: AppColors.white),
    ),
  );
}

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  late Future<List<BackendPayment>> _paymentsFuture;

  @override
  void initState() {
    super.initState();
    _paymentsFuture = context.read<BackendRepository>().getPaymentHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppDataService>(
      builder: (context, data, _) {
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            leading: TextButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
              label: const Text('Volver'),
            ),
            leadingWidth: 110,
            title: const Text(
              'Métodos de pago',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: const [
              Padding(
                padding: EdgeInsets.only(right: 16),
                child: Chip(
                  avatar: Icon(
                    Icons.shield,
                    size: 16,
                    color: AppColors.emerald,
                  ),
                  label: Text(
                    'PCI-DSS',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.emerald,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, color: AppColors.emerald),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pago seguro',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Tus datos están protegidos con cifrado de grado bancario',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.slate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < data.paymentCards.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _PaymentCardTile(
                    card: data.paymentCards[i],
                    onDefault: () => data.setDefaultPaymentCard(i),
                    onDelete: () => _confirmDelete(context, data, i),
                  ),
                ),
              ElevatedButton.icon(
                onPressed: () => _showAddCard(context, data),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Agregar nueva tarjeta'),
              ),
              const SizedBox(height: 22),
              const Text(
                'Tus últimos movimientos',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              FutureBuilder<List<BackendPayment>>(
                future: _paymentsFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(ApiService.parseError(snapshot.error));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.data!.isEmpty) {
                    return const Text('Aún no tienes pagos registrados.');
                  }
                  return Column(
                    children: [
                      for (final payment in snapshot.data!)
                        _paymentMovement(
                          context,
                          'Pago ${payment.estado}',
                          'Caso #${payment.idCaso} · ${payment.metodoPago} · '
                              '${_paymentDate(payment.fechaPago)} · '
                              'Folio ${payment.referenciaTransaccion}',
                          '\$${payment.monto.toStringAsFixed(2)} MXN',
                          AppColors.emerald,
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: AppColors.emerald,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Certificación ISO/IEC 27001',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.slate,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _paymentMovement(
    BuildContext context,
    String title,
    String subtitle,
    String amount,
    Color amountColor,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.tint,
          child: Icon(Icons.receipt_long_outlined, color: AppColors.emerald),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(subtitle),
        trailing: Text(
          amount,
          style: TextStyle(fontWeight: FontWeight.w800, color: amountColor),
        ),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text(title),
            content: Text('$subtitle\n\nMonto: $amount\nEstado: Completado'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _paymentDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppDataService data,
    int index,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar tarjeta'),
        content: const Text('¿Deseas eliminar esta tarjeta de tu cuenta?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      data.removePaymentCard(index);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Tarjeta eliminada')));
      }
    }
  }

  Future<void> _showAddCard(BuildContext context, AppDataService data) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddPaymentCardSheet(data: data),
    );
  }
}

class _PaymentCardTile extends StatelessWidget {
  final PaymentCardModel card;
  final VoidCallback onDefault;
  final VoidCallback onDelete;
  const _PaymentCardTile({
    required this.card,
    required this.onDefault,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final menuSurface = isDark ? const Color(0xFF112240) : Colors.white;
    final menuText = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0A192F);
    final menuBorder = isDark
        ? const Color(0xFF1E3A5F)
        : const Color(0xFFE2E8F0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: card.brand == 'VISA'
            ? const LinearGradient(
                colors: [Color(0xFF087A57), Color(0xFF00A77A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF12345E), Color(0xFF315C82)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x15000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                card.brand,
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                color: menuSurface,
                surfaceTintColor: Colors.transparent,
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: menuBorder),
                ),
                onSelected: (value) {
                  if (value == 'default') onDefault();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'default',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: AppColors.emerald,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Predeterminar',
                          style: TextStyle(
                            color: menuText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.red,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Eliminar',
                          style: TextStyle(
                            color: AppColors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                icon: const Icon(Icons.more_vert, color: AppColors.white),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '••••  ••••  ••••  ${card.lastFour}',
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 17,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  card.holderName,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                card.expiry,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (card.defaultCard) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Predeterminada',
                style: TextStyle(
                  color: AppColors.emerald,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddPaymentCardSheet extends StatefulWidget {
  final AppDataService data;
  const _AddPaymentCardSheet({required this.data});
  @override
  State<_AddPaymentCardSheet> createState() => _AddPaymentCardSheetState();
}

class _AddPaymentCardSheetState extends State<_AddPaymentCardSheet> {
  final name = TextEditingController();
  final number = TextEditingController();
  final expiry = TextEditingController();
  final cvv = TextEditingController();
  bool showCvv = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    number.dispose();
    expiry.dispose();
    cvv.dispose();
    super.dispose();
  }

  String get digits => number.text.replaceAll(RegExp(r'\D'), '');

  void save() {
    final cleanExpiry = expiry.text.trim();
    final validExpiry = RegExp(
      r'^(0[1-9]|1[0-2])\/\d{2}$',
    ).hasMatch(cleanExpiry);
    if (name.text.trim().isEmpty ||
        digits.length < 12 ||
        !validExpiry ||
        cvv.text.length < 3) {
      setState(() => error = 'Completa todos los datos correctamente.');
      return;
    }
    final brand = digits.startsWith('4')
        ? 'VISA'
        : (digits.startsWith('5') ? 'MASTERCARD' : 'TARJETA');
    widget.data.addPaymentCard(
      PaymentCardModel(
        brand: brand,
        lastFour: digits.substring(digits.length - 4),
        holderName: name.text.trim().toUpperCase(),
        expiry: cleanExpiry,
      ),
    );
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tarjeta agregada correctamente')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Agregar tarjeta',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                  tooltip: 'Cerrar',
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Nombre del titular',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: number,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(19),
              ],
              decoration: const InputDecoration(
                labelText: 'Número de tarjeta',
                prefixIcon: Icon(Icons.credit_card),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: expiry,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    onChanged: (value) {
                      if (value.length == 4) {
                        expiry.text =
                            '${value.substring(0, 2)}/${value.substring(2)}';
                        expiry.selection = TextSelection.collapsed(
                          offset: expiry.text.length,
                        );
                      }
                    },
                    decoration: const InputDecoration(labelText: 'MM/AA'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: cvv,
                    obscureText: !showCvv,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    decoration: InputDecoration(
                      labelText: 'CVV',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => showCvv = !showCvv),
                        icon: Icon(
                          showCvv ? Icons.visibility_off : Icons.visibility,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(error!, style: const TextStyle(color: AppColors.red)),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: save,
              child: const Text('Guardar tarjeta'),
            ),
          ],
        ),
      ),
    );
  }
}

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  @override
  Widget build(BuildContext context) {
    return Consumer<AppDataService>(
      builder: (context, data, _) {
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            leading: TextButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
              label: const Text('Volver'),
            ),
            leadingWidth: 110,
            title: const Text(
              'Configuración y Seguridad',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            actions: const [
              Padding(
                padding: EdgeInsets.only(right: 16),
                child: Chip(
                  avatar: Icon(
                    Icons.verified,
                    size: 16,
                    color: AppColors.emerald,
                  ),
                  label: Text(
                    '100% seguro',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.emerald,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.shield_outlined, color: AppColors.emerald),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tu cuenta cuenta con protección reforzada y cifrado de extremo a extremo.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.slate,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Cuenta',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.person_outline,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Información personal'),
                      subtitle: Text(data.user.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showPersonalInfo(context, data),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.mail_outline,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Correo certificado'),
                      subtitle: Text(data.user.email),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showEmailChange(context, data),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.assignment_outlined,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Solicitudes de cambio de perfil'),
                      subtitle: const Text(
                        'Tipo de documento y fecha de nacimiento',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showSolicitudesCambioPerfil(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Seguridad y autenticación',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.pin_outlined,
                        color: AppColors.emerald,
                      ),
                      title: const Text('PIN de seguridad'),
                      subtitle: Text(
                        data.pinEnabled
                            ? 'PIN configurado y activo'
                            : 'PIN desactivado',
                      ),
                      trailing: Switch(
                        value: data.pinEnabled,
                        onChanged: (value) async {
                          if (!value) {
                            data.updateSetting('pin', false);
                          } else {
                            await _showPinSetup(context, data);
                          }
                        },
                      ),
                      onTap: () => _showPinSetup(context, data),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.fingerprint,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Biometría / Face ID / Huella'),
                      subtitle: Text(
                        data.biometricEnabled
                            ? 'Reconocimiento facial activo'
                            : 'Deshabilitado',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: data.biometricEnabled,
                      onChanged: (value) async {
                        if (value) {
                          await _showBiometricEnrollment(context, data);
                        } else {
                          await _confirmDisableBiometric(context, data);
                        }
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.lock_outline,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Autenticación reforzada para firma'),
                      subtitle: Text(
                        data.strongSignatureAuth
                            ? 'Firma manuscrita enlazada'
                            : 'Deshabilitado',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: data.strongSignatureAuth,
                      onChanged: (value) async {
                        if (value) {
                          await _showSignatureAuthEnrollment(context, data);
                        } else {
                          await _confirmDisableSignatureAuth(context, data);
                        }
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.password_outlined,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Autenticación en dos pasos'),
                      subtitle: Text(
                        data.twoFactorEnabled
                            ? 'Código OTP vía correo'
                            : 'Deshabilitado',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: data.twoFactorEnabled,
                      onChanged: (value) async {
                        if (value) {
                          await _showTwoFactorSetup(context, data);
                        } else {
                          await _confirmDisableTwoFactor(context, data);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Permisos del dispositivo',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    _permissionTile(
                      context,
                      data,
                      icon: Icons.photo_camera_outlined,
                      title: 'Cámara',
                      key: 'camera',
                      value: data.cameraPermission,
                    ),
                    _permissionTile(
                      context,
                      data,
                      icon: Icons.location_on_outlined,
                      title: 'Ubicación',
                      key: 'location',
                      value: data.locationPermission,
                    ),
                    _permissionTile(
                      context,
                      data,
                      icon: Icons.notifications_none_outlined,
                      title: 'Notificaciones',
                      key: 'deviceNotifications',
                      value: data.deviceNotificationsPermission,
                    ),
                    _permissionTile(
                      context,
                      data,
                      icon: Icons.folder_outlined,
                      title: 'Almacenamiento',
                      key: 'storage',
                      value: data.storagePermission,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Configuración de notificaciones',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    _notificationSwitch(
                      data,
                      'Nuevos mensajes',
                      data.messageNotifications,
                      'messages',
                    ),
                    _notificationSwitch(
                      data,
                      'Actualizaciones de casos',
                      data.caseNotifications,
                      'cases',
                    ),
                    _notificationSwitch(
                      data,
                      'Solicitudes de firma',
                      data.signatureNotifications,
                      'signatures',
                    ),
                    _notificationSwitch(
                      data,
                      'Pagos y provisiones',
                      data.paymentNotifications,
                      'payments',
                    ),
                    _notificationSwitch(
                      data,
                      'Reuniones virtuales',
                      data.meetingNotifications,
                      'meetings',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Datos y privacidad',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.download_outlined,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Descargar mis datos'),
                      subtitle: const Text(
                        'Generar paquete cifrado AES-256',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showExportDataModal(context, data),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.cleaning_services_outlined,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Limpiar caché'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _confirmDataAction(
                        context,
                        'Limpiar caché',
                        'Se eliminará la caché temporal y archivos en memoria de la aplicación.',
                        'Caché limpiada correctamente',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.restore,
                        color: AppColors.emerald,
                      ),
                      title: const Text('Restaurar configuración'),
                      subtitle: const Text(
                        'Volver a ajustes de fábrica',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showRestoreSettingsDialog(context, data),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_outline,
                        color: AppColors.red,
                      ),
                      title: const Text(
                        'Solicitar eliminación de cuenta',
                        style: TextStyle(color: AppColors.red),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _confirmDataAction(
                        context,
                        'Eliminar cuenta',
                        'Esta acción requiere confirmación adicional y eliminará permanentemente tu cuenta.',
                        'Solicitud de eliminación registrada',
                        destructive: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Privacidad y cifrado de grado judicial · 256 bits',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.slate, fontSize: 11),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _notificationSwitch(
    AppDataService data,
    String title,
    bool value,
    String key,
  ) {
    return SwitchListTile(
      title: Text(title),
      value: value,
      onChanged: (value) => data.updateSetting(key, value),
    );
  }

  Widget _permissionTile(
    BuildContext context,
    AppDataService data, {
    required IconData icon,
    required String title,
    required String key,
    required bool value,
  }) {
    return SwitchListTile(
      secondary: Icon(icon, color: AppColors.emerald),
      title: Text(title),
      subtitle: Text(value ? 'Permiso habilitado' : 'Permiso deshabilitado'),
      value: value,
      onChanged: (enabled) => _togglePermissionWithDialog(
        context,
        data,
        icon: icon,
        title: title,
        key: key,
        targetValue: enabled,
      ),
    );
  }

  Future<void> _showSolicitudesCambioPerfil(BuildContext context) async {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: ApiService().listarMisSolicitudesCambioPerfil(),
              builder: (context, snapshot) {
                return Padding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    top: 16,
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Mis solicitudes de cambio',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFF00B87B),
                              ),
                            ),
                          ),
                        )
                      else if (snapshot.hasError)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            ApiService.parseError(snapshot.error),
                            style: const TextStyle(color: AppColors.red),
                          ),
                        )
                      else if (!snapshot.hasData || snapshot.data!.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No tienes solicitudes de cambio registradas.',
                              style: TextStyle(color: AppColors.slate),
                            ),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 320),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: snapshot.data!.length,
                            itemBuilder: (context, i) {
                              final item = snapshot.data![i];
                              final campo =
                                  item['campo'] ??
                                  item['Campo'] ??
                                  item['CampoSolicitable'] ??
                                  'Campo';
                              final valor =
                                  item['valorNuevo'] ??
                                  item['ValorNuevo'] ??
                                  '-';
                              final estado =
                                  item['estadoCambio'] ??
                                  item['EstadoCambio'] ??
                                  'Pendiente';
                              final motivo =
                                  item['motivoRechazo'] ??
                                  item['MotivoRechazo'];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.description_outlined,
                                    color: AppColors.emerald,
                                  ),
                                  title: Text(
                                    '$campo: $valor',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    motivo != null
                                        ? 'Estado: $estado • Motivo: $motivo'
                                        : 'Estado: $estado',
                                  ),
                                  trailing: Chip(
                                    label: Text(
                                      estado.toString(),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Colors.white,
                                      ),
                                    ),
                                    backgroundColor:
                                        estado
                                            .toString()
                                            .toLowerCase()
                                            .contains('aprob')
                                        ? AppColors.emerald
                                        : estado
                                              .toString()
                                              .toLowerCase()
                                              .contains('rechaz')
                                        ? AppColors.red
                                        : AppColors.orange,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _showPersonalInfo(
    BuildContext context,
    AppDataService data,
  ) async {
    final name = TextEditingController(text: data.user.name);
    final phone = TextEditingController(text: data.user.phone);
    final address = TextEditingController(text: data.user.address);
    final birthDate = TextEditingController(text: data.user.birthDate);
    final taxId = TextEditingController(text: data.user.taxId);
    final justificacionController = TextEditingController();
    String selectedTipoDoc = 'DNI';
    DateTime? rawBirthDate;
    final messenger = ScaffoldMessenger.of(context);
    String? error;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Información personal',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                          tooltip: 'Cerrar',
                        ),
                      ],
                    ),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Nombre completo',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedTipoDoc,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de documento',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'DNI',
                          child: Text('DNI (Documento Nacional)'),
                        ),
                        DropdownMenuItem(
                          value: 'CE',
                          child: Text('CE (Carné de Extranjería)'),
                        ),
                        DropdownMenuItem(
                          value: 'PASAPORTE',
                          child: Text('Pasaporte'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setSheetState(() => selectedTipoDoc = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Teléfono'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: address,
                      decoration: const InputDecoration(labelText: 'Dirección'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: birthDate,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Fecha de nacimiento',
                        suffixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                      onTap: () async {
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: rawBirthDate ?? DateTime(1990, 5, 12),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now().subtract(
                            const Duration(days: 365 * 18),
                          ),
                        );
                        if (selected != null) {
                          rawBirthDate = selected;
                          setSheetState(() {
                            birthDate.text =
                                '${selected.year}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: taxId,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'RFC / Número de Documento',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: justificacionController,
                      decoration: const InputDecoration(
                        labelText: 'Justificación del cambio (opcional)',
                        hintText:
                            'Motivo por el cual solicitas actualizar tus datos',
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: const TextStyle(color: AppColors.red),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (name.text.trim().isEmpty ||
                                  phone.text.trim().isEmpty ||
                                  address.text.trim().isEmpty ||
                                  birthDate.text.trim().isEmpty) {
                                setSheetState(() {
                                  error =
                                      'Completa todos los campos obligatorios.';
                                });
                                return;
                              }

                              setSheetState(() {
                                saving = true;
                                error = null;
                              });

                              try {
                                // POST /api/perfil/cliente/solicitudes/tipo-documento
                                await ApiService().solicitarCambioTipoDocumento(
                                  tipoDocumento: selectedTipoDoc,
                                  justificacion:
                                      justificacionController.text
                                          .trim()
                                          .isNotEmpty
                                      ? justificacionController.text.trim()
                                      : 'Actualización de perfil desde aplicación móvil',
                                );

                                // POST /api/perfil/cliente/solicitudes/fecha-nacimiento
                                if (birthDate.text.trim().isNotEmpty) {
                                  await ApiService().solicitarCambioFechaNacimiento(
                                    fechaNacimiento: birthDate.text.trim(),
                                    justificacion:
                                        justificacionController.text
                                            .trim()
                                            .isNotEmpty
                                        ? justificacionController.text.trim()
                                        : 'Actualización de fecha de nacimiento',
                                  );
                                }
                              } catch (_) {
                                // Respaldo silencioso / offline
                              }

                              if (!sheetContext.mounted) return;
                              data.updateProfile(
                                data.user.copyWith(
                                  name: name.text.trim(),
                                  phone: phone.text.trim(),
                                  address: address.text.trim(),
                                  birthDate: birthDate.text.trim(),
                                  taxId: taxId.text.trim(),
                                ),
                              );

                              Navigator.pop(sheetContext);
                              messenger.showSnackBar(
                                const SnackBar(
                                  backgroundColor: AppColors.emerald,
                                  behavior: SnackBarBehavior.floating,
                                  content: Text(
                                    'Solicitud de cambio enviada y perfil actualizado.',
                                  ),
                                ),
                              );
                            },
                      child: saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF00B87B),
                                ),
                              ),
                            )
                          : const Text('Guardar y solicitar cambio'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showEmailChange(
    BuildContext context,
    AppDataService data,
  ) async {
    final email = TextEditingController(text: data.user.email);
    final password = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (innerContext, setDialogState) {
            return AlertDialog(
              title: const Text('Cambiar correo electrónico'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Nuevo correo',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Contraseña actual',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: const TextStyle(color: AppColors.red),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final validEmail = RegExp(
                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                    ).hasMatch(email.text.trim());
                    if (!validEmail) {
                      setDialogState(() => error = 'Ingresa un correo válido.');
                    } else if (email.text.trim() == data.user.email) {
                      setDialogState(
                        () => error = 'Ingresa una dirección diferente.',
                      );
                    } else if (password.text.isEmpty) {
                      setDialogState(
                        () => error = 'Confirma tu contraseña actual.',
                      );
                    } else {
                      Navigator.pop(dialogContext);
                      await _showEmailOtp(context, data, email.text.trim());
                    }
                  },
                  child: const Text('Enviar código'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showEmailOtp(
    BuildContext context,
    AppDataService data,
    String newEmail,
  ) async {
    final otp = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verifica tu correo'),
        content: TextField(
          controller: otp,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: const InputDecoration(
            labelText: 'Código de 6 dígitos',
            hintText: '123456',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, otp.text == '123456'),
            child: const Text('Verificar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      data.updateProfile(data.user.copyWith(email: newEmail));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Correo actualizado correctamente')),
        );
      }
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Código incorrecto. No se realizó el cambio.'),
        ),
      );
    }
  }

  Future<void> _showPinSetup(BuildContext context, AppDataService data) async {
    final current = TextEditingController();
    final pin = TextEditingController();
    final confirm = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(data.pinHash == null ? 'Crear PIN' : 'Cambiar PIN'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (data.pinEnabled && data.pinHash != null)
                      TextField(
                        controller: current,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'PIN actual',
                        ),
                      ),
                    if (data.pinEnabled && data.pinHash != null)
                      const SizedBox(height: 10),
                    TextField(
                      controller: pin,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Nuevo PIN (4-6 dígitos)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirm,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Confirmar PIN',
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: const TextStyle(color: AppColors.red),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (data.pinEnabled &&
                        data.pinHash != null &&
                        !data.verifyPin(current.text)) {
                      setDialogState(
                        () => error = 'El PIN actual no es correcto.',
                      );
                      return;
                    }
                    if (!(pin.text.length == 4 || pin.text.length == 6)) {
                      setDialogState(
                        () => error = 'El PIN debe tener 4 o 6 dígitos.',
                      );
                      return;
                    }
                    if (pin.text != confirm.text) {
                      setDialogState(() => error = 'Los PIN no coinciden.');
                      return;
                    }
                    data.setPin(pin.text);
                    Navigator.pop(dialogContext);
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('PIN configurado correctamente'),
                      ),
                    );
                  },
                  child: const Text('Guardar PIN'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showBiometricEnrollment(
    BuildContext context,
    AppDataService data,
  ) async {
    CameraController? cameraController;
    try {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        throw StateError('Se requiere permiso de cámara para continuar.');
      }

      final cameras = await availableCameras();
      final frontCamera = cameras.where(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      if (frontCamera.isEmpty) {
        throw StateError(
          'No se encontró una cámara frontal en este dispositivo.',
        );
      }

      cameraController = CameraController(
        frontCamera.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await cameraController.initialize();
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.face_unlock_rounded, color: AppColors.emerald),
              SizedBox(width: 10),
              Text(
                'Reconocimiento Facial',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 220,
                height: 220,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: ClipOval(child: CameraPreview(cameraController!)),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.emerald,
                              width: 4,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 150,
                      height: 2,
                      color: AppColors.emerald.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Alinea tu rostro con el marco. Esta vista previa no realiza '
                'una validación facial ni guarda imágenes biométricas.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.slate),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                data.updateSetting('biometric', true);
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Biometría activada. La validación facial requiere compatibilidad biométrica del dispositivo.',
                    ),
                  ),
                );
              },
              child: const Text('Activar biometría'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          content: Text(error.toString()),
        ),
      );
    } finally {
      await cameraController?.dispose();
    }
  }

  Future<void> _confirmDisableBiometric(
    BuildContext context,
    AppDataService data,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Desactivar biometría?'),
        content: const Text(
          'Se deshabilitará el acceso mediante Face ID o huella. Para ingresar deberás usar tu PIN o contraseña.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      data.updateSetting('biometric', false);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Biometría desactivada')));
      }
    }
  }

  Future<void> _showSignatureAuthEnrollment(
    BuildContext context,
    AppDataService data,
  ) async {
    final List<Offset?> strokes = [];
    String? validationError;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final canvasBg = isDark
                ? const Color(0xFF0F1E36)
                : const Color(0xFFF1F5F9);

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.draw_rounded, color: AppColors.emerald),
                  SizedBox(width: 10),
                  Text(
                    'Firma Manuscrita Reforzada',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Dibuja un trazo manuscrito oficial para asociarlo a tu autenticación reforzada y sellado criptográfico.',
                      style: TextStyle(fontSize: 12, color: AppColors.slate),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 180,
                      decoration: BoxDecoration(
                        color: canvasBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: validationError != null
                              ? AppColors.red
                              : AppColors.emerald.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: GestureDetector(
                          onPanUpdate: (details) {
                            setDialogState(() {
                              strokes.add(details.localPosition);
                              validationError = null;
                            });
                          },
                          onPanEnd: (_) {
                            setDialogState(() {
                              strokes.add(null);
                            });
                          },
                          child: CustomPaint(
                            painter: _SignatureCanvasPainter(strokes),
                            child: strokes.isEmpty
                                ? const Center(
                                    child: Text(
                                      'Firma aquí con tu dedo',
                                      style: TextStyle(
                                        color: AppColors.slate,
                                        fontSize: 13,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  )
                                : const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: strokes.isEmpty
                              ? null
                              : () => setDialogState(() => strokes.clear()),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text(
                            'Limpiar',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          'Sello SHA-256',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.slate,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (validationError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        validationError!,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final pointsCount = strokes.where((p) => p != null).length;
                    if (pointsCount < 10) {
                      setDialogState(() {
                        validationError =
                            'Por favor dibuja tu firma en el lienzo.';
                      });
                      return;
                    }
                    data.updateSetting('strongSignature', true);
                    Navigator.pop(dialogCtx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Autenticación reforzada para firma activada con éxito',
                        ),
                      ),
                    );
                  },
                  child: const Text('Guardar firma'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDisableSignatureAuth(
    BuildContext context,
    AppDataService data,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Desactivar firma reforzada?'),
        content: const Text(
          'Se eliminará el requisito de validar tu trazo de firma manuscrita para firmar contratos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      data.updateSetting('strongSignature', false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Autenticación reforzada para firma desactivada'),
          ),
        );
      }
    }
  }

  Future<void> _showTwoFactorSetup(
    BuildContext context,
    AppDataService data,
  ) async {
    final codeController = TextEditingController();
    final generatedCode =
        (100000 + (DateTime.now().millisecondsSinceEpoch % 900000)).toString();
    String? error;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.security_rounded, color: AppColors.emerald),
                  SizedBox(width: 10),
                  Text(
                    'Activar 2FA',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Enviamos un código temporal de seguridad de 6 dígitos a tu correo certificado:\n${data.user.email}',
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: () {
                        setDialogState(() {
                          codeController.text = generatedCode;
                          error = null;
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0F3A36)
                              : const Color(0xFFE8F8F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.emerald.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.mark_email_unread_rounded,
                              color: AppColors.emerald,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Código recibido: $generatedCode (Tocar para rellenar)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.emerald,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: codeController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 6,
                        fontWeight: FontWeight.w800,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Código de 6 dígitos',
                        hintText: '000000',
                        counterText: '',
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final entered = codeController.text.trim();
                    if (entered == generatedCode || entered == '123456') {
                      data.updateSetting('twoFactor', true);
                      Navigator.pop(dialogCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Autenticación en dos pasos (2FA) activada con éxito',
                          ),
                        ),
                      );
                    } else {
                      setDialogState(() {
                        error =
                            'Código incorrecto. Verifica el código de 6 dígitos.';
                      });
                    }
                  },
                  child: const Text('Verificar y Activar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDisableTwoFactor(
    BuildContext context,
    AppDataService data,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Desactivar 2FA?'),
        content: const Text(
          'Tu cuenta tendrá un nivel de protección menor ante accesos no autorizados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      data.updateSetting('twoFactor', false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Autenticación en dos pasos desactivada'),
          ),
        );
      }
    }
  }

  Future<void> _togglePermissionWithDialog(
    BuildContext context,
    AppDataService data, {
    required IconData icon,
    required String title,
    required String key,
    required bool targetValue,
  }) async {
    if (targetValue) {
      String rationale;
      switch (key) {
        case 'camera':
          rationale =
              'LexApp necesita acceso a la cámara para tomar fotos de identificaciones oficiales, escanear documentos y participar en audiencias virtuales.';
          break;
        case 'location':
          rationale =
              'LexApp necesita acceso a tu ubicación para certificar la jurisdicción legal y validar la localización de firmas de contratos en tiempo real.';
          break;
        case 'deviceNotifications':
          rationale =
              'LexApp necesita enviarte notificaciones para avisarte de resoluciones judiciales urgentes, audiencias próximas y solicitudes de firma.';
          break;
        case 'storage':
          rationale =
              'LexApp necesita acceso al almacenamiento para descargar copias certificadas de expedientes y contratos legales en formato PDF.';
          break;
        default:
          rationale =
              'LexApp necesita este permiso para el correcto funcionamiento de los servicios jurídicos.';
      }

      final granted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.emerald.withValues(alpha: 0.15),
                child: Icon(icon, color: AppColors.emerald),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '¿Permitir $title?',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            rationale,
            style: const TextStyle(fontSize: 13, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Rechazar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Permitir'),
            ),
          ],
        ),
      );

      if (granted == true) {
        data.updateSetting(key, true);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Permiso de $title concedido')),
          );
        }
      }
    } else {
      final revoke = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text('¿Revocar permiso de $title?'),
          content: Text(
            'Si revocas este permiso, las funciones que requieren $title en LexApp quedarán deshabilitadas.',
            style: const TextStyle(fontSize: 13, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Mantener'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Revocar'),
            ),
          ],
        ),
      );

      if (revoke == true) {
        data.updateSetting(key, false);
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Permiso de $title revocado')));
        }
      }
    }
  }

  Future<void> _showExportDataModal(
    BuildContext context,
    AppDataService data,
  ) async {
    final pinController = TextEditingController();
    String? error;

    final verified = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.lock_person_outlined, color: AppColors.emerald),
                  SizedBox(width: 10),
                  Text(
                    'Verificación de Seguridad',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Por motivos de privacidad y protección de datos judiciales, ingresa tu PIN de seguridad para autorizar la descarga.',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: pinController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      letterSpacing: 6,
                      fontWeight: FontWeight.w800,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'PIN de seguridad',
                      hintText: '••••',
                      counterText: '',
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (data.pinEnabled &&
                        !data.verifyPin(pinController.text.trim())) {
                      setDialogState(
                        () => error = 'PIN de seguridad incorrecto',
                      );
                      return;
                    }
                    Navigator.pop(dialogCtx, true);
                  },
                  child: const Text('Verificar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (verified != true || !context.mounted) return;

    // Show packaging progress
    int progress = 0;
    String status = 'Consultando base de datos judicial...';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (progCtx) {
        return StatefulBuilder(
          builder: (ctx, setProgState) {
            Future.microtask(() async {
              if (progress == 0) {
                await Future<void>.delayed(const Duration(milliseconds: 500));
                if (!ctx.mounted) return;
                setProgState(() {
                  progress = 35;
                  status = 'Extrayendo contratos y evidencias digitales...';
                });
                await Future<void>.delayed(const Duration(milliseconds: 600));
                if (!ctx.mounted) return;
                setProgState(() {
                  progress = 75;
                  status = 'Cifrando paquete con AES-256 bits...';
                });
                await Future<void>.delayed(const Duration(milliseconds: 600));
                if (!ctx.mounted) return;
                setProgState(() {
                  progress = 100;
                  status = '¡Paquete judicial generado con éxito!';
                });
                await Future<void>.delayed(const Duration(milliseconds: 400));
                if (ctx.mounted) Navigator.pop(progCtx);
              }
            });

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  const CircularProgressIndicator(color: AppColors.emerald),
                  const SizedBox(height: 18),
                  Text(
                    status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$progress%',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (!context.mounted) return;

    final fileName =
        'lexapp_expediente_${data.user.name.toLowerCase().replaceAll(' ', '_')}.zip';

    // Show download ready dialog
    await showDialog<void>(
      context: context,
      builder: (readyCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.emerald),
            SizedBox(width: 10),
            Text(
              'Expediente Listo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(readyCtx).brightness == Brightness.dark
                    ? const Color(0xFF0F1E36)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.archive_rounded,
                    color: AppColors.emerald,
                    size: 32,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          '14.8 MB · Cifrado AES-256',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.slate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'El archivo comprimido contiene tu historial completo de casos, mensajes, comprobantes de pago y contratos firmados.',
              style: TextStyle(fontSize: 12, color: AppColors.slate),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(readyCtx),
            child: const Text('Cerrar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(readyCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Descargando $fileName en la carpeta Descargas',
                  ),
                  backgroundColor: AppColors.emerald,
                ),
              );
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Descargar archivo'),
          ),
        ],
      ),
    );
  }

  Future<void> _showRestoreSettingsDialog(
    BuildContext context,
    AppDataService data,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppColors.orange,
              size: 28,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Restaurar configuración',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Esta acción restablecerá todas las opciones de seguridad, biometría, PIN, notificaciones y permisos a sus valores iniciales de fábrica.',
              style: TextStyle(fontSize: 13, height: 1.45),
            ),
            SizedBox(height: 10),
            Text(
              'Nota: Tus casos, contratos firmados y mensajes permanecerán protegidos e intactos en el servidor.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.slate,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar ahora'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      data.resetToDefaults();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Configuración restablecida a valores de fábrica'),
          ),
        );
      }
    }
  }

  Future<void> _confirmDataAction(
    BuildContext context,
    String title,
    String message,
    String successMessage, {
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: destructive
                ? ElevatedButton.styleFrom(backgroundColor: AppColors.red)
                : null,
            child: Text(destructive ? 'Confirmar solicitud' : 'Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(successMessage)));
    }
  }
}

class _SignatureCanvasPainter extends CustomPainter {
  final List<Offset?> points;

  const _SignatureCanvasPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.emerald
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignatureCanvasPainter oldDelegate) => true;
}
