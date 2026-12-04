class AuthUser {
  const AuthUser(
      {required this.id,
      required this.email,
      required this.displayName,
      this.about = '',
      this.skills = const [],
      this.contacts = ''});

  final int id;
  final String email;
  final String displayName;
  final String about;
  final List<String> skills;
  final String contacts;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as int,
        email: json['email'] as String,
        displayName: json['displayName'] as String,
        about: json['about'] as String? ?? '',
        skills: (json['skills'] as List<dynamic>? ?? const [])
            .map((skill) => skill as String)
            .toList(),
        contacts: json['contacts'] as String? ?? '',
      );
}

class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
        token: json['token'] as String,
        user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class RegistrationChallenge {
  const RegistrationChallenge({
    required this.email,
    required this.resendAfterSeconds,
    required this.expiresInSeconds,
  });

  final String email;
  final int resendAfterSeconds;
  final int expiresInSeconds;

  factory RegistrationChallenge.fromJson(Map<String, dynamic> json) =>
      RegistrationChallenge(
        email: json['email'] as String,
        resendAfterSeconds: (json['resendAfterSeconds'] as num?)?.toInt() ?? 60,
        expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 600,
      );
}
