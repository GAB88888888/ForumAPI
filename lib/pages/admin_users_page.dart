import 'package:flutter/material.dart';
import '../config/app_theme.dart';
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
        nextPath = nextPagePath(result);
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

  Future<void> deleteUser(String id, String name) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Supprimer le compte de $name ?'),
        content: const Text(
          'Cette action est définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await apiRequest('DELETE', '/users/$id');
      await loadUsers();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur : $e')));
    }
  }

  Future<void> toggleBan(String id, bool banned) async {
    try {
      await apiRequest('PATCH', '/users/$id', body: {'banned': !banned});
      await loadUsers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(banned ? 'Compte débloqué.' : 'Compte bloqué.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur : $e')));
    }
  }

  Future<void> deleteAllMessages(String id, String name) async {
    try {
      final List<dynamic> allMessages = <dynamic>[];
      String nextPath = '/messages';
      for (var page = 0; page < 50 && nextPath.isNotEmpty; page++) {
        final result = await apiRequest('GET', nextPath);
        if (result is List) {
          allMessages.addAll(result);
          break;
        }
        if (result is! Map) break;
        allMessages.addAll(collectionMembers(result));
        nextPath = nextPagePath(result);
      }

      final ids = allMessages
          .whereType<Map>()
          .where((message) => relationId(message['user']) == id)
          .map((message) => '${message['id']}')
          .toList();
      final label = ids.length == 1 ? '1 message' : '${ids.length} messages';

      if (!mounted) return;
      if (ids.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$name n’a aucun message.')));
        return;
      }

      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Supprimer $label de $name ?'),
          content: const Text(
            'Les réponses des autres à ses messages seront aussi supprimées.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Tout supprimer'),
            ),
          ],
        ),
      );
      if (confirm != true) return;

      for (final messageId in ids) {
        try {
          await apiRequest('DELETE', '/messages/$messageId');
        } catch (e) {
          // 404 : réponse déjà effacée avec le message auquel elle répondait.
          if (!'$e'.contains('HTTP 404')) rethrow;
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$label de $name supprimé${ids.length == 1 ? '' : 's'}.',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur : $e')));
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

    final TextEditingController nomController = TextEditingController(
      text: detail['nom'] ?? '',
    );
    final TextEditingController prenomController = TextEditingController(
      text: detail['prenom'] ?? '',
    );
    final TextEditingController emailController = TextEditingController(
      text: detail['email'] ?? '',
    );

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
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur : $e')));
    } finally {
      nomController.dispose();
      prenomController.dispose();
      emailController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page d’administration')),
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
                  final id =
                      relationId(user) ??
                      relationId(user['@id']) ??
                      '${user['id'] ?? ''}';
                  final nom = user['nom'] ?? '';
                  final prenom = user['prenom'] ?? '';
                  final displayName = '$prenom $nom'.trim().isEmpty
                      ? (user['email'] ?? 'Utilisateur #$id')
                      : '$prenom $nom';
                  final email = user['email'] ?? '';
                  final banned = user['banned'] == true;
                  final isMe = id == currentUserId;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: banned
                                ? Colors.red.shade100
                                : null,
                            child: Icon(
                              banned ? Icons.block : Icons.person,
                              color: banned ? Colors.red : null,
                            ),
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
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  user['roles'] is List &&
                                          (user['roles'] as List).contains(
                                            'ROLE_ADMIN',
                                          )
                                      ? 'Rôle : Administrateur'
                                      : 'Rôle : Utilisateur',
                                  style: TextStyle(
                                    color:
                                        user['roles'] is List &&
                                            (user['roles'] as List).contains(
                                              'ROLE_ADMIN',
                                            )
                                        ? AppColors.primaryDark
                                        : Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (banned)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Compte bloqué',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (!isMe)
                            IconButton(
                              icon: Icon(
                                banned ? Icons.lock_open : Icons.block,
                                color: banned
                                    ? AppColors.primary
                                    : Colors.orange.shade800,
                              ),
                              onPressed: () => toggleBan(id, banned),
                              tooltip: banned ? 'Débloquer' : 'Bloquer',
                            ),
                          IconButton(
                            icon: Icon(
                              Icons.delete_sweep,
                              color: Colors.red.shade300,
                            ),
                            onPressed: () =>
                                deleteAllMessages(id, '$displayName'),
                            tooltip: 'Supprimer tous ses messages',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.edit,
                              color: AppColors.primary,
                            ),
                            onPressed: () => editUser(user),
                            tooltip: 'Modifier',
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => deleteUser(id, '$displayName'),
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
              MaterialPageRoute(builder: (_) => const RegisterPage()),
            ).then((_) => loadUsers());
          },
          icon: const Icon(Icons.person_add),
          label: const Text('Ajouter un utilisateur'),
        ),
      ),
    );
  }
}
