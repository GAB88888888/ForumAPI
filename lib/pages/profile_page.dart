import 'package:flutter/material.dart';
import '../models/session.dart';

class ProfilePage extends StatelessWidget {
  final Map<String, dynamic> profile;

  const ProfilePage({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final nom = (profile['nom'] ?? '').toString();
    final prenom = (profile['prenom'] ?? '').toString();
    final email = (profile['email'] ?? '').toString();
    final fullName = '$prenom $nom'.trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 18),
          const Center(
            child: CircleAvatar(
              radius: 48,
              child: Icon(Icons.person, size: 52),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              fullName.isEmpty ? 'Mon compte' : fullName,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 26),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Prénom'),
                  subtitle: Text(prenom.isEmpty ? 'Non renseigné' : prenom),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Nom'),
                  subtitle: Text(nom.isEmpty ? 'Non renseigné' : nom),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: const Text('Adresse e-mail'),
                  subtitle: Text(email.isEmpty ? 'Non renseignée' : email),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.numbers),
                  title: const Text('Identifiant du compte'),
                  subtitle: Text(
                    currentUserId.isEmpty ? 'Non renseigné' : currentUserId,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// PAGE D'ADMINISTRATION DES UTILISATEURS
