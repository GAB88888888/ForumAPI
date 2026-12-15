import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import 'admin_users_page.dart';
import 'forum_page.dart';
import 'login_page.dart';
import 'profile_page.dart';

/// Page d'accueil : la liste des forums. Un clic ouvre les messages du forum.
class ForumsPage extends StatefulWidget {
  const ForumsPage({super.key});

  @override
  State<ForumsPage> createState() => _ForumsPageState();
}

class _ForumsPageState extends State<ForumsPage> {
  List<Map<String, dynamic>> forums = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadForums();
  }

  Future<void> loadForums() async {
    if (mounted) setState(() => loading = true);

    try {
      final List<dynamic> all = <dynamic>[];
      String nextPath = '/forums';
      for (var page = 0; page < 20 && nextPath.isNotEmpty; page++) {
        final result = await apiRequest('GET', nextPath);
        all.addAll(collectionMembers(result));
        nextPath = nextPagePath(result);
      }
      forums = all.whereType<Map>().map(Map<String, dynamic>.from).toList();
    } catch (e) {
      showMessage('Impossible de charger les forums.');
      debugPrint('Erreur chargement forums : $e');
    }

    if (mounted) setState(() => loading = false);
  }

  /// Boîte de dialogue commune à la création et au renommage (administrateur).
  Future<String?> askForumName({String initial = ''}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(initial.isEmpty ? 'Nouveau forum' : 'Renommer le forum'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Nom du forum'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> createForum() async {
    final nom = await askForumName();
    if (nom == null || nom.isEmpty) return;
    try {
      await apiRequest('POST', '/forums', body: {'nom': nom});
      await loadForums();
      showMessage('Forum « $nom » créé.');
    } catch (e) {
      showMessage('Erreur : $e');
    }
  }

  Future<void> renameForum(String id, String oldName) async {
    final nom = await askForumName(initial: oldName);
    if (nom == null || nom.isEmpty || nom == oldName) return;
    try {
      await apiRequest('PATCH', '/forums/$id', body: {'nom': nom});
      await loadForums();
    } catch (e) {
      showMessage('Erreur : $e');
    }
  }

  Future<void> deleteForum(String id, String nom) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Supprimer le forum « $nom » ?'),
        content: const Text(
          'Tous les messages et réponses de ce forum seront supprimés.',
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
      await apiRequest('DELETE', '/forums/$id');
      await loadForums();
    } catch (e) {
      showMessage('Erreur : $e');
    }
  }

  void showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void logout() {
    jwtToken = null;
    currentUserId = '';
    currentUserName = '';
    currentUserProfile = null;
    isAdmin = false;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Forums',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (isAdmin)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text('Administration'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminUsersPage()),
                );
              },
            ),
          IconButton(
            tooltip: 'Mon profil',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ProfilePage(profile: currentUserProfile ?? {}),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Déconnexion',
            icon: const Icon(Icons.logout),
            onPressed: logout,
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: createForum,
              icon: const Icon(Icons.add),
              label: const Text('Nouveau forum'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: loadForums,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : forums.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('Aucun forum pour le moment.')),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: forums.length,
                itemBuilder: (context, index) {
                  final forum = forums[index];
                  final id = relationId(forum) ?? '${forum['id']}';
                  final nom = '${forum['nom'] ?? 'Forum $id'}';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.reply,
                        child: Icon(Icons.forum, color: AppColors.primary),
                      ),
                      title: Text(
                        nom,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                      trailing: isAdmin
                          ? PopupMenuButton<String>(
                              tooltip: 'Gérer le forum',
                              onSelected: (value) {
                                if (value == 'rename') renameForum(id, nom);
                                if (value == 'delete') deleteForum(id, nom);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text('Renommer'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Supprimer'),
                                ),
                              ],
                            )
                          : const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ForumPage(forumId: id, forumNom: nom),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }
}
