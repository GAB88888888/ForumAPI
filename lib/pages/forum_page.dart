import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import 'admin_users_page.dart';
import 'login_page.dart';
import 'profile_page.dart';

class ForumPage extends StatefulWidget {
  const ForumPage({super.key});

  @override
  State<ForumPage> createState() => _ForumPageState();
}

class _ForumPageState extends State<ForumPage> {
  List<dynamic> messages = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadMessages();
  }

  Future<void> loadMessages() async {
    if (mounted) setState(() => loading = true);

    try {
      final List<dynamic> allMessages = <dynamic>[];
      String nextPath = '/messages?order[id]=desc';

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

      messages = allMessages;
      debugPrint('Publications chargées : ${messages.length}');
    } catch (e) {
      debugPrint('Erreur chargement messages : $e');
      if (mounted) {
        showError('Impossible de charger les publications : $e');
      }
    }

    if (mounted) setState(() => loading = false);
  }

  Future<void> createMessage() async {
    final TextEditingController titleController = TextEditingController();
    final TextEditingController contentController = TextEditingController();

    final bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle publication'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Titre',
                hintText: 'Titre de votre message...',
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: contentController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Message',
                hintText: 'Écrivez votre message...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Publier'),
          ),
        ],
      ),
    );

    if (result != true) return;

    final title = titleController.text.trim();
    final content = contentController.text.trim();

    if (title.isEmpty || content.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez remplir le titre et le message.'),
        ),
      );
      return;
    }

    try {
      final userIri = await fetchResourceIri('/users/$currentUserId');

      await apiRequest(
        'POST',
        '/messages',
        body: {
          'titre': title,
          'contenu': content,
          'datePoste': DateTime.now().toIso8601String(),
          'user': userIri,
        },
      );
      await loadMessages();
    } catch (e) {
      showError(e);
    }
  }

  Future<void> replyMessage(String id) async {
    final TextEditingController controller = TextEditingController();

    final String? content = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Répondre'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Votre réponse...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Envoyer'),
          ),
        ],
      ),
    );

    if (content == null || content.trim().isEmpty) return;

    try {
      final userIri = await fetchResourceIri('/users/$currentUserId');
      final parentIri = await fetchResourceIri('/messages/$id');

      await apiRequest(
        'POST',
        '/messages',
        body: {
          'titre': 'Réponse',
          'datePoste': DateTime.now().toIso8601String(),
          'contenu': content.trim(),
          'user': userIri,
          'parent': parentIri,
        },
      );
      await loadMessages();
    } catch (e) {
      showError(e);
    }
  }

  Future<void> deleteMessage(String id, {bool isReply = false}) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isReply ? 'Supprimer cette réponse ?' : 'Supprimer ce message ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await apiRequest('DELETE', '/messages/$id');
      await loadMessages();
    } catch (e) {
      showError(e);
    }
  }

  Future<void> editMessage(
    String id,
    String oldContent,
    String oldTitle,
  ) async {
    final TextEditingController titleController = TextEditingController(
      text: oldTitle,
    );
    final TextEditingController contentController = TextEditingController(
      text: oldContent,
    );

    final bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modifier le message'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Titre'),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: contentController,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Contenu'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (result != true) return;

    try {
      await apiRequest(
        'PATCH',
        '/messages/$id',
        body: {
          'titre': titleController.text.trim(),
          'contenu': contentController.text.trim(),
        },
      );
      await loadMessages();
    } catch (e) {
      showError(e);
    }
  }

  void showError(dynamic error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$error')));
  }

  @override
  Widget build(BuildContext context) {
    final List<dynamic> rootMessages = messages.where((message) {
      if (message is! Map) return false;
      return relationId(message['parent']) == null;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Forum',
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
            onPressed: () {
              jwtToken = null;
              currentUserId = '';
              currentUserName = '';
              currentUserProfile = null;
              isAdmin = false;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createMessage,
        icon: const Icon(Icons.add),
        label: const Text('Publier'),
      ),
      body: RefreshIndicator(
        onRefresh: loadMessages,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : rootMessages.isEmpty
            ? const Center(child: Text('Aucune publication pour le moment.'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: rootMessages.length,
                itemBuilder: (context, index) {
                  final message = rootMessages[index] as Map;
                  final id = '${message['id']}';
                  final title = '${message['titre'] ?? ''}';
                  final content =
                      '${message['contenu'] ?? message['content'] ?? ''}';

                  final author = message['user'] is Map
                      ? message['user']
                      : (message['author'] is Map
                            ? message['author']
                            : <String, dynamic>{});

                  final authorNom = author['nom'] ?? '';
                  final authorPrenom = author['prenom'] ?? '';
                  final authorName = '$authorPrenom $authorNom'.trim().isEmpty
                      ? (author['email'] ?? 'Utilisateur')
                      : '$authorPrenom $authorNom';

                  final authorId =
                      relationId(message['user']) ?? relationId(author);
                  final isOwner = authorId == currentUserId;
                  final canDelete = isAdmin || isOwner;
                  final List<dynamic> replies = messages.where((item) {
                    if (item is! Map) return false;
                    return relationId(item['parent']) == id;
                  }).toList();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 15),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(child: Icon(Icons.person)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  authorName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (canDelete)
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      editMessage(id, content, title);
                                    }
                                    if (value == 'delete') {
                                      deleteMessage(id);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (isOwner)
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Modifier'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Supprimer'),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (title.isNotEmpty)
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(content, style: const TextStyle(fontSize: 16)),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: () => replyMessage(id),
                            icon: const Icon(Icons.reply),
                            label: const Text('Répondre'),
                          ),
                          ...replies.map<Widget>((reply) {
                            final replyAuthorMap = reply['user'] is Map
                                ? reply['user']
                                : (reply['author'] is Map
                                      ? reply['author']
                                      : <String, dynamic>{});
                            final rNom = replyAuthorMap['nom'] ?? '';
                            final rPrenom = replyAuthorMap['prenom'] ?? '';
                            final replyAuthor = '$rPrenom $rNom'.trim().isEmpty
                                ? (replyAuthorMap['email'] ?? 'Utilisateur')
                                : '$rPrenom $rNom';
                            final replyId = '${reply['id']}';
                            final canDeleteReply =
                                isAdmin ||
                                relationId(reply['user']) == currentUserId;

                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 8, left: 15),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.reply,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          replyAuthor,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (canDeleteReply)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.red,
                                            size: 20,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          tooltip: 'Supprimer la réponse',
                                          onPressed: () => deleteMessage(
                                            replyId,
                                            isReply: true,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${reply['contenu'] ?? reply['content'] ?? ''}',
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
