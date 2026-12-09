import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'tema.dart';

/// Entrar ou criar conta com e-mail e senha. Cada pessoa vê só os próprios dados.
class TelaLogin extends StatefulWidget {
  const TelaLogin({super.key});
  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  bool _criar = false, _esperando = false, _verSenha = false;
  String? _erro;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  String _mensagem(FirebaseAuthException e) => switch (e.code) {
    'invalid-email' => 'Esse e-mail não parece certo.',
    'user-not-found' || 'wrong-password' || 'invalid-credential' => 'E-mail ou senha incorretos.',
    'email-already-in-use' => 'Já existe uma conta com esse e-mail. Toque em "Já tenho conta".',
    'weak-password' => 'A senha precisa ter pelo menos 6 caracteres.',
    'network-request-failed' => 'Sem internet. Conecte e tente de novo.',
    'too-many-requests' => 'Muitas tentativas. Espere um pouco.',
    _ => 'Não deu certo (${e.code}). Tente de novo.',
  };

  Future<void> _enviar() async {
    final email = _email.text.trim(), senha = _senha.text;
    if (email.isEmpty || senha.isEmpty) {
      setState(() => _erro = 'Preencha e-mail e senha.');
      return;
    }
    setState(() {
      _esperando = true;
      _erro = null;
    });
    try {
      final a = FirebaseAuth.instance;
      if (_criar) {
        await a.createUserWithEmailAndPassword(email: email, password: senha);
      } else {
        await a.signInWithEmailAndPassword(email: email, password: senha);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _erro = _mensagem(e));
    } finally {
      if (mounted) setState(() => _esperando = false);
    }
  }

  Future<void> _esqueci() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _erro = 'Escreva seu e-mail primeiro.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) setState(() => _erro = 'Enviamos um e-mail para trocar a senha.');
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _erro = _mensagem(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  alignment: Alignment.center,
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Cores.destaque, borderRadius: BorderRadius.circular(16)),
                    child: const Text(
                      'H',
                      style: TextStyle(fontSize: 28, color: Cores.lateral, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _criar ? 'Criar conta' : 'Entrar',
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Sua agenda, trabalhos e gastos em todos os aparelhos.',
                  style: TextStyle(color: Cores.apagado),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'E-mail'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _senha,
                  obscureText: !_verSenha,
                  autofillHints: [_criar ? AutofillHints.newPassword : AutofillHints.password],
                  onSubmitted: (_) => _enviar(),
                  decoration: InputDecoration(
                    labelText: 'Senha',
                    suffixIcon: IconButton(
                      icon: Icon(_verSenha ? Icons.visibility_off : Icons.visibility, size: 20),
                      onPressed: () => setState(() => _verSenha = !_verSenha),
                    ),
                  ),
                ),
                if (_erro != null) ...[
                  const SizedBox(height: 12),
                  Text(_erro!, style: const TextStyle(color: Cores.amarelo)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _esperando ? null : _enviar,
                  child: _esperando
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_criar ? 'Criar conta' : 'Entrar'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    _criar = !_criar;
                    _erro = null;
                  }),
                  child: Text(
                    _criar ? 'Já tenho conta' : 'Criar uma conta nova',
                    style: const TextStyle(color: Cores.destaque),
                  ),
                ),
                if (!_criar)
                  TextButton(
                    onPressed: _esqueci,
                    child: const Text('Esqueci a senha', style: TextStyle(color: Cores.apagado)),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
