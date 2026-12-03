library;

import 'package:tekartik_firebase_auth/utils/json_utils.dart';
import 'package:tekartik_firebase_auth_local/auth_local.dart';
import 'package:tekartik_firebase_auth_test/auth_test.dart';
import 'package:tekartik_firebase_local/firebase_local.dart';
import 'package:test/test.dart';

void main() {
  var authService = authServiceLocal;
  var firebase = FirebaseLocal();

  group('auth', () {
    test('service', () {
      expect(authService.supportsListUsers, isTrue);
      expect(authService.supportsCurrentUser, isTrue);
    });
    runAuthTests(firebase: firebase, authService: authService);

    group('auth', () {
      var app = firebase.initializeApp(name: 'auth');
      var auth = authService.auth(app) as AuthLocal;

      tearDownAll(() {
        return app.delete();
      });

      test('logout/login', () async {
        var provider = AuthLocalProvider();
        expect(provider.providerId, isNotNull);
        await auth.signIn(
          provider,
          options: AuthLocalSignInOptions(auth.localAdminUser),
        );
        expect(auth.currentUser!.uid, auth.localAdminUser.uid);
        expect((await auth.onCurrentUser.first)!.uid, auth.localAdminUser.uid);
        var userInfo = auth.currentUser!;
        expect(
          await (userInfo as UserInfoWithIdToken).getIdToken(),
          auth.localAdminUser.uid,
        );
        expect(userInfo.providerId, provider.providerId);

        await auth.signOut();
        expect(auth.currentUser, isNull);
        await auth.signIn(
          provider,
          options: AuthLocalSignInOptions(auth.localRegularUser),
        );
        expect(auth.currentUser!.uid, auth.localRegularUser.uid);
        /*
        disabled

        try {
          devWarning;
          /*
          await auth.signIn(
            provider,
            options: AuthLocalSignInOptions(UserRecordLocal(uid: '-1')),
          );
          fail('should fail');*/
        } catch (e) {
          expect(e, isNot(const TypeMatcher<TestFailure>()));
        }*/
        expect(auth.currentUser, isNotNull);
      });
      test('listUsers', () async {
        var user = (await auth.listUsers(maxResults: 1)).users.first!;
        // ignore: avoid_print
        print(userRecordToJson(user));
      });

      test('getUser', () async {
        expect((await auth.getUser('1'))!.displayName, 'admin');
        expect((await auth.getUser('2'))!.displayName, 'user');
      });

      test('getUsers', () async {
        expect(await auth.getUsers(<String>[]), isEmpty);
        expect(
          (await auth.getUsers(['1', '2'])).map((user) => user.emailVerified),
          [true, true],
        );
        expect((await auth.getUser('2'))!.displayName, 'user');
      });
      test('getUserByEmail', () async {
        expect(
          (await auth.getUserByEmail('admin@example.com'))!.displayName,
          'admin',
        );
        expect(
          (await auth.getUserByEmail('user@example.com'))!.displayName,
          'user',
        );
      });

      group('currentUser', () {
        test('currentUser', () async {
          var user = auth.currentUser;
          // ignore: avoid_print
          print('currentUser: $user');
          user = await auth.onCurrentUser.first;
          // ignore: avoid_print
          print('currentUser: $user');
          if (user != null) {
            expect(user, const TypeMatcher<UserInfoWithIdToken>());
          }
        });
      });

      test('idToken', () async {
        var provider = AuthLocalProvider();
        var result = await auth.signIn(
          provider,
          options: AuthLocalSignInOptions(auth.localAdminUser),
        );
        var user = result.credential!.user;
        var idToken = await (user as UserInfoWithIdToken).getIdToken();
        var decoded = await auth.verifyIdToken(idToken);
        expect(decoded.uid, auth.localAdminUser.uid);
        expect(decoded.signInProvider, firebaseAuthEmailPasswordProviderId);
        // Only the uid of an existing user is a valid id token.
        await expectLater(
          auth.verifyIdToken('unknown_uid'),
          throwsA(isA<StateError>()),
        );
      });

      test('newAuth', () async {
        var auth1 = newAuthLocal();
        var auth2 = newAuthLocal();
        expect(auth1, isNot(auth2));

        var app = newFirebaseAppLocal();
        var service = newAuthServiceLocal();
        auth1 = service.auth(app);
        auth2 = service.auth(app);
        expect(auth1, auth2);

        auth2 = newAuthServiceLocal().auth(app);
        expect(auth1, isNot(auth2));

        auth2 = service.auth(newFirebaseAppLocal());
        expect(auth1, isNot(auth2));
      });

      test('setUser updates an existing user', () async {
        var auth =
            newAuthServiceLocal().auth(newFirebaseAppLocal()) as AuthLocal;
        await auth.setUser(
          'set1',
          email: 'set1@example.com',
          isAnonymous: true,
        );
        var user = (await auth.getUser('set1'))!;
        expect(user.isAnonymous, isTrue);
        expect(user.emailVerified, isTrue);

        await auth.setUser('set1', isAnonymous: false, emailVerified: false);
        user = (await auth.getUser('set1'))!;
        expect(user.isAnonymous, isFalse);
        expect(user.emailVerified, isFalse);
        expect(user.email, 'set1@example.com');

        // The omitted fields keep their value.
        await auth.setUser('set1', email: 'set1b@example.com');
        user = (await auth.getUser('set1'))!;
        expect(user.email, 'set1b@example.com');
        expect(user.isAnonymous, isFalse);
        expect(user.emailVerified, isFalse);
      });

      test('setUser updates the signed in user', () async {
        var auth =
            newAuthServiceLocal().auth(newFirebaseAppLocal()) as AuthLocal;
        await auth.createUser(
          FirebaseAuthCreateUserRequest(
            uid: 'set2',
            email: 'set2@example.com',
            password: 'password',
            emailVerified: false,
          ),
        );
        await auth.signInWithEmailAndPassword(
          email: 'set2@example.com',
          password: 'password',
        );
        expect(auth.currentUser!.uid, 'set2');
        expect(auth.currentUser!.emailVerified, isFalse);

        await auth.setUser('set2', emailVerified: true);
        expect(auth.currentUser!.emailVerified, isTrue);
        expect(auth.currentUser!.isAnonymous, isFalse);

        // Another user changes, the signed in one stays as it is.
        var current = auth.currentUser;
        await auth.setUser('set3', emailVerified: false);
        expect(auth.currentUser, same(current));
      });
    });
  });
}
