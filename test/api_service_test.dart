import 'dart:convert';

import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fabrique un faux jeton JWT (en-tête.payload.signature) pour les tests.
String fauxJwt(Map<String, dynamic> payload) {
  String partie(Map<String, dynamic> data) =>
      base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '');
  return '${partie({'alg': 'RS256'})}.${partie(payload)}.signature';
}

void main() {
  group('nextPagePath (pagination de l’API)', () {
    test('lit le nouveau format view / next', () {
      final page = {
        'member': [],
        'view': {'next': '/forum/api/messages?page=2'},
      };
      expect(nextPagePath(page), '/forum/api/messages?page=2');
    });

    test('lit l’ancien format hydra:view / hydra:next', () {
      final page = {
        'hydra:member': [],
        'hydra:view': {'hydra:next': '/forum/api/messages?page=3'},
      };
      expect(nextPagePath(page), '/forum/api/messages?page=3');
    });

    test('renvoie une chaîne vide sur la dernière page', () {
      expect(nextPagePath({'view': {'@id': '/forum/api/messages?page=4'}}), '');
      expect(nextPagePath({'member': []}), '');
      expect(nextPagePath(null), '');
    });
  });

  group('relationId (relations API Platform)', () {
    test('accepte un objet, une IRI ou un nombre', () {
      expect(relationId({'@id': '/forum/api/users/17', 'nom': 'Trichard'}), '17');
      expect(relationId({'id': 38}), '38');
      expect(relationId('/forum/api/messages/38'), '38');
      expect(relationId(42), '42');
    });

    test('renvoie null sans relation', () {
      expect(relationId(null), isNull);
      expect(relationId('pas-une-iri'), isNull);
    });
  });

  group('resourceIri (forum d’un nouveau message)', () {
    test('construit l’IRI à partir de l’adresse de l’API', () {
      expect(resourceIri('forums', '3'), '/forum/api/forums/3');
      expect(
        resourceIri('forums', '7', baseUrl: 'http://localhost:8000/api/'),
        '/api/forums/7',
      );
    });

    test('relationId relit l’identifiant de cette IRI', () {
      expect(relationId(resourceIri('forums', '12')), '12');
    });
  });

  group('collectionMembers', () {
    test('lit member, hydra:member ou une liste directe', () {
      expect(collectionMembers({'member': [1, 2]}), [1, 2]);
      expect(collectionMembers({'hydra:member': [3]}), [3]);
      expect(collectionMembers([4, 5]), [4, 5]);
      expect(collectionMembers('rien'), isEmpty);
    });
  });

  group('jeton JWT', () {
    test('lit l’identifiant et les rôles dans le payload', () {
      final jwt = fauxJwt({
        'username': 'demo@forum-demo.fr',
        'roles': ['ROLE_ADMIN', 'ROLE_USER'],
        'id': 17,
      });
      expect(decodeJwtPayload(jwt)['roles'], contains('ROLE_ADMIN'));
      expect(userIdFromJwt(jwt), '17');
    });

    test('ne plante pas sur un jeton invalide', () {
      expect(decodeJwtPayload('abc'), isEmpty);
      expect(userIdFromJwt(fauxJwt({'username': 'x'})), isNull);
    });
  });

  group('loginErrorMessage (messages de connexion)', () {
    test('compte bloqué', () {
      final e = Exception('Erreur HTTP 401: {"message":"Ce compte a été banni."}');
      expect(loginErrorMessage(e), 'Ce compte a été bloqué par un administrateur.');
    });

    test('mauvais identifiants : pas d’erreur technique affichée', () {
      final e = Exception('Erreur HTTP 401: {"code":401,"message":"Invalid credentials."}');
      expect(loginErrorMessage(e), 'E-mail ou mot de passe incorrect.');
      expect(loginErrorMessage(e), isNot(contains('HTTP')));
    });

    test('autre erreur (réseau, serveur)', () {
      expect(loginErrorMessage(Exception('SocketException')), startsWith('Connexion impossible'));
    });
  });
}
