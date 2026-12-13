import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import 'forum_page.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool loading = false;

  Future<void> login() async {
    setState(() => loading = true);

    try {
      final result = await apiRequest(
        'POST',
        '/authentication_token',
        body: {
          'email': emailController.text.trim(),
          'password': passwordController.text,
        },
      );

      jwtToken = result is Map ? result['token']?.toString() : null;

      if (jwtToken == null || jwtToken!.isEmpty) {
        throw Exception('Token JWT absent dans la réponse de connexion.');
      }

      final tokenPayload = decodeJwtPayload(jwtToken!);
      final tokenUserId = userIdFromJwt(jwtToken!);

      Map<String, dynamic> profile;
      if (tokenUserId != null) {
        final detail = await apiRequest('GET', '/users/$tokenUserId');
        if (detail is! Map) {
          throw Exception(
            'Le profil utilisateur $tokenUserId est introuvable.',
          );
        }
        profile = Map<String, dynamic>.from(detail);
        final apiEmail = (profile['email'] ?? '').toString().toLowerCase();
        if (apiEmail.isNotEmpty &&
            apiEmail != emailController.text.trim().toLowerCase()) {
          throw Exception('Le profil renvoyé ne correspond pas à cet e-mail.');
        }
      } else {
        profile = await findUserProfileByEmail(emailController.text);
      }

      currentUserId = relationId(profile) ?? relationId(profile['@id']) ?? '';
      if (currentUserId.isEmpty) {
        throw Exception('L’API n’a pas fourni l’identifiant du profil.');
      }

      currentUserProfile = profile;
      final roles = tokenPayload['roles'] ?? profile['roles'];
      isAdmin = roles is List && roles.contains('ROLE_ADMIN');
      currentUserName = '${profile['prenom'] ?? ''} ${profile['nom'] ?? ''}'
          .trim();
      if (currentUserName.isEmpty) {
        currentUserName = emailController.text.trim();
      }

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ForumPage()),
      );
    } catch (e) {
      if (!mounted) return;
      final message = '$e'.contains('banni')
          ? 'Ce compte a été bloqué par un administrateur.'
          : 'Connexion impossible : $e';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.background, AppColors.backgroundEnd],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(25),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 50,
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.forum, size: 55, color: Colors.white),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Forum',
                  style: TextStyle(
                    fontSize: 35,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 10),
                const Text('Bienvenue sur votre espace de discussion'),
                const SizedBox(height: 35),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Adresse e-mail',
                    prefixIcon: Icon(Icons.email),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mot de passe',
                    prefixIcon: Icon(Icons.lock),
                  ),
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: loading ? null : login,
                    child: loading
                        ? const CircularProgressIndicator()
                        : const Text('Se connecter'),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Vous n’avez pas encore de compte ?'),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Créer un compte'),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterPage()),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================================================
// PAGE PRINCIPALE DU FORUM
// ======================================================
