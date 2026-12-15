import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/session.dart';

/// Décode le payload du JWT. Le serveur reste responsable de vérifier sa signature.
Map<String, dynamic> decodeJwtPayload(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return {};
    final decoded = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    final payload = jsonDecode(decoded);
    return payload is Map<String, dynamic> ? payload : {};
  } catch (_) {
    return {};
  }
}

/// Retourne un ID numérique uniquement si le JWT le contient explicitement.
String? userIdFromJwt(String token) {
  final payload = decodeJwtPayload(token);
  final candidates = [
    payload['id'],
    payload['userId'],
    payload['user_id'],
    payload['user'] is Map ? (payload['user'] as Map)['id'] : null,
  ];
  for (final value in candidates) {
    if (value != null && RegExp(r'^\d+$').hasMatch('$value')) {
      return '$value';
    }
  }
  return null;
}

/// Extrait l'identifiant numérique d'une relation API Platform.
/// La relation peut être un objet, une IRI ou un nombre.
String? relationId(dynamic value) {
  if (value == null) return null;
  if (value is Map) {
    final directId = value['id'];
    if (directId != null && RegExp(r'^\d+$').hasMatch('$directId')) {
      return '$directId';
    }
    value = value['@id'] ?? value['id'];
  }
  if (value == null) return null;
  final text = value.toString();
  final match = RegExp(r'(?:^|/)(\d+)/?$').firstMatch(text);
  if (match != null) return match.group(1);
  if (RegExp(r'^\d+$').hasMatch(text)) return text;
  return null;
}

/// IRI d'une ressource de l'API, par exemple resourceIri('forums', '3')
/// donne '/forum/api/forums/3' (chemin de l'API sur le nuage).
String resourceIri(String resource, String id, {String baseUrl = apiUrl}) {
  final path = Uri.parse(baseUrl).path.replaceAll(RegExp(r'/+$'), '');
  return '$path/$resource/$id';
}

List<dynamic> collectionMembers(dynamic response) {
  if (response is List) return response;
  if (response is Map) {
    final members = response['hydra:member'] ??
        response['member'] ??
        response['items'] ??
        response['data'];
    if (members is List) return members;
  }
  return <dynamic>[];
}

/// Chemin de la page suivante d'une collection, ou '' s'il n'y en a pas.
/// Accepte l'ancien format (hydra:view / hydra:next) et le nouveau (view / next).
String nextPagePath(dynamic collection) {
  if (collection is! Map) return '';
  final view = collection['hydra:view'] ?? collection['view'];
  if (view is! Map) return '';
  final next = (view['hydra:next'] ?? view['next'])?.toString();
  return next ?? '';
}

/// Message affiché à l'utilisateur quand la connexion échoue.
/// L'erreur brute de l'API (code HTTP et JSON) n'est jamais montrée.
String loginErrorMessage(Object error) {
  final text = '$error';
  if (text.contains('banni')) {
    return 'Ce compte a été bloqué par un administrateur.';
  }
  if (text.contains('HTTP 401')) {
    return 'E-mail ou mot de passe incorrect.';
  }
  return 'Connexion impossible. Vérifiez votre connexion internet et réessayez.';
}

Future<dynamic> apiRequest(
  String method,
  String path, {
  Map<String, dynamic>? body,
}) async {
  final parsedPath = Uri.parse(path);
  final baseUri = Uri.parse(apiUrl);
  late final Uri uri;

  if (parsedPath.hasScheme) {
    uri = parsedPath;
  } else if (path.startsWith('?')) {
    uri = baseUri.replace(query: path.substring(1));
  } else if (path.startsWith('/forum/api/')) {
    uri = Uri.parse('${baseUri.scheme}://${baseUri.authority}$path');
  } else if (path.startsWith('/api/')) {
    final forumPrefix =
        baseUri.path.substring(0, baseUri.path.lastIndexOf('/api'));
    uri = Uri.parse('${baseUri.scheme}://${baseUri.authority}$forumPrefix$path');
  } else {
    uri = Uri.parse('$apiUrl$path');
  }

  final headers = <String, String>{
    'Content-Type': 'application/ld+json',
    'Accept': 'application/ld+json',
  };

  if (jwtToken != null) {
    headers['Authorization'] = 'Bearer $jwtToken';
  }

  final encodedBody = body != null ? jsonEncode(body) : null;
  late http.Response response;

  switch (method.toUpperCase()) {
    case 'GET':
      response = await http.get(uri, headers: headers);
      break;
    case 'POST':
      response = await http.post(uri, headers: headers, body: encodedBody);
      break;
    case 'PATCH':
      headers['Content-Type'] = 'application/merge-patch+json';
      response = await http.patch(uri, headers: headers, body: encodedBody);
      break;
    case 'PUT':
      response = await http.put(uri, headers: headers, body: encodedBody);
      break;
    case 'DELETE':
      response = await http.delete(uri, headers: headers);
      break;
    default:
      throw Exception('Méthode HTTP non supportée : $method');
  }

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Erreur HTTP ${response.statusCode}: ${response.body}');
  }

  if (response.body.isEmpty) return null;

  return jsonDecode(response.body);
}

/// Récupère l'IRI canonique fournie par API Platform (champ @id).
Future<String> fetchResourceIri(String path) async {
  final resource = await apiRequest('GET', path);

  if (resource is Map) {
    final iri = resource['@id']?.toString();
    if (iri != null && iri.isNotEmpty) {
      return iri;
    }
  }

  throw Exception(
    'API Platform n’a pas retourné de champ @id pour $path. '
    'Vérifie que cette ressource existe et que la réponse est au format JSON-LD.',
  );
}

/// Parcourt /users (y compris la pagination hydra:next) et lit /users/{id}
/// pour retrouver le profil correspondant à l'e-mail de connexion.
Future<Map<String, dynamic>> findUserProfileByEmail(String email) async {
  final normalizedEmail = email.trim().toLowerCase();
  String nextPath = '/users';

  for (var page = 0; page < 50 && nextPath.isNotEmpty; page++) {
    final collection = await apiRequest('GET', nextPath);
    final users = collectionMembers(collection);

    for (final entry in users) {
      final id = relationId(entry) ??
          (entry is Map ? relationId(entry['@id']) : null);
      if (id == null) continue;

      final detail = await apiRequest('GET', '/users/$id');
      if (detail is Map &&
          (detail['email'] ?? '').toString().trim().toLowerCase() ==
              normalizedEmail) {
        return Map<String, dynamic>.from(detail);
      }
    }

    nextPath = nextPagePath(collection);
  }

  throw Exception(
    'Impossible de retrouver le profil correspondant à cette adresse e-mail. '
    'Vérifie que GET /users et GET /users/{id} sont accessibles avec ce compte.',
  );
}
