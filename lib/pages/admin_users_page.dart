import 'package:flutter/material.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import 'register_page.dart';

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  List<dynamic> users = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadUsers();
  }

  Future<void> loadUsers() async {
    if (mounted) setState(() => loading = true);

    try {
      final List<dynamic> allUsers = <dynamic>[];
      String nextPath = '/users';

      for (var page = 0; page < 50 && nextPath.isNotEmpty; page++) {
        final result = await apiRequest('GET', nextPath);
        if (result is List) {
          allUsers.addAll(result);
          break;
        }
        if (result is! Map) break;

        allUsers.addAll(collectionMembers(result));
        final view = result['hydra:view'];
        final next = view is Map ? view['hydra:next']?.toString() : null;
        nextPath = (next == null || next.isEmpty) ? '' : next;
      }

      users = allUsers;
    } catch (e) {
      debugPrint('Erreur chargement utilisateurs : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur chargement utilisateurs : $e')),
        );
      }
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  Future<void> deleteUser(String id) async {
    try {
      await apiRequest('DELETE', '/users/$id');
      await loadUsers();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    }
  }

  Future<void> editUser(Map<String, dynamic> user) async {
    final id = relationId(user) ?? relationId(user['@id']) ?? '${user['id']}';
    Map<String, dynamic> detail = Map<String, dynamic>.from(user);
    try {
      final fetched = await apiRequest('GET', '/users/$id');
      if (fetched is Map) {
        detail = Map<String, dynamic>.from(fetched);
      }
    } catch (_) {}

    if (!mounted) return;

    final TextEditingController nomController =
        TextEditingController(text: detail['nom'] ?? '');
    final TextEditingController prenomController =
        TextEditingController(text: detail['prenom'] ?? '');
    final TextEditingController emailController =
        TextEditingController(text: detail['email'] ?? '');

    final dynamic rolesFromApi = detail['roles'];
    String selectedRole =
        rolesFromApi is List && rolesFromApi.contains('ROLE_ADMIN')
            ? 'ROLE_ADMIN'
            : 'ROLE_USER';

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Modifier l\'utilisateur'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomController,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: prenomController,
                  decoration: const InputDecoration(labelText: 'Prénom'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(
                    labelText: 'Rôle du compte',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'ROLE_USER',
                      child: Text('Utilisateur'),
                    ),
                    DropdownMenuItem(
                      value: 'ROLE_ADMIN',
                      child: Text('Administrateur'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() {
                        selectedRole = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) {
      nomController.dispose();
      prenomController.dispose();
      emailController.dispose();
      return;
    }

    try {
      await apiRequest(
        'PATCH',
        '/users/$id',
        body: {
          'nom': nomController.text.trim(),
          'prenom': prenomController.text.trim(),
          'email': emailController.text.trim(),
          'roles': [selectedRole],
        },
      );
      await loadUsers();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Utilisateur modifié avec succès.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    } finally {
      nomController.dispose();
      prenomController.dispose();
      emailController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Page d’administration'),
      ),
      body: RefreshIndicator(
        onRefresh: loadUsers,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : users.isEmpty
                ? const Center(child: Text('Aucun utilisateur trouvé.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final rawUser = users[index];
                      final user = rawUser is Map
                          ? Map<String, dynamic>.from(rawUser)
                          : <String, dynamic>{};
                      final id = relationId(user) ??
                          relationId(user['@id']) ??
                          '${user['id'] ?? ''}';
                      final nom = user['nom'] ?? '';
                      final prenom = user['prenom'] ?? '';
                      final displayName = '$prenom $nom'.trim().isEmpty
                          ? (user['email'] ?? 'Utilisateur #$id')
                          : '$prenom $nom';
                      final email = user['email'] ?? '';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                child: Icon(Icons.person),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      email.toString().isEmpty
                                          ? 'ID : $id'
                                          : email.toString(),
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      user['roles'] is List &&
                                              (user['roles'] as List)
                                                  .contains('ROLE_ADMIN')
                                          ? 'Rôle : Administrateur'
                                          : 'Rôle : Utilisateur',
                                      style: TextStyle(
                                        color: user['roles'] is List &&
                                                (user['roles'] as List)
                                                    .contains('ROLE_ADMIN')
                                            ? Colors.deepPurple
                                            : Colors.grey.shade700,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon:
                                    const Icon(Icons.edit, color: Colors.blue),
                                onPressed: () => editUser(user),
                                tooltip: 'Modifier',
                              ),
                              IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => deleteUser(id),
                                tooltip: 'Supprimer',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const RegisterPage(),
              ),
            ).then((_) => loadUsers());
          },
          icon: const Icon(Icons.person_add),
          label: const Text('Ajouter un utilisateur'),
        ),
      ),
    );
  }
}
